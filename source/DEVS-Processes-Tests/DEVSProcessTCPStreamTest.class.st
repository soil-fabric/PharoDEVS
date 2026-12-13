"
The stream of a TCP connection between components: bytes in order, both ways, in model time; a lost segment is sent again and arrives later but whole; a segment that is there twice is there once; the end of the stream comes after the bytes before it; a partition shows to the one who waits as the timeout of his call, and a healed one as the late arrival of what was sent.
"
Class {
	#name : 'DEVSProcessTCPStreamTest',
	#superclass : 'DEVSProcessTCPTestCase',
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessTCPStreamTest >> clientSends: aByteArray at: milliseconds [
	"The client connects, waits until that model time, and writes."

	client start: [
		| socket |
		socket := Socket newTCP.
		socket connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		(Delay forMilliseconds: milliseconds - Time millisecondClockValue) wait.
		socket sendData: aByteArray.
		(Delay forSeconds: 1000) wait ]
]

{ #category : 'running' }
DEVSProcessTCPStreamTest >> serverReads: count [
	"The server reads that many bytes, and notes them with the time they were all there."

	server start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 100.
		self note: (self readExactly: count from: accepted) ]
]

{ #category : 'tests' }
DEVSProcessTCPStreamTest >> testAClosedConnectionIsReadToTheEndAndThenSignalsClosed [
	client start: [
		| socket |
		socket := Socket newTCP.
		socket connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		(Delay forMilliseconds: 100) wait.
		socket sendData: 'abc'.
		socket closeAndDestroy ].
	server start: [
		| listener accepted bytes |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 100.
		bytes := self readExactly: 3 from: accepted.
		self note: { bytes asString. accepted isConnected }.
		"The end comes after the bytes, and is something to read, once."
		accepted waitForDataFor: 5.
		self note: {
			accepted receiveSomeDataInto: (ByteArray new: 10) startingAt: 1 count: 10.
			accepted isConnected.
			accepted isOtherEndClosed }.
		[ accepted waitForDataFor: 5 ] on: ConnectionClosed do: [ :error | self note: #closed ] ].
	self runTo: 1000.
	"Written at 140, there at 160."
	self
		assert: events asArray
		equals: {
			{ 160. { 'abc'. true } }.
			{ 160. { 0. false. true } }.
			{ 160. #closed } }
]

{ #category : 'tests' }
DEVSProcessTCPStreamTest >> testALargeStreamArrivesInOrder [
	| data |
	data := self patternOfSize: 200000.
	self clientSends: data at: 100.
	self serverReads: 200000.
	self runTo: 5000.
	self assert: events size equals: 1.
	self assert: events first first equals: 120.
	self assert: events first second equals: data
]

{ #category : 'tests' }
DEVSProcessTCPStreamTest >> testALostEndIsSentAgainAndComesAfterTheBytesBeforeIt [
	client start: [
		| socket |
		socket := Socket newTCP.
		socket connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		socket sendData: 'abc'.
		(Delay forMilliseconds: 30) wait.
		"The bytes are there; only the end is lost."
		simulation router dropNextNMessagesBetween: '10.0.0.1' and: '10.0.0.2' count: 1.
		socket closeAndDestroy ].
	server start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 100.
		self note: (self readExactly: 3 from: accepted) asString.
		[ accepted waitForDataFor: 5.
		accepted receiveSomeDataInto: (ByteArray new: 4) startingAt: 1 count: 4.
		accepted waitForDataFor: 5 ] on: ConnectionClosed do: [ :error | self note: #closed ] ].
	self runTo: 2000.
	"The bytes left at 40 and were there at 60; their confirmation reached the client at 80. The end left at 70 and was lost; the time of the oldest segment that is not confirmed began again at 80, so it left again at 280 and was there at 300."
	self assert: events asArray equals: { { 60. 'abc' }. { 300. #closed } }
]

{ #category : 'tests' }
DEVSProcessTCPStreamTest >> testALostSegmentArrivesLaterButWhole [
	| data |
	data := self patternOfSize: 5000.
	simulation at: 45 do: [ :each |
		simulation router dropNextNMessagesBetween: '10.0.0.1' and: '10.0.0.2' count: 1 ].
	self clientSends: data at: 100.
	self serverReads: 5000.
	self runTo: 2000.
	"Four segments leave at 100, the first is lost, the others wait for it; it goes again after 200 and takes 20."
	self assert: events size equals: 1.
	self assert: events first first equals: 320.
	self assert: events first second equals: data
]

{ #category : 'tests' }
DEVSProcessTCPStreamTest >> testAPartitionShowsAsTheTimeoutOfTheCallAndAHealedOneAsTheLateArrival [
	simulation at: 90 do: [ :each | simulation router simulateNetworkPartition: '10.0.0.1' and: '10.0.0.2' ].
	simulation at: 400 do: [ :each | simulation router healPartition: '10.0.0.1' and: '10.0.0.2' ].
	self clientSends: 'late' asByteArray at: 100.
	server start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 100.
		[ accepted waitForDataFor: 0.5 ] on: ConnectionTimedOut do: [ :error | self note: #timedOut ].
		accepted waitForDataFor: 5.
		self note: (self readExactly: 4 from: accepted) asString ].
	self runTo: 3000.
	"Sent at 100 and at 300 (lost), 700 (arrives 720); the wait began at 60."
	self assert: events asArray equals: { { 560. #timedOut }. { 720. 'late' } }
]

{ #category : 'tests' }
DEVSProcessTCPStreamTest >> testAPartitionThatDoesNotEndMakesTheConnectionGiveUpTryingAndNothingElse [
	simulation at: 90 do: [ :each | simulation router simulateNetworkPartition: '10.0.0.1' and: '10.0.0.2' ].
	self clientSends: 'lost' asByteArray at: 100.
	server start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 100.
		[ accepted waitForDataFor: 60 ] on: ConnectionTimedOut do: [ :error | self note: #timedOut ] ].
	self runTo: 400000.
	"Sent once and eight times again, then no more."
	self assert: simulation router droppedCount equals: 9.
	self assert: events asArray equals: { { 60060. #timedOut } }
]

{ #category : 'tests' }
DEVSProcessTCPStreamTest >> testASegmentThatIsThereTwiceIsDeliveredOnce [
	| data |
	data := self patternOfSize: 3000.
	"Nothing gets back to the client between 60 and 250: the three confirmations are lost, and the client sends the first segment again, which the server has long got."
	simulation at: 60 do: [ :each | simulation router simulateNetworkPartitionFrom: '10.0.0.2' to: '10.0.0.1' ].
	simulation at: 250 do: [ :each | simulation router healPartitionFrom: '10.0.0.2' to: '10.0.0.1' ].
	self clientSends: data at: 100.
	server start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 100.
		self note: (self readExactly: 3000 from: accepted).
		(Delay forSeconds: 5) wait.
		self note: accepted dataAvailable ].
	self runTo: 10000.
	self assert: events size equals: 2.
	self assert: events first second equals: data.
	self assert: events first first equals: 120.
	self deny: events second second.
	self assert: simulation router droppedCount equals: 3.
	"The handshake, three segments, the first of them sent again, and the one confirmation of it."
	self assert: simulation router deliveredCount equals: 3 + 3 + 1 + 1
]

{ #category : 'tests' }
DEVSProcessTCPStreamTest >> testBytesGoBothWaysInModelTime [
	client start: [
		| socket |
		socket := Socket newTCP.
		socket connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		(Delay forMilliseconds: 100) wait.
		socket sendData: 'ping'.
		self note: { #answer. (self readExactly: 4 from: socket) asString } ].
	server start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 100.
		self note: { #request. (self readExactly: 4 from: accepted) asString }.
		accepted sendData: 'pong' ].
	self runTo: 1000.
	"Connected at 40; the request is written 100 later and takes 20 there, the answer 20 back."
	self
		assert: events asArray
		equals: {
			{ 160. { #request. 'ping' } }.
			{ 180. { #answer. 'pong' } } }
]

{ #category : 'tests' }
DEVSProcessTCPStreamTest >> testTheSameRunGivesTheSameEvents [
	| first |
	first := self traceOfARunWithLoss.
	self assert: self traceOfARunWithLoss equals: first.
	self assert: first first size equals: 1.
	self assert: first third equals: 2
]

{ #category : 'running' }
DEVSProcessTCPStreamTest >> traceOfARunWithLoss [
	"The wish is lost, and a segment of the data, in one run; what comes out is what happened and when."

	simulation := DEVSProcessSimulation seed: 7.
	simulation router defaultLatency: 15.
	events := OrderedCollection new.
	client := simulation addComponentNamed: 'client' address: '10.0.0.1'.
	server := simulation addComponentNamed: 'server' address: '10.0.0.2'.
	simulation router dropNextNMessagesBetween: '10.0.0.1' and: '10.0.0.2' count: 1.
	simulation at: 300 do: [ :each | simulation router dropNextNMessagesBetween: '10.0.0.1' and: '10.0.0.2' count: 1 ].
	self clientSends: (self patternOfSize: 6000) at: 400.
	server start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 100.
		self note: (self readExactly: 6000 from: accepted) hash ].
	self runTo: 5000.
	^ {
		events asArray.
		simulation router deliveredCount.
		simulation router droppedCount.
		simulation log collect: #printString as: Array }
]
