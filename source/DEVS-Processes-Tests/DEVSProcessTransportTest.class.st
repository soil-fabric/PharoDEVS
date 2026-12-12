"
Datagrams between components: they come through the router, so they arrive after its latency in model time, they fall away in a partition, and what answers them is a process that waits on a mailbox.
"
Class {
	#name : 'DEVSProcessTransportTest',
	#superclass : 'TestCase',
	#instVars : [
		'simulation',
		'events'
	],
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessTransportTest >> setUp [
	super setUp.
	simulation := DEVSProcessSimulation seed: 1.
	events := OrderedCollection new
]

{ #category : 'running' }
DEVSProcessTransportTest >> tearDown [
	DEVSProcessSimulation releaseHooks.
	super tearDown
]

{ #category : 'tests' }
DEVSProcessTransportTest >> testADatagramArrivesAfterTheLatencyOfTheRouter [
	simulation router setLatencyBetween: '10.0.0.1' and: '10.0.0.2' delay: 30.
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		(Delay forMilliseconds: 100) wait.
		(DEVSProcessContext value bind: 5) send: #[1 2 3] toAddress: '10.0.0.2' port: 9 ].
	(simulation addComponentNamed: 'b' address: '10.0.0.2') start: [
		| message |
		message := (DEVSProcessContext value bind: 9) receive.
		events add: { Time millisecondClockValue. message payload. message sourceAddress. message sourcePort } ].
	simulation runTo: 1000.
	self assert: events asArray equals: { { 130. #[1 2 3]. '10.0.0.1'. 5 } }
]

{ #category : 'tests' }
DEVSProcessTransportTest >> testADatagramFallsAwayInAPartition [
	simulation router simulateNetworkPartition: '10.0.0.1' and: '10.0.0.2'.
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		(DEVSProcessContext value bind: 5) send: #[1] toAddress: '10.0.0.2' port: 9 ].
	(simulation addComponentNamed: 'b' address: '10.0.0.2') start: [
		events add: ((DEVSProcessContext value bind: 9) receiveTimeout: 500) -> Time millisecondClockValue ].
	simulation runTo: 1000.
	self assert: events asArray equals: { nil -> 500 }.
	self assert: simulation router droppedCount equals: 1
]

{ #category : 'tests' }
DEVSProcessTransportTest >> testADatagramForAPortNobodyBoundIsCountedAndLogged [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		(DEVSProcessContext value bind: 5) send: #[1] toAddress: '10.0.0.2' port: 9 ].
	simulation addComponentNamed: 'b' address: '10.0.0.2'.
	simulation runTo: 1000.
	self assert: (simulation componentNamed: 'b') undeliveredCount equals: 1.
	self assert: (simulation log select: [ :each | each kind == #undelivered ]) size equals: 1.
	self assert: (simulation log detect: [ :each | each kind == #undelivered ]) componentName equals: 'b'
]

{ #category : 'tests' }
DEVSProcessTransportTest >> testADatagramForAnAddressNobodyHasIsDroppedByTheRouter [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		(DEVSProcessContext value bind: 5) send: #[1] toAddress: '10.9.9.9' port: 9 ].
	simulation runTo: 1000.
	self assert: simulation router unroutableCount equals: 1
]

{ #category : 'tests' }
DEVSProcessTransportTest >> testAnAnswerFindsItsWayBack [
	simulation router defaultLatency: 20.
	(simulation addComponentNamed: 'server' address: '10.0.0.1') start: [
		| mailbox request |
		mailbox := DEVSProcessContext value bind: 7.
		request := mailbox receive.
		(Delay forMilliseconds: 5) wait.
		mailbox send: request payload reverse toAddress: request sourceAddress port: request sourcePort ].
	(simulation addComponentNamed: 'client' address: '10.0.0.2') start: [
		| mailbox answer |
		mailbox := DEVSProcessContext value bind: 4000.
		mailbox send: #[1 2 3] toAddress: '10.0.0.1' port: 7.
		answer := mailbox receiveTimeout: 1000.
		events add: { Time millisecondClockValue. answer payload } ].
	simulation runTo: 2000.
	self assert: events asArray equals: { { 45. #[3 2 1] } }
]

{ #category : 'tests' }
DEVSProcessTransportTest >> testSeveralDatagramsAtOnceAllArriveInOrder [
	simulation router defaultLatency: 10.
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| mailbox |
		mailbox := DEVSProcessContext value bind: 5.
		#(1 2 3) do: [ :each | mailbox send: (ByteArray with: each) toAddress: '10.0.0.2' port: 9 ] ].
	(simulation addComponentNamed: 'b' address: '10.0.0.2') start: [
		| mailbox |
		mailbox := DEVSProcessContext value bind: 9.
		3 timesRepeat: [
			| message |
			message := mailbox receive.
			events add: Time millisecondClockValue -> message payload first ] ].
	simulation runTo: 1000.
	self assert: events asArray equals: { 10 -> 1. 10 -> 2. 10 -> 3 }
]
