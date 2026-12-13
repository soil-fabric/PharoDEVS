"
A component that crashes, stops and starts again, and the scenario that does it: all of it as events in model time, applied in transitions of the component. A crash runs no ensure block, a stop runs them, in model time, and what a restart builds is new.
"
Class {
	#name : 'DEVSProcessLifecycleTest',
	#superclass : 'TestCase',
	#instVars : [
		'simulation',
		'events'
	],
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessLifecycleTest >> setUp [
	super setUp.
	simulation := DEVSProcessSimulation seed: 11.
	events := OrderedCollection new
]

{ #category : 'running' }
DEVSProcessLifecycleTest >> tearDown [
	DEVSProcessSimulation releaseHooks.
	super tearDown
]

{ #category : 'tests' }
DEVSProcessLifecycleTest >> testACrashIsAnEventOfModelTimeInATransitionOfTheComponent [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [ (Delay forSeconds: 100) wait ].
	simulation at: 250 crash: 'a'.
	simulation runTo: 1000.
	self assert: (simulation log collect: [ :each | each time -> each kind ]) asArray equals: { 0 -> #start. 250 -> #crash }.
	self deny: (simulation componentNamed: 'a') isRunning.
	self assert: (simulation componentNamed: 'a') isDown
]

{ #category : 'tests' }
DEVSProcessLifecycleTest >> testACrashRunsNoEnsureBlockAndTheDelayDoesNotFire [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		[ (Delay forMilliseconds: 500) wait. events add: 'woke' ]
			ensure: [ events add: 'ensured' ] ].
	simulation at: 100 crash: 'a'.
	simulation runTo: 2000.
	self assert: events isEmpty.
	self assert: simulation leakedProcesses isEmpty.
	self assert: simulation unhandledErrors isEmpty
]

{ #category : 'tests' }
DEVSProcessLifecycleTest >> testACrashedComponentDropsWhatArrivesAndSendsNothingMore [
	simulation router defaultLatency: 10.
	(simulation addComponentNamed: 'server' address: '10.0.0.1') start: [
		| mailbox |
		mailbox := DEVSProcessContext value bind: 7.
		[ | message |
			message := mailbox receive.
			mailbox send: message payload toAddress: message sourceAddress port: message sourcePort ] repeat ].
	(simulation addComponentNamed: 'client' address: '10.0.0.2') start: [
		| mailbox |
		mailbox := DEVSProcessContext value bind: 4000.
		#(50 150 250) do: [ :at |
			(Delay forMilliseconds: at - Time millisecondClockValue) wait.
			mailbox send: (ByteArray with: at // 50) toAddress: '10.0.0.1' port: 7.
			events add: ((mailbox receiveTimeout: 40) ifNil: [ #lost ] ifNotNil: [ :each | each payload first ]) -> Time millisecondClockValue ] ].
	simulation at: 100 crash: 'server'.
	simulation runTo: 1000.
	self assert: events asArray equals: { 1 -> 70. #lost -> 190. #lost -> 290 }.
	self assert: (simulation componentNamed: 'server') droppedWhileDownCount equals: 2
]

{ #category : 'tests' }
DEVSProcessLifecycleTest >> testARestartOfARunningComponentChangesNothingAndIsLogged [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [ (Delay forMilliseconds: 10) wait. events add: 'original' ].
	simulation at: 50 restart: 'a' with: [ events add: 'second' ].
	simulation runTo: 100.
	self assert: events asArray equals: #('original').
	self assert: (simulation log collect: #kind) asArray equals: #(#start #restartIgnored)
]

{ #category : 'tests' }
DEVSProcessLifecycleTest >> testARestartWithANewBlockBuildsNewState [
	"The counter is what the block builds: after the crash it is gone, and the new block starts from nothing."

	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| counter |
		counter := 0.
		[ (Delay forMilliseconds: 10) wait. counter := counter + 1. events add: #first -> counter ] repeat ].
	simulation at: 35 crash: 'a'.
	simulation at: 200 restart: 'a' with: [
		| counter |
		counter := 100.
		[ (Delay forMilliseconds: 25) wait. counter := counter + 1. events add: Time millisecondClockValue -> counter ] repeat ].
	simulation runTo: 270.
	self assert: events asArray equals: { #first -> 1. #first -> 2. #first -> 3. 225 -> 101. 250 -> 102 }.
	self assert: (simulation componentNamed: 'a') isRunning
]

{ #category : 'tests' }
DEVSProcessLifecycleTest >> testAStopRunsTheEnsureBlocksInModelTimeAndTheyMaySend [
	simulation router defaultLatency: 10.
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| mailbox |
		mailbox := DEVSProcessContext value bind: 1.
		[ (Delay forSeconds: 100) wait ] ensure: [
			(Delay forMilliseconds: 50) wait.
			events add: #ensured -> Time millisecondClockValue.
			mailbox send: #[9] toAddress: '10.0.0.2' port: 1 ] ].
	(simulation addComponentNamed: 'b' address: '10.0.0.2') start: [
		| message |
		message := (DEVSProcessContext value bind: 1) receive.
		events add: #goodbye -> Time millisecondClockValue ].
	simulation at: 100 stop: 'a'.
	simulation runTo: 1000.
	self assert: events asArray equals: { #ensured -> 150. #goodbye -> 160 }.
	self assert: (simulation componentNamed: 'a') isDown.
	self assert: simulation leakedProcesses isEmpty
]

{ #category : 'tests' }
DEVSProcessLifecycleTest >> testAnEventBlockRunsInModelTime [
	| times |
	times := OrderedCollection new.
	simulation router defaultLatency: 5.
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| mailbox |
		mailbox := DEVSProcessContext value bind: 1.
		#(0 100 200) do: [ :at |
			(Delay forMilliseconds: at - Time millisecondClockValue) wait.
			mailbox send: (ByteArray with: at // 100) toAddress: '10.0.0.2' port: 1 ] ].
	(simulation addComponentNamed: 'b' address: '10.0.0.2') start: [
		| mailbox |
		mailbox := DEVSProcessContext value bind: 1.
		[ | message |
			message := mailbox receive.
			events add: Time millisecondClockValue -> message payload first ] repeat ].
	simulation at: 50 do: [ :each | each router simulateNetworkPartition: '10.0.0.1' and: '10.0.0.2'. times add: each now ].
	simulation at: 150 do: [ :each | each router healPartition: '10.0.0.1' and: '10.0.0.2'. times add: each now ].
	simulation runTo: 1000.
	self assert: times asArray equals: #(50 150).
	self assert: events asArray equals: { 5 -> 0. 205 -> 2 }.
	self assert: simulation router droppedCount equals: 1
]

{ #category : 'tests' }
DEVSProcessLifecycleTest >> testCommandsOfOneTimeApplyInTheOrderTheyWereGiven [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [ [ (Delay forMilliseconds: 10) wait. events add: #old ] repeat ].
	simulation at: 55 crash: 'a'.
	simulation at: 55 restart: 'a' with: [ events add: #new -> Time millisecondClockValue ].
	simulation runTo: 100.
	self assert: events asArray equals: { #old. #old. #old. #old. #old. #new -> 55 }
]

{ #category : 'tests' }
DEVSProcessLifecycleTest >> testTheScenarioIsGivenBeforeTheRunAndAboutComponentsThereAre [
	simulation addComponentNamed: 'a' address: '10.0.0.1'.
	self should: [ simulation at: 10 crash: 'nobody' ] raise: Error.
	self should: [ simulation addComponentNamed: 'scenario' address: '10.0.0.9' ] raise: Error.
	simulation runTo: 10.
	self should: [ simulation at: 10 crash: 'a' ] raise: Error
]
