"
What a run with Zinc leaves of the image: nothing. The class of the singleton that opens connections, the method tables of the classes whose methods are swapped, the processes, and the real sockets are what they were before - after a run that went well, after one that ended with an error in a client, after a crash and a stop, after a refused TLS address and after a run that ended at its deadline. And while a run goes, a process outside the components uses the real Zinc: the singleton is the original one for it, and a request to a real server of the image is answered.
"
Class {
	#name : 'DEVSProcessZincImageTest',
	#superclass : 'DEVSProcessZincTestCase',
	#category : 'DEVS-Processes-Zinc-Tests',
	#package : 'DEVS-Processes-Zinc-Tests'
}

{ #category : 'running' }
DEVSProcessZincImageTest >> aliasProblemsOf: aBehavior [
	"The aliases that a swap leaves behind are the originals: each one is the very CompiledMethod that is under the selector it is an alias of. What is not, is answered; after a run, and before it, that is nothing."

	^ ((aBehavior selectors select: [ :each | each beginsWith: 'devsOriginal' ]) asSortedCollection select: [ :alias | | target |
		target := (alias allButFirst: 'devsOriginal' size) asString.
		target := (target first asLowercase asString , target allButFirst) asSymbol.
		(aBehavior includesSelector: target) not or: [ (aBehavior compiledMethodAt: alias) ~~ (aBehavior compiledMethodAt: target) ] ]) asArray
]

{ #category : 'running' }
DEVSProcessZincImageTest >> imageState [
	"What the hooks touch, as values that can be compared."

	^ {
		ZnNetworkingUtils default class.
		ZnNetworkingUtils default identityHash.
		self methodsOf: ZnNetworkingUtils.
		self methodsOf: ZnNetworkingUtils default class.
		self methodsOf: NetNameResolver class.
		self methodsOf: Socket class.
		self methodsOf: Time class.
		self methodsOf: Random.
		self aliasProblemsOf: Time class.
		self aliasProblemsOf: Random.
		self aliasProblemsOf: Socket class.
		self aliasProblemsOf: NetNameResolver class.
		Delay scheduler class.
		UIManager default class.
		SharedRandom globalGenerator class.
		ZnServer managedServers asArray.
		DEVSProcessSimulation current }
]

{ #category : 'running' }
DEVSProcessZincImageTest >> methodsOf: aBehavior [
	"The methods of a class by selector and identity - without the aliases of the method swaps, which stay in the table after a run (see aliasProblemsOf:)."

	^ ((aBehavior selectors reject: [ :each | each beginsWith: 'devsOriginal' ]) asSortedCollection collect: [ :each |
		each -> (aBehavior compiledMethodAt: each) identityHash ]) asArray
]

{ #category : 'running' }
DEVSProcessZincImageTest >> realSockets [
	Smalltalk garbageCollect.
	^ Socket allInstances asIdentitySet
]

{ #category : 'running' }
DEVSProcessZincImageTest >> runAndCompare: aBlock [
	"The state of the image, and the real sockets that exist, before and after a run that aBlock sets up and starts."

	| before sockets |
	before := self imageState.
	sockets := self realSockets.
	aBlock value.
	self assert: self imageState equals: before.
	self assert: simulation leakedProcesses isEmpty.
	self assert: (self realSockets reject: [ :each | sockets includes: each ]) isEmpty
]

{ #category : 'tests' }
DEVSProcessZincImageTest >> testAProcessOutsideTheComponentsUsesTheRealZinc [
	| real original inside answer |
	real := ZnServer on: 0.
	real onRequestRespond: [ :request | ZnResponse ok: (ZnEntity text: 'real') ].
	real start.
	[
		original := ZnNetworkingUtils default class.
		simulation network addComponent: (DEVSPluggableTrigger new
			name: #outsider;
			period: 100;
			onTickDo: [
				inside ifNil: [
					inside := {
						ZnNetworkingUtils default class ~~ original.
						DEVSProcessContext value isNil.
						ZnNetworkingUtils default streamClassForScheme: #https.
						(NetNameResolver addressForName: 'localhost' timeout: 5) notNil }.
					answer := ZnClient new url: real localUrl; get ] ];
			yourself).
		self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: 'simulated') ].
		client start: [
			(Delay forMilliseconds: 100) wait.
			self note: (ZnClient new url: 'http://server/'; get) ].
		self runTo: 1000 ] ensure: [ real stop ].
	"The singleton was another class meanwhile, answered the real way to this process, and the real server answered."
	self assert: inside first.
	self assert: (inside at: 2).
	self assert: (inside at: 3) notNil.
	self assert: (inside at: 4).
	self assert: answer equals: 'real'.
	self assert: events asArray equals: { { 180. 'simulated' } }
]

{ #category : 'tests' }
DEVSProcessZincImageTest >> testAfterAClientEndedWithATimeoutAndAServerWasCrashed [
	self runAndCompare: [
		simulation at: 150 crash: 'server'.
		self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: 'hello') ].
		client start: [
			(Delay forMilliseconds: 100) wait.
			[ ZnClient new timeout: 1; url: 'http://server/'; get ] on: Error do: [ :error | self note: error class ] ].
		self runTo: 5000 ].
	self assert: events asArray equals: { { 1140. ConnectionTimedOut } }
]

{ #category : 'tests' }
DEVSProcessZincImageTest >> testAfterARefusedTLSAddress [
	self runAndCompare: [
		client start: [ [ ZnClient new url: 'https://10.0.0.2/'; get ] on: Error do: [ :error | self note: error class ] ].
		self runTo: 1000 ].
	self assert: events asArray equals: { { 0. DEVSProcessTLSNotSimulated } }
]

{ #category : 'tests' }
DEVSProcessZincImageTest >> testAfterARunThatEndedAtItsDeadline [
	self runAndCompare: [
		simulation realTimeout: 0.5.
		self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: 'hello') ].
		client start: [ [ (Delay forMilliseconds: 1) wait ] repeat ].
		self should: [ simulation runTo: 1000000000000 ] raise: DEVSProcessRunTimeout ]
]

{ #category : 'tests' }
DEVSProcessZincImageTest >> testAfterARunWithAnAnswerAndTheConnectionStillOpen [
	self runAndCompare: [
		self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: 'hello') ].
		client start: [
			(Delay forMilliseconds: 100) wait.
			self note: (ZnClient new url: 'http://server/'; get) ].
		self runTo: 5000 ].
	self assert: events asArray equals: { { 180. 'hello' } }
]

{ #category : 'tests' }
DEVSProcessZincImageTest >> testAfterAServerWasStoppedInTheMiddleOfARun [
	self runAndCompare: [
		simulation at: 500 stop: 'server'.
		self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: 'hello') ].
		client start: [
			(Delay forMilliseconds: 100) wait.
			self note: (ZnClient new url: 'http://server/'; get) ].
		self runTo: 5000 ]
]

{ #category : 'tests' }
DEVSProcessZincImageTest >> testTheSameRunGivesTheSameEvents [
	| first |
	first := self traceOfARunWithLoss.
	self assert: self traceOfARunWithLoss equals: first.
	self assert: first first size equals: 2
]

{ #category : 'running' }
DEVSProcessZincImageTest >> traceOfARunWithLoss [
	"A request and an answer of many segments, with a lost piece: what happened, when, and what the router did."

	| body |
	DEVSProcessSimulation releaseHooks.
	self setUp.
	body := String new: 30000 withAll: $z.
	self dropFirstDataFromServerAfter: 8000.
	self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: body) ].
	client start: [
		(Delay forMilliseconds: 100) wait.
		self note: (ZnClient new url: 'http://server/'; get) size.
		self note: (ZnClient new url: 'http://server/'; get) hash ].
	self runTo: 5000.
	^ {
		events asArray.
		simulation router deliveredCount.
		simulation router droppedCount.
		simulation log collect: #printString as: Array }
]
