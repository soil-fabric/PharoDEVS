"
The hooks are there for a run and not a moment longer. After a run that ended in any way - normally, with an error in the model, at its deadline, with processes that wait in their ensure blocks - the image is as it was: the classes of the singletons, the method tables of Time class, Random and Socket class (but for the aliases of the swapped methods, which stay and are the originals), and no process of the simulation left. And while it runs, a process that belongs to no component gets what it always got.
"
Class {
	#name : 'DEVSProcessHooksTest',
	#superclass : 'TestCase',
	#instVars : [
		'simulation'
	],
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessHooksTest >> aliasProblemsOf: aBehavior [
	"The aliases that a swap leaves behind are the originals: each one is the very CompiledMethod that is under the selector it is an alias of. What is not, is answered; after a run, and before it, that is nothing."

	^ ((aBehavior selectors select: [ :each | each beginsWith: 'devsOriginal' ]) asSortedCollection select: [ :alias | | target |
		target := (alias allButFirst: 'devsOriginal' size) asString.
		target := (target first asLowercase asString , target allButFirst) asSymbol.
		(aBehavior includesSelector: target) not or: [ (aBehavior compiledMethodAt: alias) ~~ (aBehavior compiledMethodAt: target) ] ]) asArray
]

{ #category : 'running' }
DEVSProcessHooksTest >> imageState [
	"What the hooks touch, as values that can be compared."

	^ {
		Delay scheduler class.
		Delay scheduler identityHash.
		UIManager default class.
		UIManager default identityHash.
		SharedRandom globalGenerator class.
		SharedRandom globalGenerator identityHash.
		self methodsOf: Time class.
		self methodsOf: Random.
		self methodsOf: Socket class.
		self aliasProblemsOf: Time class.
		self aliasProblemsOf: Random.
		self aliasProblemsOf: Socket class.
		DEVSProcessSimulation current.
		self simulationProcesses }
]

{ #category : 'running' }
DEVSProcessHooksTest >> methodsOf: aBehavior [
	"The methods of a class by selector and identity - without the aliases of the method swaps, which stay in the table after a run (see aliasProblemsOf:)."

	^ ((aBehavior selectors reject: [ :each | each beginsWith: 'devsOriginal' ]) asSortedCollection collect: [ :each |
		each -> (aBehavior compiledMethodAt: each) identityHash ]) asArray
]

{ #category : 'running' }
DEVSProcessHooksTest >> setUp [
	super setUp.
	simulation := DEVSProcessSimulation seed: 3.
	simulation addComponentNamed: 'victim' address: '10.0.0.1'
]

{ #category : 'running' }
DEVSProcessHooksTest >> simulationProcesses [
	^ (Process allInstances reject: #isTerminated) select: [ :each |
		(each name beginsWith: 'devs ') or: [ each name beginsWith: 'victim ' ] ]
]

{ #category : 'running' }
DEVSProcessHooksTest >> startTCPPair [
	"The victim listens and answers what it reads; another component connects, writes, and waits for the answer. Both close their sockets when they are ended."

	simulation router defaultLatency: 10.
	(simulation componentNamed: 'victim') start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 4.
		[ accepted := listener waitForAcceptFor: 100.
		[ accepted waitForDataFor: 100 ] ensure: [ accepted closeAndDestroy ] ]
			ensure: [ listener closeAndDestroy ] ].
	(simulation addComponentNamed: 'other' address: '10.0.0.2') start: [
		| socket |
		socket := Socket newTCP.
		[ socket connectTo: #[ 10 0 0 1 ] port: 80 waitForConnectionFor: 5.
		socket sendData: 'x'.
		socket waitForDataFor: 100 ] ensure: [ socket closeAndDestroy ] ]
]

{ #category : 'running' }
DEVSProcessHooksTest >> tearDown [
	DEVSProcessSimulation releaseHooks.
	super tearDown
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testAProcessWithoutAComponentGetsARealUDPSocketWhileTheRunGoes [
	| seen |
	simulation network addComponent: (DEVSPluggableTrigger new
		name: #probe;
		period: 1;
		onTickDo: [
			| socket |
			socket := Socket newUDP.
			seen := socket class.
			socket closeAndDestroy ];
		yourself).
	(simulation componentNamed: 'victim') start: [ (Delay forMilliseconds: 10) wait ].
	simulation runTo: 5.
	self assert: seen equals: Socket
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testAProcessWithoutAComponentIsLeftAloneWhileTheRunGoes [
	| seen |
	simulation network addComponent: (DEVSPluggableTrigger new
		name: #probe;
		period: 1;
		onTickDo: [ seen := {
			DEVSProcessContext value.
			Time microsecondClockValue > 1500000000000000 } ];
		yourself).
	(simulation componentNamed: 'victim') start: [ (Delay forMilliseconds: 10) wait ].
	simulation runTo: 5.
	self assert: seen first isNil.
	self assert: (seen at: 2)
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testASecondSimulationIsRefusedWhileOneIsInstalled [
	| refused |
	(simulation componentNamed: 'victim') start: [
		refused := [ (DEVSProcessSimulation seed: 9) runTo: 10. false ]
			on: DEVSProcessSimulationBusy
			do: [ :error | true ] ].
	simulation runTo: 10.
	self assert: refused
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testAfterAComponentCrashedInTheMiddleOfADelay [
	| before |
	before := self imageState.
	(simulation componentNamed: 'victim') start: [
		[ (Delay forSeconds: 100) wait ] ensure: [ (Delay forSeconds: 5) wait ] ].
	simulation at: 50 crash: 'victim'.
	simulation runTo: 1000.
	self assert: self imageState equals: before.
	self assert: simulation leakedProcesses isEmpty
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testAfterAComponentCrashedWithOpenSockets [
	| before |
	before := self imageState.
	(simulation componentNamed: 'victim') start: [
		| socket |
		socket := Socket newUDP setPort: 9; yourself.
		[ socket waitForData ] ensure: [ socket closeAndDestroy ] ].
	(simulation addComponentNamed: 'other' address: '10.0.0.2') start: [
		[ Socket newUDP waitForData ] fork.
		Socket newUDP sendUDPData: 'x' toHost: #[ 10 0 0 1 ] port: 9.
		(Delay forSeconds: 100) wait ].
	simulation at: 50 crash: 'victim'.
	simulation runTo: 1000.
	self assert: self imageState equals: before.
	self assert: simulation leakedProcesses isEmpty.
	self assert: simulation unhandledErrors isEmpty
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testAfterAComponentCrashedWithOpenTCPConnections [
	| before |
	before := self imageState.
	self startTCPPair.
	simulation at: 50 crash: 'victim'.
	simulation runTo: 1000.
	self assert: self imageState equals: before.
	self assert: simulation leakedProcesses isEmpty.
	self assert: simulation unhandledErrors isEmpty
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testAfterAComponentWasStoppedWithOpenTCPConnections [
	| before |
	before := self imageState.
	self startTCPPair.
	simulation at: 50 stop: 'victim'.
	simulation runTo: 1000.
	self assert: self imageState equals: before.
	self assert: simulation leakedProcesses isEmpty.
	self assert: simulation unhandledErrors isEmpty
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testAfterANormalRun [
	| before |
	before := self imageState.
	(simulation componentNamed: 'victim') start: [
		(Delay forMilliseconds: 10) wait.
		[ (Delay forSeconds: 100) wait ] fork.
		[ (Semaphore new) wait ] fork.
		(Semaphore new) waitTimeoutSeconds: 1000 ].
	simulation runTo: 50.
	self assert: self imageState equals: before.
	self assert: simulation leakedProcesses isEmpty
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testAfterAProcessEndedInTheMiddleOfADelayAndWaitedInItsEnsureBlock [
	| before |
	before := self imageState.
	(simulation componentNamed: 'victim') start: [
		[ (Delay forSeconds: 100) wait ] ensure: [ (Delay forSeconds: 5) wait ] ].
	simulation runTo: 50.
	self assert: self imageState equals: before.
	self assert: simulation leakedProcesses isEmpty
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testAfterARunThatEndedAtItsDeadline [
	| before |
	before := self imageState.
	simulation realTimeout: 0.5.
	(simulation componentNamed: 'victim') start: [ [ (Delay forMilliseconds: 1) wait ] repeat ].
	self should: [ simulation runTo: 1000000000000 ] raise: DEVSProcessRunTimeout.
	self assert: self imageState equals: before.
	self assert: simulation leakedProcesses isEmpty
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testAfterARunThatEndedWithAnErrorInTheModel [
	| before failure |
	before := self imageState.
	simulation network addComponent: (DEVSPluggableTrigger new
		name: #failing;
		period: 5;
		onTickDo: [ self error: 'the model failed' ];
		yourself).
	(simulation componentNamed: 'victim') start: [ [ (Delay forSeconds: 1000) wait ] ensure: [ (Delay forMilliseconds: 10) wait ] ].
	failure := [ simulation runTo: 100. nil ] on: Error do: [ :error | error messageText ].
	self assert: failure equals: 'the model failed'.
	self assert: self imageState equals: before.
	self assert: simulation leakedProcesses isEmpty
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testAfterARunThatEndedWithTCPConnectionsOpenAndSegmentsNotConfirmed [
	| before |
	before := self imageState.
	self startTCPPair.
	simulation at: 45 do: [ :each | simulation router simulateNetworkPartition: '10.0.0.1' and: '10.0.0.2' ].
	simulation runTo: 1000.
	self assert: self imageState equals: before.
	self assert: simulation leakedProcesses isEmpty.
	self assert: simulation unhandledErrors isEmpty
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testTheAliasesStayAfterARunAndAreTheOriginalsThen [
	"What a run leaves in the method tables: under each swapped selector the very method that was there before, and the alias of it - one more entry, the same CompiledMethod. And after another run the same."

	| originals second |
	originals := {
		Time class -> #primUTCMicrosecondsClock.
		Time class -> #millisecondClockValue.
		Random -> #useClockBasedSeed.
		Socket class -> #newUDP.
		Socket class -> #newTCP.
		Socket class -> #newTCP: } collect: [ :each | each -> (each key compiledMethodAt: each value) ].
	(simulation componentNamed: 'victim') start: [ (Delay forMilliseconds: 10) wait ].
	simulation runTo: 5.
	second := DEVSProcessSimulation seed: 2.
	second addComponentNamed: 'again' address: '10.0.0.9'.
	second runTo: 5.
	originals do: [ :each | | behavior selector alias |
		behavior := each key key.
		selector := each key value.
		alias := ('devsOriginal' , (selector first asUppercase asString , (selector allButFirst: 1))) asSymbol.
		self assert: (behavior compiledMethodAt: selector) == each value.
		self assert: (behavior includesSelector: alias).
		self assert: (behavior compiledMethodAt: alias) == each value ].
	self assert: (self aliasProblemsOf: Time class) isEmpty.
	self assert: (self aliasProblemsOf: Random) isEmpty.
	self assert: (self aliasProblemsOf: Socket class) isEmpty
]

{ #category : 'tests' }
DEVSProcessHooksTest >> testTheHooksAreInWhileTheRunGoes [
	| inside before |
	before := self imageState.
	simulation network addComponent: (DEVSPluggableTrigger new
		name: #probe;
		period: 1;
		onTickDo: [ inside := {
			DEVSProcessSimulation current == simulation.
			Time class includesSelector: #devsOriginalPrimUTCMicrosecondsClock.
			Random includesSelector: #devsOriginalUseClockBasedSeed.
			Socket class includesSelector: #devsOriginalNewUDP.
			Socket class includesSelector: #devsOriginalNewTCP.
			Socket class includesSelector: #devsOriginalNewTCP: } ];
		yourself).
	(simulation componentNamed: 'victim') start: [ (Delay forMilliseconds: 10) wait ].
	simulation runTo: 5.
	self assert: inside equals: { true. true. true. true. true. true }.
	self assert: DEVSProcessSimulation current isNil.
	self assert: self imageState equals: before
]
