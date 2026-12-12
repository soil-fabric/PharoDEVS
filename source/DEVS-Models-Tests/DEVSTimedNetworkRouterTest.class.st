"
The timed router keeps its time in model units: a message leaves when its latency has passed, any number of them may arrive at one point in time, and an address nobody registered costs a count instead of a missing-key error. The faults it inherits are checked again here, because they now run on a different clock.

What is watched is the router's own output - when it hands a message on, not when a server further down has got round to it.
"
Class {
	#name : 'DEVSTimedNetworkRouterTest',
	#superclass : 'TestCase',
	#instVars : [
		'network',
		'router',
		'serverA',
		'serverB',
		'serverC',
		'receivedAtA',
		'receivedAtB',
		'receivedAtC',
		'handedOn'
	],
	#category : 'DEVS-Models-Tests',
	#package : 'DEVS-Models-Tests'
}

{ #category : 'running' }
DEVSTimedNetworkRouterTest >> runFor: ticks [
	| sim |
	sim := DEVSSimulation new.
	sim model: network.
	sim coordinator: DEVSRootSolver new.
	sim when: DEVSInternalTransitionEvent do: [ :event |
		(event component == router and: [ event component output notEmpty ]) ifTrue: [
			handedOn add: event time -> event component output values first payload ] ].
	sim runTo: ticks
]

{ #category : 'running' }
DEVSTimedNetworkRouterTest >> setUp [
	super setUp.
	serverA := DEVSPluggableServer new name: #serverA; port: 1; yourself.
	serverB := DEVSPluggableServer new name: #serverB; port: 1; yourself.
	serverC := DEVSPluggableServer new name: #serverC; port: 1; yourself.
	receivedAtA := OrderedCollection new.
	receivedAtB := OrderedCollection new.
	receivedAtC := OrderedCollection new.
	handedOn := OrderedCollection new.
	serverA onIncomingDo: [ :message :srv | receivedAtA add: srv rootSolver time -> message payload. nil ].
	serverB onIncomingDo: [ :message :srv | receivedAtB add: srv rootSolver time -> message payload. nil ].
	serverC onIncomingDo: [ :message :srv | receivedAtC add: srv rootSolver time -> message payload. nil ].
	network := DEVSNetwork new name: #net; yourself.
	network router: DEVSTimedNetworkRouter new.
	network addHost: (DEVSNetworkHost new name: #hostA; address: 'A'; addServer: serverA; yourself).
	network addHost: (DEVSNetworkHost new name: #hostB; address: 'B'; addServer: serverB; yourself).
	network addHost: (DEVSNetworkHost new name: #hostC; address: 'C'; addServer: serverC; yourself).
	router := network router
]

{ #category : 'tests' }
DEVSTimedNetworkRouterTest >> testALatencyIsModelTimeAndAddsToTheArrivalTime [
	| baseline |
	serverA send: 'plain' to: 'B' port: 1.
	self runFor: 100.
	baseline := receivedAtB first key.

	self setUp.
	router setLatencyBetween: 'A' and: 'B' delay: 30.
	serverA send: 'late' to: 'B' port: 1.
	self runFor: 100.
	self assert: receivedAtB first key equals: baseline + 30.
	self assert: handedOn asArray equals: { 31 -> 'late' }
]

{ #category : 'tests' }
DEVSTimedNetworkRouterTest >> testALatencyOfZeroNeedsNoTickOfItsOwn [
	"The server hands the message over at 1; the router passes it on at 1."

	serverA send: 'now' to: 'B' port: 1.
	self runFor: 20.
	self assert: handedOn asArray equals: { 1 -> 'now' }
]

{ #category : 'tests' }
DEVSTimedNetworkRouterTest >> testAMessageForAnUnknownAddressIsDroppedAndCounted [
	serverA send: 'nobody' to: 'Z' port: 1.
	serverA send: 'somebody' to: 'B' port: 1.
	self runFor: 20.
	self assert: router unroutableCount equals: 1.
	self assert: router deliveredCount equals: 1.
	self assert: (receivedAtB collect: #value) asArray equals: #('somebody')
]

{ #category : 'tests' }
DEVSTimedNetworkRouterTest >> testAPartitionDropsAndCounts [
	router simulateNetworkPartition: 'A' and: 'B'.
	serverA send: 'lost' to: 'B' port: 1.
	serverA send: 'kept' to: 'C' port: 1.
	self runFor: 20.
	self assert: receivedAtB isEmpty.
	self assert: (receivedAtC collect: #value) asArray equals: #('kept').
	self assert: router droppedCount equals: 1
]

{ #category : 'tests' }
DEVSTimedNetworkRouterTest >> testCountedLossStopsAfterItsCount [
	router dropNextNMessagesBetween: 'A' and: 'B' count: 2.
	serverA send: 'one' to: 'B' port: 1.
	serverA send: 'two' to: 'B' port: 1.
	serverA send: 'three' to: 'B' port: 1.
	self runFor: 20.
	self assert: (receivedAtB collect: #value) asArray equals: #('three').
	self assert: router droppedCount equals: 2
]

{ #category : 'tests' }
DEVSTimedNetworkRouterTest >> testLatencyPerPairLetsAFasterPairOvertake [
	router setLatencyBetween: 'A' and: 'B' delay: 10.
	router setLatencyBetween: 'C' and: 'B' delay: 3.
	serverA send: 'slow' to: 'B' port: 1.
	serverC send: 'fast' to: 'B' port: 1.
	self runFor: 50.
	self assert: handedOn asArray equals: { 4 -> 'fast'. 11 -> 'slow' }
]

{ #category : 'tests' }
DEVSTimedNetworkRouterTest >> testManyMessagesAtOnePointInTimeAreAllHandedOnInArrivalOrder [
	"Both servers hand over at 1 and again at 2; four messages, two instants. Equal due
	times keep their order, and nothing is lost for want of a tick."

	router defaultLatency: 10.
	serverA send: 'a1' to: 'B' port: 1.
	serverA send: 'a2' to: 'B' port: 1.
	serverC send: 'c1' to: 'B' port: 1.
	serverC send: 'c2' to: 'B' port: 1.
	self runFor: 50.
	self assert: handedOn asArray equals: { 11 -> 'a1'. 11 -> 'c1'. 12 -> 'a2'. 12 -> 'c2' }.
	self assert: router deliveredCount equals: 4.
	self assert: router queuedCount equals: 0.
	self assert: receivedAtB size equals: 4
]

{ #category : 'tests' }
DEVSTimedNetworkRouterTest >> testTheDefaultLatencyAppliesToPairsWithoutAnEntry [
	router defaultLatency: 7.
	router setLatencyBetween: 'A' and: 'C' delay: 2.
	serverA send: 'toB' to: 'B' port: 1.
	serverA send: 'toC' to: 'C' port: 1.
	self runFor: 50.
	self assert: handedOn asArray equals: { 4 -> 'toC'. 8 -> 'toB' }
]

{ #category : 'tests' }
DEVSTimedNetworkRouterTest >> testTheRouterGoesIdleWhenNothingIsQueued [
	serverA send: 'once' to: 'B' port: 1.
	self runFor: 20.
	self assert: router timeAdvance equals: Float infinity
]
