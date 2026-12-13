"
The datagram end of a component at one port: bytes arrive here, and a process waits for them here. This is the whole transport of the controlled processes; sockets are built on top of it.

Waiting is an ordinary semaphore wait - with a timeout it is a semaphore timeout - so it takes model time like every other wait of a simulated process. Sending queues the datagram with the component, which hands it to the router in a step of its own.
"
Class {
	#name : 'DEVSProcessMailbox',
	#superclass : 'Object',
	#instVars : [
		'component',
		'port',
		'messages',
		'semaphore',
		'open'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'instance creation' }
DEVSProcessMailbox class >> component: aComponent port: anInteger [
	^ self new
		setComponent: aComponent port: anInteger;
		yourself
]

{ #category : 'operations' }
DEVSProcessMailbox >> close [
	"Closing wakes a process that waits here: it gets nil from #receive and its variants."

	open ifFalse: [ ^ self ].
	self closeQuietly.
	semaphore signal
]

{ #category : 'operations' }
DEVSProcessMailbox >> closeQuietly [
	"Closed without waking a waiting process: for the end of a run, where the processes are ended anyway and should not see their socket go first."

	open ifFalse: [ ^ self ].
	open := false.
	messages removeAll.
	component unbind: self
]

{ #category : 'accessing' }
DEVSProcessMailbox >> component [
	^ component
]

{ #category : 'operations' }
DEVSProcessMailbox >> deliver: aMessage [
	messages addLast: aMessage.
	semaphore signal
]

{ #category : 'testing' }
DEVSProcessMailbox >> isEmpty [
	^ messages isEmpty
]

{ #category : 'testing' }
DEVSProcessMailbox >> isOpen [
	^ open
]

{ #category : 'accessing' }
DEVSProcessMailbox >> port [
	^ port
]

{ #category : 'printing' }
DEVSProcessMailbox >> printOn: aStream [
	aStream << 'mailbox ' << component address asString << ':' << port asString
]

{ #category : 'operations' }
DEVSProcessMailbox >> receive [
	"Wait for the next datagram, as long as it takes. Answers a DEVSNetworkMessage, or nil when the mailbox was closed meanwhile."

	semaphore wait.
	^ messages ifEmpty: [ nil ] ifNotEmpty: [ messages removeFirst ]
]

{ #category : 'operations' }
DEVSProcessMailbox >> receiveTimeout: milliseconds [
	"Wait for the next datagram for up to that many milliseconds of model time. Answers a DEVSNetworkMessage, or nil if none came or the mailbox was closed meanwhile."

	(semaphore waitTimeoutMilliseconds: milliseconds) ifTrue: [ ^ nil ].
	^ messages ifEmpty: [ nil ] ifNotEmpty: [ messages removeFirst ]
]

{ #category : 'operations' }
DEVSProcessMailbox >> send: bytes toAddress: anAddress port: anInteger [
	"Bytes to an address and port. What happens to them is up to the router: they may be late, or lost."

	component send: (DEVSNetworkMessage new
		sourceAddress: component address;
		sourcePort: port;
		destinationAddress: anAddress;
		destinationPort: anInteger;
		payload: bytes copy;
		yourself)
]

{ #category : 'initialization' }
DEVSProcessMailbox >> setComponent: aComponent port: anInteger [
	component := aComponent.
	port := anInteger.
	messages := OrderedCollection new.
	semaphore := Semaphore new.
	open := true
]

{ #category : 'accessing' }
DEVSProcessMailbox >> size [
	^ messages size
]
