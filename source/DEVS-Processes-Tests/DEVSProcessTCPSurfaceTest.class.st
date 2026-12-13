"
The messages that the stream classes of Pharo send to a socket - SocketStream, the Zodiac streams, Zinc itself - and that the simulated TCP socket has to answer as the plugin socket does, each on its own, without Zinc: sending and receiving in all the forms they come in, the waiting that ends in a block, the address. Which of these a stream class uses depends on the version of Pharo and Zinc in the image: a stock image has SocketStream as the stream class of Zinc, an image that loaded Zinc anew has the Zodiac one. The last test reads the stream classes of the image at hand and asks the socket for every message they send to one.
"
Class {
	#name : 'DEVSProcessTCPSurfaceTest',
	#superclass : 'DEVSProcessTCPTestCase',
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessTCPSurfaceTest >> clientDo: clientBlock serverDo: serverBlock [
	"A connection from the client to port 80 of the server; each side gets its socket in a block that runs as a process of its component, at the time the connection is made: the client at 40, when the answer to its wish is there, the server at 60, when its confirmation is."

	client start: [
		| socket |
		socket := Socket newTCP.
		socket connectTo: #[ 10 0 0 2 ] port: 80 waitForConnectionFor: 5.
		clientBlock value: socket.
		(Delay forSeconds: 1000) wait ].
	server start: [
		| listener accepted |
		listener := Socket newTCP.
		listener listenOn: 80 backlogSize: 8.
		accepted := listener waitForAcceptFor: 100.
		serverBlock value: accepted.
		(Delay forSeconds: 1000) wait ]
]

{ #category : 'running' }
DEVSProcessTCPSurfaceTest >> sendAt: milliseconds from: aSocket the: aByteArray [
	(Delay forMilliseconds: milliseconds - Time millisecondClockValue) wait.
	aSocket sendData: aByteArray
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testAddressIsTheLocalAddress [
	self
		clientDo: [ :socket | self note: { socket address. socket address = socket localAddress } ]
		serverDo: [ :socket | self note: socket address ].
	self runTo: 1000.
	self
		assert: events asArray
		equals: {
			{ 40. { #[ 10 0 0 1 ] asSocketAddress. true } }.
			{ 60. #[ 10 0 0 2 ] asSocketAddress } }
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testReceiveAvailableDataIntoDoesNotWait [
	| buffer |
	buffer := ByteArray new: 10.
	self
		clientDo: [ :socket | self sendAt: 100 from: socket the: #[ 1 2 3 ] ]
		serverDo: [ :socket |
			"Nothing there at 60: no waiting, nothing."
			self note: (socket receiveAvailableDataInto: buffer startingAt: 1).
			(Delay forMilliseconds: 200) wait.
			self note: (socket receiveAvailableDataInto: buffer startingAt: 4).
			self note: (socket receiveAvailableDataInto: buffer) ].
	self runTo: 1000.
	"Written at 100, there at 120; the Delay of 200, from 60, ends at 260."
	self assert: events asArray equals: { { 60. 0 }. { 260. 3 }. { 260. 0 } }.
	self assert: buffer equals: #[ 0 0 0 1 2 3 0 0 0 0 ]
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testReceiveAvailableDataIntoTakesWhatFits [
	| buffer |
	buffer := ByteArray new: 2.
	self
		clientDo: [ :socket | self sendAt: 100 from: socket the: #[ 1 2 3 4 5 ] ]
		serverDo: [ :socket |
			socket waitForDataFor: 5.
			self note: (socket receiveAvailableDataInto: buffer).
			self note: (socket receiveAvailableDataInto: buffer).
			self note: buffer copy ].
	self runTo: 1000.
	self assert: events asArray equals: { { 120. 2 }. { 120. 2 }. { 120. #[ 3 4 ] } }
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testReceiveDataIntoStartingAtAnswersZeroWhenTheConnectionEnded [
	| buffer |
	buffer := ByteArray new: 10.
	self
		clientDo: [ :socket |
			self sendAt: 100 from: socket the: #[ 1 2 3 ].
			socket closeAndDestroy ]
		serverDo: [ :socket |
			self note: (socket receiveDataInto: buffer startingAt: 5).
			self note: (socket receiveDataInto: buffer startingAt: 5).
			self note: socket isConnected ].
	self runTo: 1000.
	"The end is read as zero, once, and then it is over."
	self assert: events asArray equals: { { 120. 3 }. { 120. 0 }. { 120. false } }.
	self assert: buffer equals: #[ 0 0 0 0 1 2 3 0 0 0 ]
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testReceiveDataIntoWaitsForDataOnce [
	| buffer |
	buffer := ByteArray new: 10.
	self
		clientDo: [ :socket | self sendAt: 100 from: socket the: #[ 1 2 3 ] ]
		serverDo: [ :socket | self note: (socket receiveDataInto: buffer) ].
	self runTo: 1000.
	self assert: events asArray equals: { { 120. 3 } }.
	self assert: buffer equals: #[ 1 2 3 0 0 0 0 0 0 0 ]
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testReceiveDataSignallingClosedIntoSignalsWhenTheConnectionIsOver [
	| buffer |
	buffer := ByteArray new: 10.
	self
		clientDo: [ :socket |
			self sendAt: 100 from: socket the: #[ 1 2 3 ].
			socket closeAndDestroy ]
		serverDo: [ :socket |
			self note: (socket receiveDataSignallingClosedInto: buffer startingAt: 1).
			[ socket receiveDataSignallingClosedInto: buffer startingAt: 1 ]
				on: ConnectionClosed
				do: [ :error | self note: error class ] ].
	self runTo: 1000.
	self assert: events asArray equals: { { 120. 3 }. { 120. ConnectionClosed } }
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testReceiveDataSignallingTimeoutIntoSignalsTheTimeout [
	| buffer |
	buffer := ByteArray new: 10.
	self
		clientDo: [ :socket | self sendAt: 1500 from: socket the: #[ 7 8 ] ]
		serverDo: [ :socket |
			[ socket receiveDataSignallingTimeout: 1 into: buffer startingAt: 1 ]
				on: ConnectionTimedOut
				do: [ :error | self note: error class ].
			self note: (socket receiveDataSignallingTimeout: 5 into: buffer startingAt: 3) ].
	self runTo: 5000.
	"Waiting began at 60, and ends at 1060; the data is there at 1520."
	self assert: events asArray equals: { { 1060. ConnectionTimedOut }. { 1520. 2 } }.
	self assert: buffer equals: #[ 0 0 7 8 0 0 0 0 0 0 ]
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testReceiveDataTimeoutIntoAnswersZeroOnTimeoutAndWhenClosed [
	| buffer |
	buffer := ByteArray new: 10.
	self
		clientDo: [ :socket |
			self sendAt: 1500 from: socket the: #[ 7 8 ].
			socket closeAndDestroy ]
		serverDo: [ :socket |
			self note: (socket receiveDataTimeout: 1 into: buffer).
			self note: (socket receiveDataTimeout: 5 into: buffer startingAt: 2).
			self note: (socket receiveDataTimeout: 5 into: buffer startingAt: 2) ].
	self runTo: 5000.
	"Zero at 1060, nothing in time; the data at 1520; then the end of the stream, and nothing to read."
	self assert: events asArray equals: { { 1060. 0 }. { 1520. 2 }. { 1520. 0 } }.
	self assert: buffer equals: #[ 0 7 8 0 0 0 0 0 0 0 ]
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testReceiveSomeDataIntoDoesNotWait [
	| buffer |
	buffer := ByteArray new: 10.
	self
		clientDo: [ :socket | self sendAt: 100 from: socket the: #[ 1 2 3 4 5 ] ]
		serverDo: [ :socket |
			self note: (socket receiveSomeDataInto: buffer).
			socket waitForDataFor: 5.
			self note: (socket receiveSomeDataInto: buffer startingAt: 8).
			self note: (socket receiveSomeDataInto: buffer startingAt: 8) ].
	self runTo: 1000.
	"Only three fit from 8 on; the other two are taken at 8 again, over the first two of those."
	self assert: events asArray equals: { { 60. 0 }. { 120. 3 }. { 120. 2 } }.
	self assert: buffer equals: #[ 0 0 0 0 0 0 0 4 5 3 ]
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testSendDataCountSendsMoreThanASegment [
	| data |
	data := self patternOfSize: 5000.
	self
		clientDo: [ :socket | socket sendData: data count: 4000 ]
		serverDo: [ :socket | self note: (self readExactly: 4000 from: socket) ].
	self runTo: 2000.
	self assert: events asArray equals: { { 60. (data first: 4000) } }
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testSendDataCountSendsThatManyBytes [
	self
		clientDo: [ :socket | socket sendData: #[ 1 2 3 4 5 ] count: 3 ]
		serverDo: [ :socket |
			| buffer |
			buffer := ByteArray new: 10.
			socket waitForDataFor: 5.
			self note: (socket receiveSomeDataInto: buffer).
			self note: socket dataAvailable.
			self note: (buffer first: 4) ].
	self runTo: 1000.
	self assert: events asArray equals: { { 60. 3 }. { 60. false }. { 60. #[ 1 2 3 0 ] } }
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testSendSomeDataAnswersTheNumberOfBytes [
	self
		clientDo: [ :socket | self note: (socket sendSomeData: #[ 1 2 3 ]) ]
		serverDo: [ :socket | self note: (self readExactly: 3 from: socket) ].
	self runTo: 1000.
	self assert: events asArray equals: { { 40. 3 }. { 60. #[ 1 2 3 ] } }
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testTheSocketUnderstandsWhatTheStreamClassesOfTheImageSendToOne [
	"Reads the methods of the stream classes that are in this image - SocketStream, Zodiac, Zinc - for every message that goes to a variable that holds a socket, and asks the socket. So it checks whatever version of Pharo and Zinc is there, a stock image in CI as well as a development image. A send that cannot be reached from a simulation can be left out here, with a word why."

	| packages classes sent missing |
	packages := #( 'Zinc-HTTP' 'Zodiac-Core' ).
	classes := Smalltalk allClasses select: [ :each |
		each == SocketStream or: [ packages includes: each package name ] ].
	sent := Dictionary new.
	classes do: [ :each |
		{ each. each class } do: [ :behavior |
			behavior methods do: [ :method |
				method ast nodesDo: [ :node |
					(node isMessage
						and: [ node receiver isVariable
							and: [ node receiver name ~= 'Socket'
								and: [ node receiver name asLowercase endsWith: 'socket' ] ] ])
						ifTrue: [
							(sent at: node selector ifAbsentPut: [ OrderedCollection new ])
								add: method printString ] ] ] ] ].
	missing := sent keys reject: [ :selector | DEVSProcessTCPSocket canUnderstand: selector ].
	self
		assert: missing isEmpty
		description: 'The simulated TCP socket does not understand: ' , (', ' join: (missing asSortedCollection collect: [ :selector | selector , ' (sent in ' , (sent at: selector) first , ')' ]))
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testWaitForDataForIfClosedIfTimedOutSaysWhichEndedTheWait [
	self
		clientDo: [ :socket |
			self sendAt: 1500 from: socket the: #[ 7 ].
			(Delay forMilliseconds: 500) wait.
			socket closeAndDestroy ]
		serverDo: [ :socket |
			self note: (socket waitForDataFor: 1 ifClosed: [ #closed ] ifTimedOut: [ #timedOut ]).
			self note: (socket waitForDataFor: 5 ifClosed: [ #closed ] ifTimedOut: [ #timedOut ]).
			socket receiveSomeDataInto: (ByteArray new: 4).
			self note: (socket waitForDataFor: 5 ifClosed: [ #closed ] ifTimedOut: [ #timedOut ]).
			"The end of the stream is there to read, once; after it, it is over."
			socket receiveSomeDataInto: (ByteArray new: 4).
			self note: (socket waitForDataFor: 5 ifClosed: [ #closed ] ifTimedOut: [ #timedOut ]) ].
	self runTo: 5000.
	self
		assert: (events collect: #second) asArray
		equals: { #timedOut. true. true. #closed }
]

{ #category : 'tests' }
DEVSProcessTCPSurfaceTest >> testWaitForDataIfClosedWaitsAsLongAsItTakes [
	self
		clientDo: [ :socket |
			self sendAt: 3000 from: socket the: #[ 7 ].
			(Delay forMilliseconds: 500) wait.
			socket closeAndDestroy ]
		serverDo: [ :socket |
			self note: (socket waitForDataIfClosed: [ #closed ]).
			socket receiveSomeDataInto: (ByteArray new: 4).
			(Delay forMilliseconds: 1) wait.
			self note: (socket waitForDataIfClosed: [ #closed ]).
			socket receiveSomeDataInto: (ByteArray new: 4).
			self note: (socket waitForDataIfClosed: [ #closed ]) ].
	self runTo: 6000.
	self
		assert: events asArray
		equals: { { 3020. true }. { 3520. true }. { 3520. #closed } }
]
