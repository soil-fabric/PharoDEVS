"
The TCP side of one component: which ports it listens on, which connections it has, and where an arriving segment goes. Segments come in as the payload of a datagram (the component hands them over, see DEVSProcessComponent>>receive:), and TCP has its own ports, apart from the ports of UDP mailboxes.

A segment for a connection goes to the socket of that connection. A #syn for a port that is listened on makes a new connection and waits for the handshake to end; a #syn for another port is refused with a #rst, and a segment of a connection that is not known - one from before the component was restarted - is answered with a #rst too, so that the other end sees an abort instead of waiting. A #rst is never answered. A stopped component is still there for the connections it was closing, but takes no new ones and does not answer for the old ones.

What happens to the connections when the component goes: a crash sends nothing and forgets them, a stop closes them orderly, the end of a run lets go of them quietly.
"
Class {
	#name : 'DEVSProcessTCPStack',
	#superclass : 'Object',
	#instVars : [
		'component',
		'listeners',
		'connections',
		'retransmitTimeout',
		'maximumRetransmissions',
		'maximumSegmentSize'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'instance creation' }
DEVSProcessTCPStack class >> component: aComponent [
	^ self new
		setComponent: aComponent;
		yourself
]

{ #category : 'operations' }
DEVSProcessTCPStack >> closeAll [
	"An orderly stop: every connection ends with a #fin, listeners are closed."

	listeners values do: [ :each | each closeAndDestroy ].
	connections values do: [ :each | each closeAndDestroy ]
]

{ #category : 'accessing' }
DEVSProcessTCPStack >> connectionCount [
	^ connections size
]

{ #category : 'operations' }
DEVSProcessTCPStack >> dropAll [
	"Everything is forgotten without a word: a crash, or the start of a component that is started again. The sockets are left as if their process had never come back."

	| sockets |
	sockets := listeners values , connections values.
	listeners removeAll.
	connections removeAll.
	sockets do: [ :each | each dropQuietly ]
]

{ #category : 'private' }
DEVSProcessTCPStack >> freePort [
	"A port of the component's own choosing, which no listener and no connection here uses."

	| port |
	[ port := component nextEphemeralPort.
	(listeners includesKey: port) or: [ connections keys anySatisfy: [ :key | key first = port ] ] ] whileTrue.
	^ port
]

{ #category : 'initialization' }
DEVSProcessTCPStack >> initialize [
	super initialize.
	listeners := Dictionary new.
	connections := Dictionary new.
	retransmitTimeout := 200.
	maximumRetransmissions := 8.
	maximumSegmentSize := 1460
]

{ #category : 'private' }
DEVSProcessTCPStack >> keyForPort: aPort address: anAddress port: anotherPort [
	^ { aPort. anAddress. anotherPort }
]

{ #category : 'registering' }
DEVSProcessTCPStack >> listen: aSocket on: anInteger [
	"Answers the port, which is one of the stack's own choosing for 0."

	| port |
	port := anInteger = 0 ifTrue: [ self freePort ] ifFalse: [ anInteger ].
	(listeners includesKey: port) ifTrue: [ ^ NetworkError signal: 'Address already in use: port ' , port printString ].
	listeners at: port put: aSocket.
	^ port
]

{ #category : 'accessing' }
DEVSProcessTCPStack >> listenerCount [
	^ listeners size
]

{ #category : 'accessing' }
DEVSProcessTCPStack >> listenerOn: aPort [
	^ listeners at: aPort ifAbsent: [ nil ]
]

{ #category : 'accessing' }
DEVSProcessTCPStack >> maximumRetransmissions [
	"How often a segment that is not confirmed is sent again, before the connection gives up trying."

	^ maximumRetransmissions
]

{ #category : 'accessing' }
DEVSProcessTCPStack >> maximumRetransmissions: anInteger [
	maximumRetransmissions := anInteger
]

{ #category : 'accessing' }
DEVSProcessTCPStack >> maximumSegmentSize [
	"How many bytes one segment carries at most."

	^ maximumSegmentSize
]

{ #category : 'accessing' }
DEVSProcessTCPStack >> maximumSegmentSize: anInteger [
	maximumSegmentSize := anInteger
]

{ #category : 'registering' }
DEVSProcessTCPStack >> newClientPort [
	^ self freePort
]

{ #category : 'transport' }
DEVSProcessTCPStack >> receive: aMessage stopped: isStopped [
	"Where a segment goes. Answers false for one that nobody wanted, for the component to count."

	| segment socket |
	segment := aMessage payload.
	socket := connections
		at: (self keyForPort: aMessage destinationPort address: aMessage sourceAddress port: aMessage sourcePort)
		ifAbsent: [ nil ].
	socket ifNotNil: [ ^ socket receiveSegment: segment ].
	isStopped ifTrue: [ ^ false ].
	segment isSyn ifTrue: [ ^ self receiveSyn: aMessage ].
	segment isReset ifFalse: [ self sendResetTo: aMessage ].
	^ true
]

{ #category : 'private' }
DEVSProcessTCPStack >> receiveSyn: aMessage [
	| listener |
	listener := listeners at: aMessage destinationPort ifAbsent: [ nil ].
	listener ifNil: [
		self sendResetTo: aMessage.
		^ true ].
	listener acceptSyn: aMessage.
	^ true
]

{ #category : 'registering' }
DEVSProcessTCPStack >> register: aSocket [
	connections
		at: (self keyForPort: aSocket localPort address: aSocket remoteAddressString port: aSocket remotePort)
		put: aSocket
]

{ #category : 'operations' }
DEVSProcessTCPStack >> releaseQuietly [
	"The run is over: nobody is left to hear what the sockets would say."

	self dropAll
]

{ #category : 'accessing' }
DEVSProcessTCPStack >> retransmitTimeout [
	"Milliseconds of model time before a segment that was not confirmed is sent again; twice as many before the next try, and so on."

	^ retransmitTimeout
]

{ #category : 'accessing' }
DEVSProcessTCPStack >> retransmitTimeout: anInteger [
	retransmitTimeout := anInteger
]

{ #category : 'private' }
DEVSProcessTCPStack >> sendResetTo: aMessage [
	component send: (DEVSNetworkMessage new
		sourceAddress: component address;
		sourcePort: aMessage destinationPort;
		destinationAddress: aMessage sourceAddress;
		destinationPort: aMessage sourcePort;
		payload: (DEVSProcessTCPSegment kind: #rst sequence: 0 acknowledgement: 0 bytes: nil);
		yourself)
]

{ #category : 'initialization' }
DEVSProcessTCPStack >> setComponent: aComponent [
	component := aComponent
]

{ #category : 'registering' }
DEVSProcessTCPStack >> unlisten: aSocket [
	listeners keysAndValuesDo: [ :port :each |
		each == aSocket ifTrue: [ ^ listeners removeKey: port ] ]
]

{ #category : 'registering' }
DEVSProcessTCPStack >> unregister: aSocket [
	"Only this very socket: a connection with the same ends that came later is not touched."

	| key |
	key := self keyForPort: aSocket localPort address: aSocket remoteAddressString port: aSocket remotePort.
	(connections at: key ifAbsent: [ nil ]) == aSocket ifTrue: [ connections removeKey: key ]
]
