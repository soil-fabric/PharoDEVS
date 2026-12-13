"
A ZnClient and a ZnServer, unchanged, in two components: the answer comes after the latency of the router, in model time; a lost segment makes it later but whole, also for a body of many segments; a partition ends the call of the client with its timeout, in model time; a server that crashes in the middle of its answer leaves the client with an error, not waiting; a name is the name of a component, and TLS is an error that says so.
"
Class {
	#name : 'DEVSProcessZincClientServerTest',
	#superclass : 'DEVSProcessZincTestCase',
	#category : 'DEVS-Processes-Zinc-Tests',
	#package : 'DEVS-Processes-Zinc-Tests'
}

{ #category : 'running' }
DEVSProcessZincClientServerTest >> clientGets: aUrl timeout: seconds at: milliseconds [
	"The client waits until that model time, asks for the url and notes what comes: the content, or the class of what went wrong."

	client start: [
		(Delay forMilliseconds: milliseconds) wait.
		self note: ([ ZnClient new
			timeout: seconds;
			url: aUrl;
			get ] on: Error do: [ :error | error class ]) ]
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testAClientGetsTheAnswerOfAServerInAnotherComponent [
	self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: 'hello') ].
	self clientGets: 'http://10.0.0.2:80/' timeout: 5 at: 100.
	self runTo: 5000.
	"The wish goes at 100 and is answered at 140; the request is there at 160 and the answer at 180."
	self assert: events asArray equals: { { 180. 'hello' } }
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testAHostNameIsTheNameOfAComponent [
	self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: 'hello') ].
	self clientGets: 'http://server/' timeout: 5 at: 100.
	self runTo: 5000.
	self assert: events asArray equals: { { 180. 'hello' } }
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testALargeAnswerOfManySegmentsComesWhole [
	| body |
	body := String new: 200000 withAll: $x.
	body at: 100000 put: $y.
	self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: body) ].
	self clientGets: 'http://server/' timeout: 5 at: 100.
	self runTo: 5000.
	self assert: events size equals: 1.
	self assert: events first first equals: 180.
	self assert: events first second equals: body.
	self assert: simulation router deliveredCount > 140
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testALostConnectionWishDelaysTheAnswerByTheTimeOfTheSegment [
	simulation router dropFirstMessageMatching: [ :message | message payload isSyn ].
	self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: 'hello') ].
	self clientGets: 'http://server/' timeout: 5 at: 100.
	self runTo: 5000.
	"The wish is sent again at 300; connected at 340, the request there at 360, the answer at 380."
	self assert: events asArray equals: { { 380. 'hello' } }
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testALostPieceInTheMiddleOfALargeAnswerMakesItLaterButWhole [
	| body |
	body := (1 to: 200000) collect: [ :i | Character value: 97 + (i \\ 26) ] as: String.
	self dropFirstDataFromServerAfter: 50000.
	self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: body) ].
	self clientGets: 'http://server/' timeout: 5 at: 100.
	self runTo: 5000.
	self assert: events size equals: 1.
	self assert: events first second equals: body.
	"Sent at 160, the piece is missing; the first confirmations are there at 200, which starts the time anew; sent again at 400, it is there at 420."
	self assert: events first first equals: 420.
	self assert: simulation router droppedCount equals: 1
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testALostRequestIsSentAgain [
	simulation router dropFirstMessageMatching: [ :message |
		message sourceAddress = '10.0.0.1' and: [ message payload isData ] ].
	self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: 'hello') ].
	self clientGets: 'http://server/' timeout: 5 at: 100.
	self runTo: 5000.
	"The request left at 140 and was lost; again at 340, there at 360, the answer at 380."
	self assert: events asArray equals: { { 380. 'hello' } }
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testANameNobodyHasIsALookupFailureAndNothingIsSent [
	self clientGets: 'http://nobody/' timeout: 5 at: 100.
	self runTo: 1000.
	self assert: events asArray equals: { { 100. NameLookupFailure } }.
	self assert: simulation router deliveredCount equals: 0
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testAPartitionBeforeTheConnectionEndsInTheTimeoutOfTheClient [
	simulation at: 50 do: [ :each | each router simulateNetworkPartition: '10.0.0.1' and: '10.0.0.2' ].
	self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: 'hello') ].
	self clientGets: 'http://server/' timeout: 2 at: 100.
	self runTo: 10000.
	self assert: events asArray equals: { { 2100. ConnectionTimedOut } }
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testAPartitionWhileTheClientWaitsForTheAnswerEndsInTheTimeoutOfTheClient [
	simulation at: 130 do: [ :each | each router simulateNetworkPartition: '10.0.0.1' and: '10.0.0.2' ].
	self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: 'hello') ].
	self clientGets: 'http://server/' timeout: 2 at: 100.
	self runTo: 10000.
	"Connected at 140, and the request never gets anywhere; the wait for the answer began then."
	self assert: events asArray equals: { { 2140. ConnectionTimedOut } }
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testAServerThatCrashesInTheMiddleOfItsAnswerLeavesTheClientWithAnError [
	| body |
	body := String new: 20000 withAll: $x.
	self dropFirstDataFromServerAfter: 5000.
	simulation at: 170 crash: 'server'.
	self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: body) ].
	self clientGets: 'http://server/' timeout: 2 at: 100.
	self runTo: 10000.
	"What was sent in order before the lost piece is read at 180; the rest cannot come, the server is gone."
	self assert: events asArray equals: { { 2180. ConnectionTimedOut } }
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testAServerThatDoesNotCrashAnswersTheSameRequestWhole [
	| body |
	body := String new: 20000 withAll: $x.
	self dropFirstDataFromServerAfter: 5000.
	self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: body) ].
	self clientGets: 'http://server/' timeout: 2 at: 100.
	self runTo: 10000.
	self assert: events size equals: 1.
	self assert: events first second equals: body
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testHTTPSIsAnErrorThatSaysSoAndNoSocketIsOpened [
	self startServerAnswering: [ :request | ZnResponse ok: (ZnEntity text: 'hello') ].
	client start: [
		self note: ([ ZnClient new url: 'https://10.0.0.2/'; get ] on: Error do: [ :error | { error class. error messageText } ]).
		self note: ([ ZnWebSocket to: 'wss://10.0.0.2/' ] on: Error do: [ :error | error class ]) ].
	self runTo: 1000.
	self assert: events first second first equals: DEVSProcessTLSNotSimulated.
	self assert: (events first second second includesSubstring: 'TLS is not simulated').
	self assert: events second second equals: DEVSProcessTLSNotSimulated.
	self assert: simulation router deliveredCount equals: 0.
	self assert: client tcp connectionCount equals: 0
]

{ #category : 'tests' }
DEVSProcessZincClientServerTest >> testLocalhostIsTheComponentItself [
	simulation router setLatencyBetween: '10.0.0.2' and: '10.0.0.2' delay: 1.
	server start: [
		(ZnServer on: 80)
			onRequestRespond: [ :request | ZnResponse ok: (ZnEntity text: 'self') ];
			start.
		(Delay forMilliseconds: 10) wait.
		self note: (ZnClient new url: 'http://localhost/'; get).
		(Delay forSeconds: 100000) wait ].
	self runTo: 1000.
	"Latency 1: the wish, the answer, the request, the answer."
	self assert: events asArray equals: { { 14. 'self' } }
]
