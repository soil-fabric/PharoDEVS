"
The simulated UDP socket of a component, with what the Gossip server, sender and observer ask of one: it is bound and answers itself for a cascade, waits in model time, hands datagrams over into a String or ByteArray buffer, sends to an address in each form it comes in, and takes a port of its own for a sender that never bound one.
"
Class {
	#name : 'DEVSProcessUDPSocketTest',
	#superclass : 'TestCase',
	#instVars : [
		'simulation',
		'events'
	],
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessUDPSocketTest >> runTo: milliseconds [
	"A process that died of an error would only show as a missing result; so a run of these has none."

	simulation runTo: milliseconds.
	self assert: simulation unhandledErrors isEmpty
]

{ #category : 'running' }
DEVSProcessUDPSocketTest >> setUp [
	super setUp.
	simulation := DEVSProcessSimulation seed: 1.
	events := OrderedCollection new
]

{ #category : 'running' }
DEVSProcessUDPSocketTest >> tearDown [
	DEVSProcessSimulation releaseHooks.
	super tearDown
]

{ #category : 'tests' }
DEVSProcessUDPSocketTest >> testABoundSocketAnswersItselfToACascadeAndAnyReceiver [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| socket |
		socket := Socket newUDP
			setPort: 9001;
			yourself.
		events add: {
			socket class.
			socket port.
			socket isValid.
			socket dataAvailable.
			Socket newUDP setPort: 9002 } ].
	self runTo: 10.
	self assert: events first first equals: DEVSProcessUDPSocket.
	self assert: (events first at: 2) equals: 9001.
	self assert: (events first at: 3).
	self deny: (events first at: 4).
	self assert: (events first at: 5) port equals: 9002
]

{ #category : 'tests' }
DEVSProcessUDPSocketTest >> testAByteBufferAndASocketAddressDoAsWellAsAStringAndAByteArray [
	simulation router defaultLatency: 10.
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		Socket newUDP
			sendUDPData: #[ 7 8 9 ]
			toHost: (SocketAddress fromDottedString: '10.0.0.2')
			port: 9 ].
	(simulation addComponentNamed: 'b' address: '10.0.0.2') start: [
		| socket buffer result |
		socket := Socket newUDP setPort: 9; yourself.
		socket waitForData.
		buffer := ByteArray new: 8.
		result := socket receiveUDPDataInto: buffer.
		events add: { result first. buffer first: result first } ].
	self runTo: 100.
	self assert: events asArray equals: { { 3. #[ 7 8 9 ] } }
]

{ #category : 'tests' }
DEVSProcessUDPSocketTest >> testADatagramArrivesIntoAStringBufferWithItsSenderAndTheLatency [
	simulation router setLatencyBetween: '10.0.0.1' and: '10.0.0.2' delay: 30.
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| socket |
		socket := Socket newUDP setPort: 5; yourself.
		(Delay forMilliseconds: 100) wait.
		socket sendUDPData: 'hello' toHost: #[ 10 0 0 2 ] port: 9 ].
	(simulation addComponentNamed: 'b' address: '10.0.0.2') start: [
		| socket buffer result |
		socket := Socket newUDP setPort: 9; yourself.
		socket waitForData.
		buffer := String new: 64.
		result := socket receiveUDPDataInto: buffer.
		events add: { Time millisecondClockValue. buffer first: result first. result } ].
	self runTo: 1000.
	self assert: events size equals: 1.
	self assert: events first first equals: 130.
	self assert: (events first at: 2) equals: 'hello'.
	self assert: (events first at: 3) equals: { 5. #[ 10 0 0 1 ]. 5. false }
]

{ #category : 'tests' }
DEVSProcessUDPSocketTest >> testADatagramForAnAddressNobodyHasOrAPortNobodyBoundIsDroppedAndCounted [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| socket |
		socket := Socket newUDP.
		socket sendUDPData: 'x' toHost: #[ 10 9 9 9 ] port: 9.
		socket sendUDPData: 'y' toHost: #[ 10 0 0 2 ] port: 9 ].
	simulation addComponentNamed: 'b' address: '10.0.0.2'.
	self runTo: 100.
	self assert: simulation router unroutableCount equals: 1.
	self assert: (simulation componentNamed: 'b') undeliveredCount equals: 1
]

{ #category : 'tests' }
DEVSProcessUDPSocketTest >> testAServerAnswersAnUnboundSenderAtThePortItSentFrom [
	simulation router defaultLatency: 20.
	(simulation addComponentNamed: 'server' address: '10.0.0.1') start: [
		| socket buffer result |
		socket := Socket newUDP setPort: 7; yourself.
		socket waitForData.
		buffer := String new: 64.
		result := socket receiveUDPDataInto: buffer.
		socket sendUDPData: (buffer first: result first) reverse toHost: result second port: result third ].
	(simulation addComponentNamed: 'client' address: '10.0.0.2') start: [
		| socket buffer result |
		socket := Socket newUDP.
		self assert: socket port equals: 0.
		socket sendUDPData: 'abc' toHost: #[ 10 0 0 1 ] port: 7.
		self assert: socket port equals: 49152.
		socket waitForDataFor: 1.
		buffer := String new: 64.
		result := socket receiveUDPDataInto: buffer.
		events add: { Time millisecondClockValue. buffer first: result first } ].
	self runTo: 2000.
	self assert: events asArray equals: { { 40. 'cba' } }
]

{ #category : 'tests' }
DEVSProcessUDPSocketTest >> testAnUnboundSocketsGetPortsOfTheirOwn [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| one two |
		one := Socket newUDP.
		two := Socket newUDP.
		one sendUDPData: 'x' toHost: #[ 10 0 0 1 ] port: 1.
		two sendUDPData: 'x' toHost: #[ 10 0 0 1 ] port: 1.
		events add: { one port. two port } ].
	self runTo: 10.
	self assert: events asArray equals: { { 49152. 49153 } }
]

{ #category : 'tests' }
DEVSProcessUDPSocketTest >> testWaitingForDataForATimeEndsInModelTimeWithATimeout [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| socket |
		socket := Socket newUDP setPort: 9; yourself.
		[ socket waitForDataFor: 2 ]
			on: ConnectionTimedOut
			do: [ :error | events add: Time millisecondClockValue ] ].
	self runTo: 10000.
	self assert: events asArray equals: { 2000 }
]

{ #category : 'tests' }
DEVSProcessUDPSocketTest >> testWaitingForDataOnAClosedSocketSignalsConnectionClosed [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| socket |
		socket := Socket newUDP setPort: 9; yourself.
		socket closeAndDestroy.
		events add: socket isValid.
		[ socket waitForData ]
			on: ConnectionClosed
			do: [ :error | events add: #closed ] ].
	self runTo: 10.
	self assert: events asArray equals: { false. #closed }
]

{ #category : 'tests' }
DEVSProcessUDPSocketTest >> testWaitingForDataSignalsConnectionClosedWhenAnotherProcessClosesTheSocket [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| socket |
		socket := Socket newUDP setPort: 9; yourself.
		[ (Delay forMilliseconds: 50) wait. socket closeAndDestroy ] fork.
		[ socket waitForData ]
			on: ConnectionClosed
			do: [ :error | events add: Time millisecondClockValue ] ].
	self runTo: 1000.
	self assert: events asArray equals: { 50 }.
	self assert: simulation unhandledErrors isEmpty
]
