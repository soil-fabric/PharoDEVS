"
A ZnWebSocket between components, in both directions, over a connection that is made with the real handshake of Zinc; a lost frame is sent again; and when the other side is restarted the connection is over for the one who still has it, who makes a new one.
"
Class {
	#name : 'DEVSProcessZincWebSocketTest',
	#superclass : 'DEVSProcessZincTestCase',
	#category : 'DEVS-Processes-Zinc-Tests',
	#package : 'DEVS-Processes-Zinc-Tests'
}

{ #category : 'running' }
DEVSProcessZincWebSocketTest >> echoServerBlock [
	"A WebSocket server on port 80 that greets every connection and then answers each message with the same, behind 'echo '."

	^ [
		ZnWebSocket startServerOn: 80 do: [ :webSocket |
			[ webSocket sendMessage: 'welcome'.
			[ webSocket sendMessage: 'echo ' , webSocket readMessage ] repeat ]
				on: ConnectionClosed , ZnWebSocketClosed
				do: [ :error | error return ] ].
		(Delay forSeconds: 100000) wait ]
]

{ #category : 'tests' }
DEVSProcessZincWebSocketTest >> testALostFrameIsSentAgain [
	| count |
	count := 0.
	"The second segment with bytes from the client: the first is the handshake, the second the frame."
	simulation router dropFirstMessageMatching: [ :message |
		message sourceAddress = '10.0.0.1' and: [
			message payload isData and: [ (count := count + 1) = 2 ] ] ].
	server start: self echoServerBlock.
	client start: [
		| webSocket |
		(Delay forMilliseconds: 100) wait.
		webSocket := ZnWebSocket to: 'ws://server/'.
		self note: webSocket readMessage.
		webSocket sendMessage: 'hi'.
		self note: webSocket readMessage ].
	self runTo: 5000.
	"Greeting at 180; the frame leaves then and is lost, goes again at 380, is there at 400 and the answer at 420."
	self assert: events asArray equals: { { 180. 'welcome' }. { 420. 'echo hi' } }
]

{ #category : 'tests' }
DEVSProcessZincWebSocketTest >> testMessagesGoBothWays [
	server start: self echoServerBlock.
	client start: [
		| webSocket |
		(Delay forMilliseconds: 100) wait.
		webSocket := ZnWebSocket to: 'ws://server/'.
		self note: webSocket readMessage.
		webSocket sendMessage: 'hi'.
		self note: webSocket readMessage.
		webSocket sendMessage: 'there'.
		self note: webSocket readMessage ].
	self runTo: 5000.
	"The handshake is a request and an answer, like any: 140 connected, 160 the request is there, 180 the answer and the greeting."
	self
		assert: events asArray
		equals: {
			{ 180. 'welcome' }.
			{ 220. 'echo hi' }.
			{ 260. 'echo there' } }
]

{ #category : 'tests' }
DEVSProcessZincWebSocketTest >> testTheOtherSideRestartedAndANewConnectionIsMade [
	server start: self echoServerBlock.
	simulation at: 1000 crash: 'server'.
	simulation at: 1200 restart: 'server' with: self echoServerBlock.
	client start: [
		| webSocket |
		(Delay forMilliseconds: 100) wait.
		webSocket := ZnWebSocket to: 'ws://server/'.
		self note: webSocket readMessage.
		webSocket sendMessage: 'one'.
		self note: webSocket readMessage.
		(Delay forMilliseconds: 1500 - Time millisecondClockValue) wait.
		"The server has been gone and is back, and knows nothing of this connection."
		webSocket sendMessage: 'two'.
		self note: ([ webSocket readMessage ] on: Error do: [ :error | error class ]).
		webSocket := ZnWebSocket to: 'ws://server/'.
		self note: webSocket readMessage.
		webSocket sendMessage: 'three'.
		self note: webSocket readMessage ].
	self runTo: 5000.
	self assert: events size equals: 5.
	self assert: (events collect: [ :each | each second ] as: Array) allButFirst equals: { 'echo one'. events third second. 'welcome'. 'echo three' }.
	self assert: (events third second inheritsFrom: Error).
	self assert: (events collect: #first as: Array) equals: #( 180 220 1540 1620 1660 )
]
