"
A TCP socket of a simulated component. What Socket newTCP answers to a process of a component while a run is going (DEVSProcessHooks); outside a component it is still the real thing.

The connection is a state machine over datagrams of the router: #syn, #synAck, the first #ack, #data, #fin and #rst are one message each (DEVSProcessTCPSegment), so latency, loss and partition act on every one of them. A connection is made with three of them; a #syn for a port nobody listens on is answered with #rst, which is ConnectionRefused, and one that is not answered at all ends in ConnectionTimedOut after the time the caller gave. A listening socket has a queue of accepted connections; one that was accepted by the stack but not yet picked up with #waitForAcceptFor: waits there.

The stream is ordered. Every segment has a sequence number and is confirmed by the other end with the number it expects next. A segment that is not confirmed is sent again after a time in model time, twice as late each time, up to a number of tries and then no more; the connection says nothing about it - whoever waits for an answer sees the timeout of the call they made. The receiver hands over bytes in order only, keeps what came too early, and throws away what it has already got (and confirms it again). Sending never waits: there is no flow control, and #waitForSendDoneFor: is true at once. All timers are alarms of the component, so they run in model time and a crash takes them with it.

Close is orderly: #close sends a #fin after the bytes before it. The other end reads what came, then sees the end: the socket is not connected any more once the end was read, as with the plugin socket, and #waitForDataFor: signals ConnectionClosed. #closeAndDestroy does the same and lets go of the socket without waiting for the other end; the connection stays in the stack until both ends have finished. #destroy aborts: a #rst goes out, and the other end sees ConnectionClosed at once. A #rst that arrives does the same here. Data that arrives at a socket that was closed is answered with a #rst, as a real stack does.

The messages are those of the plugin socket that Zinc and its ZdcSocketStream use: #connectTo:port:waitForConnectionFor:, #listenOn:backlogSize: (and with an interface), #waitForAcceptFor:, #isConnected, #isOtherEndClosed, #dataAvailable, #waitForDataFor:, #primSocket:receiveDataInto:startingAt:count: with #socketHandle, #sendSomeData:startIndex:count:, #waitForSendDoneFor:, #close, #closeAndDestroy, #destroy, #setOption:value: and the addresses and ports of both ends.
"
Class {
	#name : 'DEVSProcessTCPSocket',
	#superclass : 'Object',
	#instVars : [
		'component',
		'state',
		'localPort',
		'remoteAddress',
		'remotePort',
		'listener',
		'backlog',
		'acceptQueue',
		'halfOpen',
		'signal',
		'inbound',
		'inboundOffset',
		'inboundSize',
		'outOfOrder',
		'receiveNext',
		'sendNext',
		'unacked',
		'retransmitAlarm',
		'retransmitCount',
		'peerFinished',
		'endOfStreamRead',
		'localFinished',
		'finAcked',
		'reset',
		'refused',
		'destroyed'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'instance creation' }
DEVSProcessTCPSocket class >> component: aComponent [
	^ self new
		setComponent: aComponent;
		yourself
]

{ #category : 'private' }
DEVSProcessTCPSocket >> abandon [
	"The caller gave up connecting: nothing is said to the other end, and nothing stays behind."

	self becomeGone
]

{ #category : 'private' }
DEVSProcessTCPSocket >> abortWithReset [
	self sendReset.
	self becomeGone.
	self wake
]

{ #category : 'accessing' }
DEVSProcessTCPSocket >> accept [
	"The next connection, however long it takes."

	^ self waitForAcceptFor: nil
]

{ #category : 'listening' }
DEVSProcessTCPSocket >> acceptSyn: aMessage [
	"A connection wish for the port this socket listens on. With the queue full it is not answered, so the other end tries again."

	| connection |
	acceptQueue size + halfOpen >= backlog ifTrue: [ ^ self ].
	connection := self class component: component.
	connection beAcceptedFrom: aMessage by: self.
	halfOpen := halfOpen + 1
]

{ #category : 'accessing' }
DEVSProcessTCPSocket >> address [
	"Shortcut, as in the plugin socket."

	^ self localAddress
]

{ #category : 'accepting' }
DEVSProcessTCPSocket >> beAcceptedFrom: aMessage by: aListener [
	"A new connection for a #syn: it answers with #synAck and counts as made when the first #ack comes."

	listener := aListener.
	state := #accepting.
	localPort := aMessage destinationPort.
	remoteAddress := aMessage sourceAddress.
	remotePort := aMessage sourcePort.
	receiveNext := 1.
	component tcp register: self.
	self queue: (DEVSProcessTCPSegment kind: #synAck sequence: 0 acknowledgement: 1 bytes: nil)
]

{ #category : 'private' }
DEVSProcessTCPSocket >> becomeGone [
	"The connection is over for good, one way or the other: no timer, nothing buffered, not in the stack."

	state == #accepting ifTrue: [ listener halfOpenEnded ].
	state := #gone.
	self cancelRetransmit.
	unacked removeAll.
	outOfOrder removeAll.
	inbound removeAll.
	inboundOffset := 0.
	inboundSize := 0.
	component tcp unregister: self
]

{ #category : 'private' }
DEVSProcessTCPSocket >> bytesOf: aStringOrByteArray from: start count: count [
	^ (aStringOrByteArray copyFrom: start to: start + count - 1) asByteArray
]

{ #category : 'private' }
DEVSProcessTCPSocket >> cancelRetransmit [
	retransmitAlarm ifNotNil: [ :alarm |
		component cancelAlarm: alarm.
		retransmitAlarm := nil ]
]

{ #category : 'operations' }
DEVSProcessTCPSocket >> close [
	"Orderly: what was written goes out, then the end. The stream stays open for what the other end still sends."

	state == #established ifFalse: [ ^ self ].
	localFinished ifTrue: [ ^ self ].
	localFinished := true.
	self queue: (DEVSProcessTCPSegment kind: #fin sequence: sendNext acknowledgement: receiveNext bytes: nil)
]

{ #category : 'operations' }
DEVSProcessTCPSocket >> closeAndDestroy [
	self closeAndDestroy: 0
]

{ #category : 'operations' }
DEVSProcessTCPSocket >> closeAndDestroy: seconds [
	"Close orderly, and let go of the socket: what is left of the connection goes on in the stack. Unlike the plugin socket it does not wait for the other end to close."

	destroyed ifTrue: [ ^ self ].
	state == #listening ifTrue: [ ^ self destroy ].
	(state == #connecting or: [ state == #new ]) ifTrue: [ ^ self destroy ].
	self close.
	destroyed := true
]

{ #category : 'connecting' }
DEVSProcessTCPSocket >> connectTo: hostAddress port: aPort [
	^ self connectTo: hostAddress port: aPort waitForConnectionFor: 45
]

{ #category : 'connecting' }
DEVSProcessTCPSocket >> connectTo: hostAddress port: aPort waitForConnectionFor: seconds [
	"Send the connection wish and wait, in model time, until the connection is made. Signals ConnectionRefused if the other end has nobody listening, ConnectionTimedOut if no answer came in that many seconds and ConnectionClosed if the connection was aborted meanwhile."

	| deadline |
	state == #new ifFalse: [ ^ self error: 'The socket has been used already.' ].
	remoteAddress := self stringOfAddress: hostAddress.
	remotePort := aPort.
	localPort := component tcp newClientPort.
	state := #connecting.
	component tcp register: self.
	self queue: (DEVSProcessTCPSegment kind: #syn sequence: 0 acknowledgement: 0 bytes: nil).
	deadline := self deadlineAfter: seconds.
	[ state == #connecting ] whileTrue: [
		(self waitUntil: deadline) ifFalse: [
			self abandon.
			^ ConnectionTimedOut signal: 'Cannot connect to ' , remoteAddress , ':' , aPort printString ] ].
	refused ifTrue: [ ^ (ConnectionRefused host: remoteAddress port: aPort) signal ].
	state == #established ifFalse: [
		^ ConnectionClosed signal: 'Connection aborted to ' , remoteAddress , ':' , aPort printString ]
]

{ #category : 'listening' }
DEVSProcessTCPSocket >> connectionEstablished: aConnection [
	"The handshake of a connection that this socket accepted is over."

	halfOpen := halfOpen - 1.
	destroyed ifTrue: [ ^ aConnection abortWithReset ].
	acceptQueue addLast: aConnection.
	self wake
]

{ #category : 'private' }
DEVSProcessTCPSocket >> copy: count bytesOf: aByteArray from: sourceStart into: aStringOrByteArray at: targetStart [
	aStringOrByteArray isString
		ifTrue: [
			0 to: count - 1 do: [ :i |
				aStringOrByteArray at: targetStart + i put: (Character value: (aByteArray at: sourceStart + i)) ] ]
		ifFalse: [ aStringOrByteArray replaceFrom: targetStart to: targetStart + count - 1 with: aByteArray startingAt: sourceStart ]
]

{ #category : 'testing' }
DEVSProcessTCPSocket >> dataAvailable [
	"Bytes are there, or the end of the stream is: reading says which."

	^ inboundSize > 0 or: [ peerFinished and: [ endOfStreamRead not ] ]
]

{ #category : 'private' }
DEVSProcessTCPSocket >> deadlineAfter: seconds [
	"The model time at which waiting for that many seconds ends; nil for waiting as long as it takes."

	^ seconds ifNotNil: [ component now + (seconds * 1000) rounded ]
]

{ #category : 'private' }
DEVSProcessTCPSocket >> deliver: aSegment [
	"In order, at last: the bytes are there to read, or the end of the stream is."

	aSegment isData
		ifTrue: [
			inbound addLast: aSegment bytes.
			inboundSize := inboundSize + aSegment bytes size ]
		ifFalse: [ peerFinished := true ].
	receiveNext := aSegment endSequence
]

{ #category : 'operations' }
DEVSProcessTCPSocket >> destroy [
	"Abort: the other end is told with a #rst, and sees the connection closed at once."

	| wasListening |
	destroyed ifTrue: [ ^ self ].
	destroyed := true.
	wasListening := state == #listening.
	wasListening ifTrue: [
		component tcp unlisten: self.
		acceptQueue do: [ :each | each abortWithReset ].
		acceptQueue removeAll.
		state := #gone.
		^ self wake ].
	(state == #established or: [ state == #accepting or: [ state == #connecting ] ]) ifTrue: [
		self sendReset.
		self becomeGone.
		self wake ]
]

{ #category : 'operations' }
DEVSProcessTCPSocket >> dropQuietly [
	"The component is gone or goes on without this connection: no word to the other end, no wake-up for a process that is no more."

	destroyed := true.
	state := #gone.
	self cancelRetransmit.
	unacked removeAll.
	outOfOrder removeAll.
	inbound removeAll.
	inboundSize := 0.
	acceptQueue removeAll
]

{ #category : 'private' }
DEVSProcessTCPSocket >> establishAccepted [
	state := #established.
	listener connectionEstablished: self
]

{ #category : 'private' }
DEVSProcessTCPSocket >> finishIfDone [
	"Both ends have said their end and the end of ours is confirmed: nothing more will come."

	(finAcked and: [ peerFinished ]) ifFalse: [ ^ self ].
	state := #closed.
	self cancelRetransmit.
	component tcp unregister: self
]

{ #category : 'listening' }
DEVSProcessTCPSocket >> halfOpenEnded [
	halfOpen := halfOpen - 1
]

{ #category : 'initialization' }
DEVSProcessTCPSocket >> initializeConnection [
	state := #new.
	signal := Semaphore new.
	inbound := OrderedCollection new.
	inboundOffset := 0.
	inboundSize := 0.
	outOfOrder := Dictionary new.
	receiveNext := 0.
	sendNext := 0.
	unacked := OrderedCollection new.
	retransmitCount := 0.
	peerFinished := false.
	endOfStreamRead := false.
	localFinished := false.
	finAcked := false.
	reset := false.
	refused := false.
	destroyed := false.
	halfOpen := 0.
	backlog := 0.
	acceptQueue := OrderedCollection new
]

{ #category : 'testing' }
DEVSProcessTCPSocket >> isConnected [
	"As the plugin socket: connected until this end closed, or the other end's end was read, or the connection was aborted."

	^ state == #established and: [ localFinished not and: [ endOfStreamRead not ] ]
]

{ #category : 'testing' }
DEVSProcessTCPSocket >> isOtherEndClosed [
	^ endOfStreamRead or: [ reset ]
]

{ #category : 'testing' }
DEVSProcessTCPSocket >> isThisEndClosed [
	^ localFinished
]

{ #category : 'testing' }
DEVSProcessTCPSocket >> isValid [
	^ destroyed not
]

{ #category : 'testing' }
DEVSProcessTCPSocket >> isWaitingForConnection [
	^ state == #connecting
]

{ #category : 'accessing' }
DEVSProcessTCPSocket >> listenOn: aPort backlogSize: aNumber [
	^ self listenOn: aPort backlogSize: aNumber interface: nil
]

{ #category : 'accessing' }
DEVSProcessTCPSocket >> listenOn: aPort backlogSize: aNumber interface: anAddress [
	"Listen on that port - 0 is any free one - of the component. The interface is not looked at: a component has one address."

	state == #new ifFalse: [ ^ self error: 'The socket has been used already.' ].
	localPort := component tcp listen: self on: aPort.
	backlog := aNumber.
	state := #listening
]

{ #category : 'accessing' }
DEVSProcessTCPSocket >> localAddress [
	^ self socketAddressOf: component address
]

{ #category : 'accessing' }
DEVSProcessTCPSocket >> localPort [
	^ localPort
]

{ #category : 'accessing' }
DEVSProcessTCPSocket >> port [
	^ localPort
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> primSocket: aHandle receiveDataInto: aStringOrByteArray startingAt: start count: count [
	^ self receiveSomeDataInto: aStringOrByteArray startingAt: start count: count
]

{ #category : 'printing' }
DEVSProcessTCPSocket >> printOn: aStream [
	aStream << 'simulated TCP socket ' << component address asString << ':' << localPort printString.
	remotePort ifNotNil: [ aStream << ' -> ' << remoteAddress asString << ':' << remotePort printString ].
	aStream << ' (' << state << ')'
]

{ #category : 'private' }
DEVSProcessTCPSocket >> processAcknowledgement: anInteger [
	"What the other end has now confirmed is not sent again; a confirmation that gets anywhere starts the timer anew."

	| progressed |
	progressed := false.
	[ unacked notEmpty and: [ unacked first endSequence <= anInteger ] ] whileTrue: [
		unacked removeFirst isFin ifTrue: [ finAcked := true ].
		progressed := true ].
	progressed ifFalse: [ ^ self ].
	retransmitCount := 0.
	self cancelRetransmit.
	unacked notEmpty ifTrue: [ self scheduleRetransmit ]
]

{ #category : 'private' }
DEVSProcessTCPSocket >> queue: aSegment [
	"A segment that has to be confirmed: sent now and again until it is."

	unacked addLast: aSegment.
	sendNext := aSegment endSequence.
	self transmit: aSegment.
	retransmitAlarm ifNil: [ self scheduleRetransmit ]
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> receiveAvailableDataInto: aStringOrByteArray [
	^ self receiveAvailableDataInto: aStringOrByteArray startingAt: 1
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> receiveAvailableDataInto: aStringOrByteArray startingAt: startIndex [
	"All that is there and fits, no waiting. Answers the number of bytes."

	| position bytesRead |
	position := startIndex.
	[ self dataAvailable and: [ position - 1 < aStringOrByteArray size ] ] whileTrue: [
		bytesRead := self receiveSomeDataInto: aStringOrByteArray startingAt: position.
		bytesRead = 0 ifTrue: [ ^ position - startIndex ].
		position := position + bytesRead ].
	^ position - startIndex
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> receiveDataInto: aStringOrByteArray [
	^ self receiveDataInto: aStringOrByteArray startingAt: 1
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> receiveDataInto: aStringOrByteArray startingAt: start [
	"Waits for data once, as long as it takes. The answer is zero when the connection ended before there was any."

	| bytesRead closed |
	bytesRead := 0.
	closed := false.
	[ closed not and: [ bytesRead = 0 ] ] whileTrue: [
		self waitForDataIfClosed: [ closed := true ].
		bytesRead := self receiveSomeDataInto: aStringOrByteArray startingAt: start ].
	^ bytesRead
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> receiveDataSignallingClosedInto: aStringOrByteArray startingAt: start [
	"Waits until something is read; signals ConnectionClosed if the connection is over, ConnectionTimedOut after the standard timeout."

	| bytesRead |
	bytesRead := 0.
	[ bytesRead = 0 ] whileTrue: [
		self waitForData.
		bytesRead := self receiveSomeDataInto: aStringOrByteArray startingAt: start ].
	^ bytesRead
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> receiveDataSignallingTimeout: seconds into: aStringOrByteArray startingAt: start [
	"Waits for data once for that many seconds; signals ConnectionTimedOut or ConnectionClosed."

	self waitForDataFor: seconds.
	^ self receiveSomeDataInto: aStringOrByteArray startingAt: start
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> receiveDataTimeout: seconds into: aStringOrByteArray [
	^ self receiveDataTimeout: seconds into: aStringOrByteArray startingAt: 1
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> receiveDataTimeout: seconds into: aStringOrByteArray startingAt: start [
	"Waits for data once for that many seconds. The answer is zero if there was none in time or the connection ended."

	self waitForDataFor: seconds ifClosed: [  ] ifTimedOut: [  ].
	^ self receiveSomeDataInto: aStringOrByteArray startingAt: start
]

{ #category : 'private' }
DEVSProcessTCPSocket >> receiveReset [
	"The other end has no such connection, or it ended it: here it is over, now."

	state == #connecting ifTrue: [ refused := true ].
	reset := true.
	peerFinished := false.
	self becomeGone.
	self wake
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> receiveSegment: aSegment [
	"What the stack gives a connection that this socket has. Answers true: it was wanted."

	aSegment isReset ifTrue: [
		self receiveReset.
		^ true ].
	state == #connecting ifTrue: [
		self receiveWhileConnecting: aSegment.
		^ true ].
	state == #accepting ifTrue: [
		self receiveWhileAccepting: aSegment.
		^ true ].
	state == #established ifTrue: [ self receiveWhileEstablished: aSegment ].
	^ true
]

{ #category : 'private' }
DEVSProcessTCPSocket >> receiveSequenced: aSegment [
	"#data or #fin: delivered when it is the next one, kept when it came before the ones that are missing, thrown away when it is there already - and confirmed in each case, which is what tells the other end what is missing."

	| next |
	destroyed ifTrue: [
		aSegment isData ifTrue: [ ^ self abortWithReset ] ].
	aSegment sequence < receiveNext ifTrue: [ ^ self sendAcknowledgement ].
	aSegment sequence > receiveNext ifTrue: [
		outOfOrder at: aSegment sequence ifAbsentPut: [ aSegment ].
		^ self sendAcknowledgement ].
	self deliver: aSegment.
	[ (next := outOfOrder removeKey: receiveNext ifAbsent: [ nil ]) notNil ] whileTrue: [ self deliver: next ].
	self sendAcknowledgement.
	self wake
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> receiveSomeDataInto: aStringOrByteArray [
	^ self receiveSomeDataInto: aStringOrByteArray startingAt: 1
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> receiveSomeDataInto: aStringOrByteArray startingAt: start [
	"What is there, no waiting; as many bytes as fit from start on."

	^ self receiveSomeDataInto: aStringOrByteArray startingAt: start count: aStringOrByteArray size - start + 1
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> receiveSomeDataInto: aStringOrByteArray startingAt: start count: count [
	"What is there, up to count bytes, and no waiting. With nothing there, zero; at the end of the stream, that is read once and the socket is no longer connected."

	| taken chunk available piece |
	inboundSize = 0 ifTrue: [
		peerFinished ifTrue: [ endOfStreamRead := true ].
		^ 0 ].
	taken := 0.
	[ taken < (count min: inboundSize) ] whileTrue: [
		chunk := inbound first.
		available := chunk size - inboundOffset.
		piece := (count min: inboundSize) - taken min: available.
		self
			copy: piece
			bytesOf: chunk
			from: inboundOffset + 1
			into: aStringOrByteArray
			at: start + taken.
		taken := taken + piece.
		inboundOffset := inboundOffset + piece.
		inboundOffset = chunk size ifTrue: [
			inbound removeFirst.
			inboundOffset := 0 ] ].
	inboundSize := inboundSize - taken.
	^ taken
]

{ #category : 'private' }
DEVSProcessTCPSocket >> receiveWhileAccepting: aSegment [
	aSegment isSyn ifTrue: [
		"Our answer got lost: again."
		^ self transmit: unacked first ].
	aSegment acknowledgement >= 1 ifFalse: [ ^ self ].
	self establishAccepted.
	self receiveWhileEstablished: aSegment
]

{ #category : 'private' }
DEVSProcessTCPSocket >> receiveWhileConnecting: aSegment [
	aSegment kind == #synAck ifFalse: [ ^ self ].
	aSegment acknowledgement >= 1 ifFalse: [ ^ self ].
	self processAcknowledgement: aSegment acknowledgement.
	receiveNext := 1.
	state := #established.
	self sendAcknowledgement.
	self wake
]

{ #category : 'private' }
DEVSProcessTCPSocket >> receiveWhileEstablished: aSegment [
	aSegment isSyn ifTrue: [ ^ self ].
	aSegment kind == #synAck ifTrue: [
		"Our confirmation got lost: again."
		^ self sendAcknowledgement ].
	self processAcknowledgement: aSegment acknowledgement.
	(aSegment isData or: [ aSegment isFin ]) ifTrue: [ self receiveSequenced: aSegment ].
	self finishIfDone
]

{ #category : 'accessing' }
DEVSProcessTCPSocket >> remoteAddress [
	^ remoteAddress ifNotNil: [ :address | self socketAddressOf: address ]
]

{ #category : 'accessing' }
DEVSProcessTCPSocket >> remoteAddressString [
	^ remoteAddress
]

{ #category : 'accessing' }
DEVSProcessTCPSocket >> remotePort [
	^ remotePort
]

{ #category : 'private' }
DEVSProcessTCPSocket >> retransmitDue [
	"The oldest segment has not been confirmed in time: again, and the next try later. After the last try the connection says nothing and does nothing more; a half-made connection that was never confirmed is forgotten."

	retransmitAlarm := nil.
	unacked isEmpty ifTrue: [ ^ self ].
	retransmitCount >= component tcp maximumRetransmissions ifTrue: [
		state == #accepting ifTrue: [
			self becomeGone ].
		^ self ].
	retransmitCount := retransmitCount + 1.
	self transmit: unacked first.
	self scheduleRetransmit
]

{ #category : 'private' }
DEVSProcessTCPSocket >> scheduleRetransmit [
	retransmitAlarm := component
		after: component tcp retransmitTimeout * (1 bitShift: retransmitCount)
		do: [ self retransmitDue ]
]

{ #category : 'private' }
DEVSProcessTCPSocket >> send: aSegment [
	component send: (DEVSNetworkMessage new
		sourceAddress: component address;
		sourcePort: localPort;
		destinationAddress: remoteAddress;
		destinationPort: remotePort;
		payload: aSegment;
		yourself)
]

{ #category : 'private' }
DEVSProcessTCPSocket >> sendAcknowledgement [
	self send: (DEVSProcessTCPSegment kind: #ack sequence: sendNext acknowledgement: receiveNext bytes: nil)
]

{ #category : 'sending' }
DEVSProcessTCPSocket >> sendData: aStringOrByteArray [
	^ self sendSomeData: aStringOrByteArray startIndex: 1 count: aStringOrByteArray size
]

{ #category : 'sending' }
DEVSProcessTCPSocket >> sendData: aStringOrByteArray count: n [
	"All n bytes of the buffer, in segments."

	self sendSomeData: aStringOrByteArray startIndex: 1 count: n
]

{ #category : 'sending' }
DEVSProcessTCPSocket >> sendDone [
	^ true
]

{ #category : 'private' }
DEVSProcessTCPSocket >> sendReset [
	self send: (DEVSProcessTCPSegment kind: #rst sequence: sendNext acknowledgement: receiveNext bytes: nil)
]

{ #category : 'sending' }
DEVSProcessTCPSocket >> sendSomeData: aStringOrByteArray [
	^ self sendSomeData: aStringOrByteArray startIndex: 1 count: aStringOrByteArray size
]

{ #category : 'sending' }
DEVSProcessTCPSocket >> sendSomeData: aStringOrByteArray startIndex: start count: count [
	"All of it: cut into segments, each of which goes out at once and is sent again until it is confirmed. Answers the number of bytes, as the plugin socket does."

	| offset size |
	self isConnected ifFalse: [ ^ ConnectionClosed signal: 'Connection closed while sending data.' ].
	offset := 0.
	[ offset < count ] whileTrue: [
		size := (count - offset) min: component tcp maximumSegmentSize.
		self queue: (DEVSProcessTCPSegment
			kind: #data
			sequence: sendNext
			acknowledgement: receiveNext
			bytes: (self bytesOf: aStringOrByteArray from: start + offset count: size)).
		offset := offset + size ].
	^ count
]

{ #category : 'initialization' }
DEVSProcessTCPSocket >> setComponent: aComponent [
	component := aComponent.
	self initializeConnection
]

{ #category : 'accessing' }
DEVSProcessTCPSocket >> setOption: aName value: aValue [
	"Options like TCP_NODELAY do nothing here; answers what the plugin socket does: the error number and the value."

	^ { 0. aValue }
]

{ #category : 'private' }
DEVSProcessTCPSocket >> socketAddressOf: aString [
	"A SocketAddress for a dotted quad; for any other name of a component, the name itself."

	^ [ SocketAddress fromDottedString: aString ] on: Error do: [ :error | error return: aString ]
]

{ #category : 'accessing' }
DEVSProcessTCPSocket >> socketHandle [
	"What #primSocket:receiveDataInto:startingAt:count: is given: the socket is its own handle."

	^ self
]

{ #category : 'private' }
DEVSProcessTCPSocket >> stringOfAddress: anAddress [
	^ anAddress isString
		ifTrue: [ anAddress ]
		ifFalse: [ NetNameResolver stringFromAddress: anAddress ]
]

{ #category : 'private' }
DEVSProcessTCPSocket >> transmit: aSegment [
	"Sent as it is now: with what has been received in order up to now as its confirmation."

	self send: (aSegment withAcknowledgement: receiveNext)
]

{ #category : 'accepting' }
DEVSProcessTCPSocket >> waitForAcceptFor: seconds [
	"The next connection that is made, waiting as long as that many seconds of model time (nil: for ever). Answers nil when none came, or when the socket was closed meanwhile, as the plugin socket does."

	| deadline |
	deadline := self deadlineAfter: seconds.
	[ acceptQueue isEmpty ] whileTrue: [
		destroyed ifTrue: [ ^ nil ].
		(self waitUntil: deadline) ifFalse: [ ^ nil ] ].
	^ acceptQueue removeFirst
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> waitForData [
	^ self waitForDataFor: 45
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> waitForDataFor: seconds [
	"Wait, in model time, until bytes - or the end of the stream - can be read. Signals ConnectionClosed if the connection is over, ConnectionTimedOut if nothing came in that many seconds."

	^ self
		waitForDataFor: seconds
		ifClosed: [ ConnectionClosed signal: 'Connection closed while waiting for data.' ]
		ifTimedOut: [ ConnectionTimedOut signal: 'Data receive timed out.' ]
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> waitForDataFor: seconds ifClosed: closedBlock ifTimedOut: timedOutBlock [
	"Wait, in model time, for bytes or the end of the stream. If the connection is over before, closedBlock is evaluated; if that many seconds pass first, timedOutBlock."

	| deadline |
	deadline := self deadlineAfter: seconds.
	[ self dataAvailable ] whileFalse: [
		self isConnected ifFalse: [ ^ closedBlock value ].
		(self waitUntil: deadline) ifFalse: [ ^ timedOutBlock value ] ].
	^ true
]

{ #category : 'receiving' }
DEVSProcessTCPSocket >> waitForDataIfClosed: closedBlock [
	"Wait, as long as it takes, for bytes or the end of the stream; closedBlock if the connection is over."

	[ self dataAvailable ] whileFalse: [
		self isConnected ifFalse: [ ^ closedBlock value ].
		self waitUntil: nil ].
	^ true
]

{ #category : 'sending' }
DEVSProcessTCPSocket >> waitForSendDoneFor: seconds [
	^ true
]

{ #category : 'private' }
DEVSProcessTCPSocket >> waitUntil: deadline [
	"Wait until something about this socket changes, or the deadline is there. Answers false when it is, with no waiting."

	| left |
	deadline ifNil: [
		signal wait.
		^ true ].
	left := deadline - component now.
	left <= 0 ifTrue: [ ^ false ].
	signal waitTimeoutMilliseconds: left.
	^ true
]

{ #category : 'private' }
DEVSProcessTCPSocket >> wake [
	"Everybody who waits on this socket looks again."

	signal size timesRepeat: [ signal signal ]
]
