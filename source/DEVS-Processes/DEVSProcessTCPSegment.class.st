"
What a TCP connection of the controlled processes puts into a datagram: one message of the connection protocol. It is the payload of a DEVSNetworkMessage, so the router, with its latency, its losses and its partitions, treats every one of them on its own.

#syn asks for a connection and #synAck accepts it, #data carries bytes, #fin ends one direction of the stream, #ack only confirms, #rst aborts or refuses. Every segment but the first #syn confirms what its sender has received in order: #acknowledgement is the sequence number it expects next. #syn, #synAck and #fin take one number of the sequence each, #data as many as it has bytes, the others none; the numbers of each direction start at 0 with the #syn or #synAck.

A segment is never changed after it was sent, because the same one may still be on its way when it is sent again; #withAcknowledgement: answers a copy.
"
Class {
	#name : 'DEVSProcessTCPSegment',
	#superclass : 'Object',
	#instVars : [
		'kind',
		'sequence',
		'acknowledgement',
		'bytes'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'instance creation' }
DEVSProcessTCPSegment class >> kind: aSymbol sequence: anInteger acknowledgement: anotherInteger bytes: aByteArray [
	^ self new
		setKind: aSymbol sequence: anInteger acknowledgement: anotherInteger bytes: aByteArray;
		yourself
]

{ #category : 'accessing' }
DEVSProcessTCPSegment >> acknowledgement [
	"The sequence number its sender expects next from the other side."

	^ acknowledgement
]

{ #category : 'accessing' }
DEVSProcessTCPSegment >> bytes [
	^ bytes
]

{ #category : 'accessing' }
DEVSProcessTCPSegment >> endSequence [
	"The sequence number after this segment: what an acknowledgement has to reach to confirm it."

	^ sequence + self sequenceLength
]

{ #category : 'testing' }
DEVSProcessTCPSegment >> isData [
	^ kind == #data
]

{ #category : 'testing' }
DEVSProcessTCPSegment >> isFin [
	^ kind == #fin
]

{ #category : 'testing' }
DEVSProcessTCPSegment >> isReset [
	^ kind == #rst
]

{ #category : 'testing' }
DEVSProcessTCPSegment >> isSyn [
	^ kind == #syn
]

{ #category : 'accessing' }
DEVSProcessTCPSegment >> kind [
	^ kind
]

{ #category : 'printing' }
DEVSProcessTCPSegment >> printOn: aStream [
	aStream << 'TCP ' << kind << ' seq ' << sequence printString << ' ack ' << acknowledgement printString.
	self isData ifTrue: [ aStream << ' (' << bytes size printString << ' bytes)' ]
]

{ #category : 'accessing' }
DEVSProcessTCPSegment >> sequence [
	^ sequence
]

{ #category : 'accessing' }
DEVSProcessTCPSegment >> sequenceLength [
	"How many numbers of the sequence it takes."

	kind == #data ifTrue: [ ^ bytes size ].
	^ (kind == #syn or: [ kind == #synAck or: [ kind == #fin ] ]) ifTrue: [ 1 ] ifFalse: [ 0 ]
]

{ #category : 'initialization' }
DEVSProcessTCPSegment >> setKind: aSymbol sequence: anInteger acknowledgement: anotherInteger bytes: aByteArray [
	kind := aSymbol.
	sequence := anInteger.
	acknowledgement := anotherInteger.
	bytes := aByteArray
]

{ #category : 'copying' }
DEVSProcessTCPSegment >> withAcknowledgement: anInteger [
	^ self class kind: kind sequence: sequence acknowledgement: anInteger bytes: bytes
]
