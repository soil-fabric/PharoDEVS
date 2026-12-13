"
What a TCP connection does when a component goes: a crash sends nothing and the other end sees it as a timeout; a component that was restarted refuses what belongs to the connections from before, which the other end sees as an abort, and takes new ones; a stop closes orderly and the other end reads to the end; and nobody answers a connection wish to a component that is down.
"
Class {
	#name : 'DEVSProcessTCPLifecycleTest',
	#superclass : 'DEVSProcessTCPTestCase',
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessTCPLifecycleTest >> echoServerBlock [
	"A server that answers what it reads with the same, for as long as it runs."

	^ [
		| listener |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		[ | accepted |
		accepted := listener waitForAcceptFor: 1000.
		accepted ifNotNil: [
			[ [ | bytes |
			accepted waitForDataFor: 1000.
			bytes := ByteArray new: 100.
			accepted sendData: (bytes first: (accepted receiveSomeDataInto: bytes startingAt: 1 count: 100)) ] repeat ]
				fork ] ] repeat ]
]

{ #category : 'tests' }
DEVSProcessTCPLifecycleTest >> testAConnectionWishToACrashedComponentIsNotAnswered [
	server start: self echoServerBlock.
	simulation at: 50 crash: 'server'.
	client start: [
		(Delay forMilliseconds: 100) wait.
		[ Socket newTCP connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 1 ]
			on: ConnectionTimedOut
			do: [ :error | self note: #timedOut ] ].
	self runTo: 5000.
	self assert: events asArray equals: { { 1100. #timedOut } }.
	self assert: server droppedWhileDownCount >= 2
]

{ #category : 'tests' }
DEVSProcessTCPLifecycleTest >> testAConnectionWishToAStoppedComponentIsNotAnswered [
	server start: self echoServerBlock.
	simulation at: 50 stop: 'server'.
	client start: [
		(Delay forMilliseconds: 100) wait.
		[ Socket newTCP connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 1 ]
			on: ConnectionTimedOut
			do: [ :error | self note: #timedOut ] ].
	self runTo: 5000.
	self assert: events asArray equals: { { 1100. #timedOut } }.
	self assert: server droppedWhileDownCount >= 2
]

{ #category : 'tests' }
DEVSProcessTCPLifecycleTest >> testACrashSendsNothingAndTheOtherEndSeesATimeout [
	server start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 100.
		self readExactly: 4 from: accepted.
		(Delay forMilliseconds: 80) wait.
		accepted sendData: 'pong' ].
	client start: [
		| socket |
		socket := Socket newTCP.
		socket connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		(Delay forMilliseconds: 60) wait.
		socket sendData: 'ping'.
		[ socket waitForDataFor: 2 ] on: ConnectionTimedOut do: [ :error | self note: #timedOut ].
		self note: socket isConnected ].
	simulation at: 150 crash: 'server'.
	self runTo: 5000.
	"The request left at 100 and got there at 120; the crash came before the answer."
	self assert: events asArray equals: { { 2100. #timedOut }. { 2100. true } }.
	"The handshake, the request, its confirmation: and nothing after the crash."
	self assert: simulation router deliveredCount equals: 5
]

{ #category : 'tests' }
DEVSProcessTCPLifecycleTest >> testARestartedComponentRefusesTheOldConnectionAndTheOtherEndSeesAnAbort [
	server start: self echoServerBlock.
	simulation at: 200 crash: 'server'.
	simulation at: 400 restart: 'server' with: self echoServerBlock.
	client start: [
		| socket |
		socket := Socket newTCP.
		socket connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		(Delay forMilliseconds: 500 - Time millisecondClockValue) wait.
		socket sendData: 'again'.
		[ socket waitForDataFor: 5 ] on: ConnectionClosed do: [ :error | self note: #aborted ].
		self note: { socket isConnected. socket isOtherEndClosed. socket dataAvailable }.
		[ socket sendData: 'more' ] on: ConnectionClosed do: [ :error | self note: #cannotSend ] ].
	self runTo: 5000.
	"The data got there at 520, the abort back at 540."
	self
		assert: events asArray
		equals: {
			{ 540. #aborted }.
			{ 540. { false. true. false } }.
			{ 540. #cannotSend } }
]

{ #category : 'tests' }
DEVSProcessTCPLifecycleTest >> testARestartedComponentTakesNewConnections [
	server start: self echoServerBlock.
	simulation at: 100 crash: 'server'.
	simulation at: 300 restart: 'server' with: self echoServerBlock.
	client start: [
		| socket |
		(Delay forMilliseconds: 400) wait.
		socket := Socket newTCP.
		socket connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		socket sendData: 'new'.
		self note: (self readExactly: 3 from: socket) asString ].
	self runTo: 5000.
	"Connected at 440, the request there at 460, the answer at 480."
	self assert: events asArray equals: { { 480. 'new' } }
]

{ #category : 'tests' }
DEVSProcessTCPLifecycleTest >> testAStopClosesOrderlyAndTheOtherEndReadsToTheEnd [
	server start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 100.
		[ (Delay forMilliseconds: 50) wait.
		accepted sendData: 'bye'.
		(Delay forSeconds: 100) wait ] ensure: [ self note: #ensure ] ].
	simulation at: 150 stop: 'server'.
	client start: [
		| socket |
		socket := Socket newTCP.
		socket connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		self note: { (self readExactly: 3 from: socket) asString }.
		socket waitForDataFor: 5.
		socket receiveSomeDataInto: (ByteArray new: 4) startingAt: 1 count: 4.
		[ socket waitForDataFor: 5 ] on: ConnectionClosed do: [ :error | self note: #closed ] ].
	self runTo: 5000.
	"The answer left at 110 and got there at 130; the end of the stream left at the stop, 150, and got there at 170."
	self
		assert: events asArray
		equals: {
			{ 130. { 'bye' } }.
			{ 150. #ensure }.
			{ 170. #closed } }
]

{ #category : 'tests' }
DEVSProcessTCPLifecycleTest >> testConnectionsAreLetGoOfWhenTheRunEnds [
	server start: self echoServerBlock.
	client start: [
		| socket |
		socket := Socket newTCP.
		socket connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		simulation router simulateNetworkPartition: '10.0.0.1' and: '10.0.0.2'.
		socket sendData: 'never arrives'.
		(Delay forSeconds: 1000) wait ].
	self runTo: 3000.
	self assert: client tcp connectionCount equals: 0.
	self assert: server tcp connectionCount equals: 0.
	self assert: server tcp listenerCount equals: 0.
	self assert: simulation leakedProcesses isEmpty
]
