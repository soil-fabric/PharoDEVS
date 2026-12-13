"
Making a TCP connection between components: three messages, each with the latency of the router; a refusal when nobody listens; a timeout when nobody answers; and a lost message of the handshake that is sent again.
"
Class {
	#name : 'DEVSProcessTCPConnectionTest',
	#superclass : 'DEVSProcessTCPTestCase',
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'tests' }
DEVSProcessTCPConnectionTest >> testAConnectionIsMadeInThreeMessages [
	client start: [
		| socket |
		(Delay forMilliseconds: 100) wait.
		socket := Socket newTCP.
		socket connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		self note: {
			#connected.
			socket isConnected.
			socket remotePort.
			socket remoteAddress.
			socket localPort >= 49152 } ].
	server start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 10.
		self note: {
			#accepted.
			accepted isConnected.
			accepted localPort.
			accepted remoteAddress.
			accepted remotePort >= 49152 } ].
	self runTo: 1000.
	self
		assert: events asArray
		equals: {
			{ 140. { #connected. true. 80. (SocketAddress fromDottedString: '10.0.0.2'). true } }.
			{ 160. { #accepted. true. 80. (SocketAddress fromDottedString: '10.0.0.1'). true } } }.
	self assert: simulation router deliveredCount equals: 3
]

{ #category : 'tests' }
DEVSProcessTCPConnectionTest >> testAFullQueueLeavesTheNextConnectionWishUnanswered [
	| third |
	third := simulation addComponentNamed: 'third' address: '10.0.0.3'.
	server start: [
		| listener |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 1.
		(Delay forSeconds: 100) wait ].
	client start: [
		Socket newTCP connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		self note: #first ].
	third start: [
		(Delay forMilliseconds: 500) wait.
		[ Socket newTCP connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 2 ]
			on: ConnectionTimedOut
			do: [ :error | self note: #timedOut ] ].
	self runTo: 5000.
	self assert: events asArray equals: { { 40. #first }. { 2500. #timedOut } }
]

{ #category : 'tests' }
DEVSProcessTCPConnectionTest >> testALostAnswerIsGivenAgainWhenTheWishIsRepeated [
	simulation router dropNextNMessagesBetween: '10.0.0.2' and: '10.0.0.1' count: 1.
	client start: [
		Socket newTCP connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		self note: #connected ].
	server start: [
		| listener |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		self note: { #accepted. (listener waitForAcceptFor: 10) isConnected } ].
	self runTo: 2000.
	self assert: events asArray equals: { { 240. #connected }. { 260. { #accepted. true } } }
]

{ #category : 'tests' }
DEVSProcessTCPConnectionTest >> testALostConfirmationIsMadeUpByTheFirstData [
	simulation at: 30 do: [ :each |
		simulation router dropNextNMessagesBetween: '10.0.0.1' and: '10.0.0.2' count: 1 ].
	client start: [
		| socket |
		socket := Socket newTCP.
		socket connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		self note: #connected.
		socket sendData: 'hello' ].
	server start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 10.
		self note: { #accepted. (self readExactly: 5 from: accepted) asString } ].
	self runTo: 2000.
	self assert: events asArray equals: { { 40. #connected }. { 60. { #accepted. 'hello' } } }.
	self assert: simulation router droppedCount equals: 1
]

{ #category : 'tests' }
DEVSProcessTCPConnectionTest >> testALostConnectionWishIsSentAgainAfterTheTimeOfTheComponent [
	simulation router dropNextNMessagesBetween: '10.0.0.1' and: '10.0.0.2' count: 1.
	client start: [
		Socket newTCP connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		self note: #connected ].
	server start: [
		Socket newTCP listenOn: 80 backlogSize: 8; yourself.
		(Delay forSeconds: 100) wait ].
	self runTo: 2000.
	"The wish went at 0 and was lost; the next try is 200 later and takes 20 there and 20 back."
	self assert: events asArray equals: { { 240. #connected } }
]

{ #category : 'tests' }
DEVSProcessTCPConnectionTest >> testAPortIsListenedOnOnceAndZeroMeansAnyFreeOne [
	server start: [
		| first second other |
		first := Socket newTCP.
		first listenOn: 0 backlogSize: 4.
		second := Socket newTCP.
		other := [ second listenOn: first port backlogSize: 4. nil ] on: NetworkError do: [ :error | error messageText ].
		self note: { first port >= 49152. first isValid. other } ].
	self runTo: 10.
	self assert: events first second first.
	self assert: events first second second.
	self assert: (events first second at: 3) notNil
]

{ #category : 'tests' }
DEVSProcessTCPConnectionTest >> testNobodyAnsweringEndsInATimeoutAtTheEndOfTheTimeGiven [
	simulation router simulateNetworkPartition: '10.0.0.1' and: '10.0.0.2'.
	client start: [
		(Delay forMilliseconds: 100) wait.
		[ Socket newTCP connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 3 ]
			on: ConnectionTimedOut
			do: [ :error | self note: error messageText ] ].
	self runTo: 10000.
	self assert: events asArray equals: { { 3100. 'Cannot connect to 10.0.0.2:80' } }.
	self assert: client tcp connectionCount equals: 0
]

{ #category : 'tests' }
DEVSProcessTCPConnectionTest >> testNobodyListeningIsRefusedAtOnce [
	client start: [
		(Delay forMilliseconds: 100) wait.
		[ Socket newTCP connectTo: #[ 10 0 0 2 ] port: 81 waitForConnectionFor: 5 ]
			on: ConnectionRefused
			do: [ :error | self note: #refused ] ].
	server start: [
		Socket newTCP listenOn: 80 backlogSize: 8.
		(Delay forSeconds: 100) wait ].
	self runTo: 1000.
	"The wish takes 20, the refusal 20 back."
	self assert: events asArray equals: { { 140. #refused } }.
	self assert: simulation router deliveredCount equals: 2
]

{ #category : 'tests' }
DEVSProcessTCPConnectionTest >> testTCPAndUDPHaveTheirOwnPorts [
	server start: [
		| udp tcp |
		udp := Socket newUDP setPort: 80; yourself.
		tcp := Socket newTCP.
		tcp listenOn: 80 backlogSize: 4.
		self note: { udp port. tcp port. tcp isValid } ].
	self runTo: 10.
	self assert: events asArray equals: { { 0. { 80. 80. true } } }
]
