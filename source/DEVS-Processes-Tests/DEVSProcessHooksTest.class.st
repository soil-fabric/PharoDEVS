"
The hooks are there for a run and not a moment longer. After a run that ended in any way - normally, with an error in the model, at its deadline, with processes that wait in their ensure blocks - the image is as it was: the classes of the singletons, the method tables of Time class and Random, and no process of the simulation left. And while it runs, a process that belongs to no component gets what it always got.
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
		DEVSProcessSimulation current.
		self simulationProcesses }
]

{ #category : 'running' }
DEVSProcessHooksTest >> methodsOf: aBehavior [
	^ (aBehavior selectors asSortedCollection collect: [ :each |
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
DEVSProcessHooksTest >> tearDown [
	DEVSProcessSimulation releaseHooks.
	super tearDown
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
DEVSProcessHooksTest >> testTheHooksAreInWhileTheRunGoes [
	| inside |
	simulation network addComponent: (DEVSPluggableTrigger new
		name: #probe;
		period: 1;
		onTickDo: [ inside := {
			DEVSProcessSimulation current == simulation.
			Time class includesSelector: #devsOriginalMicrosecondClockValue.
			Random includesSelector: #devsOriginalUseClockBasedSeed } ];
		yourself).
	(simulation componentNamed: 'victim') start: [ (Delay forMilliseconds: 10) wait ].
	simulation runTo: 5.
	self assert: inside equals: { true. true. true }.
	self assert: DEVSProcessSimulation current isNil.
	self deny: (Time class includesSelector: #devsOriginalMicrosecondClockValue)
]
