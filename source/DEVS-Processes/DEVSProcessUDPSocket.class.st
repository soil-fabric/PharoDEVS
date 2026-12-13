"
A UDP socket of a simulated component, on the mailboxes of the component. What Socket newUDP answers to a process of a component while a run is going (DEVSProcessHooks); outside a component it is still the real thing.

It has what the Gossip server, sender and observer call, with the answers the real socket gives: #setPort: binds the socket and answers it, #waitForData and #waitForDataFor: wait in model time and signal ConnectionClosed or ConnectionTimedOut, #receiveUDPDataInto: fills a String or ByteArray buffer and answers {length. address bytes. port. more}, #sendUDPData:toHost:port: takes String or byte data and an address as ByteArray, SocketAddress or String. A socket that sends before it is bound gets a port of its own from the component, so that an answer finds its way back to the sender.

Addresses are the addresses of the components: dotted quads for what a socket sees, because a datagram's source comes back as four bytes. A datagram that is larger than the buffer is cut off at its size, as UDP does, and nothing of it remains.
"
Class {
	#name : 'DEVSProcessUDPSocket',
	#superclass : 'Object',
	#instVars : [
		'component',
		'mailbox',
		'stash',
		'closed'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'instance creation' }
DEVSProcessUDPSocket class >> component: aComponent [
	^ self new
		setComponent: aComponent;
		yourself
]

{ #category : 'private' }
DEVSProcessUDPSocket >> addressBytesOf: aString [
	"The four bytes of a dotted quad. Anything else is answered as its characters, which is no address a real socket would have, but keeps a datagram from a component with another kind of name readable."

	| parts |
	parts := aString asString substrings: '.'.
	^ (parts size = 4 and: [ parts allSatisfy: [ :each | each isAllDigits and: [ each asInteger < 256 ] ] ])
		ifTrue: [ (parts collect: #asInteger) asByteArray ]
		ifFalse: [ aString asByteArray ]
]

{ #category : 'private' }
DEVSProcessUDPSocket >> bytesOf: aStringOrByteArray [
	^ aStringOrByteArray asByteArray
]

{ #category : 'operations' }
DEVSProcessUDPSocket >> closeAndDestroy [
	closed ifTrue: [ ^ self ].
	closed := true.
	stash := nil.
	mailbox ifNotNil: [ :box | box close ]
]

{ #category : 'testing' }
DEVSProcessUDPSocket >> dataAvailable [
	closed ifTrue: [ ^ false ].
	^ stash notNil or: [ mailbox notNil and: [ mailbox isEmpty not ] ]
]

{ #category : 'private' }
DEVSProcessUDPSocket >> ensureBound [
	"Sending or waiting without a port: the component gives one."

	self ensureOpen.
	^ mailbox ifNil: [ mailbox := component bindEphemeral ]
]

{ #category : 'private' }
DEVSProcessUDPSocket >> ensureOpen [
	closed ifTrue: [ ConnectionClosed signal: 'The socket is closed.' ]
]

{ #category : 'testing' }
DEVSProcessUDPSocket >> isValid [
	^ closed not
]

{ #category : 'accessing' }
DEVSProcessUDPSocket >> port [
	"The port it is bound to, 0 while it is not bound."

	^ mailbox ifNil: [ 0 ] ifNotNil: [ :box | box port ]
]

{ #category : 'printing' }
DEVSProcessUDPSocket >> printOn: aStream [
	aStream << 'simulated UDP socket ' << component address asString << ':' << self port asString
]

{ #category : 'receiving' }
DEVSProcessUDPSocket >> receiveUDPDataInto: aStringOrByteArray [
	"What has arrived, into the buffer - which may be a String or a ByteArray - and no waiting: {bytes read. address of the sender as four bytes. its port. whether more of the datagram awaits}. With nothing there, zero bytes."

	| message bytes count |
	self ensureBound.
	message := stash.
	stash := nil.
	message ifNil: [
		mailbox isEmpty ifTrue: [ ^ { 0. #[0 0 0 0]. 0. false } ].
		message := mailbox receive ].
	bytes := message payload.
	count := bytes size min: aStringOrByteArray size.
	aStringOrByteArray isString
		ifTrue: [ 1 to: count do: [ :i | aStringOrByteArray at: i put: (Character value: (bytes at: i)) ] ]
		ifFalse: [ 1 to: count do: [ :i | aStringOrByteArray at: i put: (bytes at: i) ] ].
	^ { count. self addressBytesOf: message sourceAddress. message sourcePort. false }
]

{ #category : 'sending' }
DEVSProcessUDPSocket >> sendUDPData: aStringOrByteArray toHost: anAddress port: anInteger [
	"Queued with the component, which hands it to the router when the processes wait. Answers the number of bytes, as the real socket does."

	self ensureBound send: (self bytesOf: aStringOrByteArray) toAddress: (self stringOfAddress: anAddress) port: anInteger.
	^ aStringOrByteArray size
]

{ #category : 'initialization' }
DEVSProcessUDPSocket >> setComponent: aComponent [
	component := aComponent.
	closed := false
]

{ #category : 'binding' }
DEVSProcessUDPSocket >> setPort: anInteger [
	"Bind to that port. Answers the socket, so that a cascade ending in #yourself and one that does not both give the socket."

	self ensureOpen.
	mailbox ifNotNil: [ ^ self error: 'The socket is bound to port ' , mailbox port asString , ' already.' ].
	mailbox := component bind: anInteger.
	^ self
]

{ #category : 'private' }
DEVSProcessUDPSocket >> stringOfAddress: anAddress [
	^ anAddress isString
		ifTrue: [ anAddress ]
		ifFalse: [ NetNameResolver stringFromAddress: anAddress ]
]

{ #category : 'receiving' }
DEVSProcessUDPSocket >> waitForData [
	"Wait, in model time, until a datagram is here. Signals ConnectionClosed if the socket is closed before or while it waits."

	self ensureBound.
	stash ifNotNil: [ ^ true ].
	stash := mailbox receive.
	stash ifNil: [ self ensureOpen ].
	^ true
]

{ #category : 'receiving' }
DEVSProcessUDPSocket >> waitForDataFor: seconds [
	"As #waitForData, for that many seconds of model time at most; signals ConnectionTimedOut when none came."

	self ensureBound.
	stash ifNotNil: [ ^ true ].
	stash := mailbox receiveTimeout: (seconds * 1000) rounded.
	stash ifNil: [
		self ensureOpen.
		ConnectionTimedOut signal: 'Data receive timed out.' ].
	^ true
]
