"
A network router that keeps time in the model's own units rather than in steps.

The router it extends moves one message per tick and counts a delayed message down tick by tick. Here every accepted message gets a due time - the time it arrived plus the latency of its pair - and the router wakes exactly then. So a latency of 30 is 30 units of model time whatever else is going on, any number of messages may arrive at the same point in time, and a message whose latency is zero leaves at the moment it arrived, without a tick of its own. Messages due at the same time leave one after the other, in the order they arrived, and without time passing between them: an output port carries one value per step.

What it inherits stays as it was: partitions (also one-way), counted loss, latency per pair of addresses. A message for an address nobody registered is dropped and counted, where its superclass fails with a missing key.

The unit is whatever the model makes it. The controlled processes of DEVS-Processes count 1 as one millisecond.
"
Class {
	#name : 'DEVSTimedNetworkRouter',
	#superclass : 'DEVSFaultInjectingNetworkRouter',
	#instVars : [
		'now',
		'queue',
		'defaultLatency',
		'deliveredCount',
		'droppedCount',
		'unroutableCount'
	],
	#category : 'DEVS-Models-network',
	#package : 'DEVS-Models',
	#tag : 'network'
}

{ #category : 'accessing' }
DEVSTimedNetworkRouter >> defaultLatency [
	"What a pair without an entry of its own is delayed by."

	^ defaultLatency
]

{ #category : 'accessing' }
DEVSTimedNetworkRouter >> defaultLatency: aNumber [
	defaultLatency := aNumber
]

{ #category : 'accessing' }
DEVSTimedNetworkRouter >> deliveredCount [
	"Messages that have left the router for their destination."

	^ deliveredCount
]

{ #category : 'accessing' }
DEVSTimedNetworkRouter >> droppedCount [
	"Messages lost to a partition or to a counted drop. Unroutable ones are counted apart."

	^ droppedCount
]

{ #category : 'private' }
DEVSTimedNetworkRouter >> enqueue: aMessage due: aTime [
	"After every message that is due no later, so equal times keep their arrival order."

	| index |
	index := queue size.
	[ index > 0 and: [ (queue at: index) key > aTime ] ] whileTrue: [ index := index - 1 ].
	queue add: aTime -> aMessage afterIndex: index
]

{ #category : 'modeling' }
DEVSTimedNetworkRouter >> externalTransition [
	| msg |
	now := timeLast + elapsed.
	msg := self peekFrom: #in.
	msg ifNil: [ ^ self ].
	(hostMapping includesKey: msg destinationAddress) ifFalse: [
		unroutableCount := unroutableCount + 1.
		^ self ].
	(self shouldDropMessage: msg) ifTrue: [ ^ self ].
	self enqueue: msg due: now + (self latencyFor: msg)
]

{ #category : 'initialization' }
DEVSTimedNetworkRouter >> initialize [
	super initialize.
	now := 0.
	queue := OrderedCollection new.
	defaultLatency := 0.
	deliveredCount := 0.
	droppedCount := 0.
	unroutableCount := 0
]

{ #category : 'modeling' }
DEVSTimedNetworkRouter >> internalTransition [
	"timeLast still holds the previous transition; the one happening now is timeNext."

	now := timeNext.
	queue ifNotEmpty: [
		queue removeFirst.
		deliveredCount := deliveredCount + 1 ]
]

{ #category : 'modeling' }
DEVSTimedNetworkRouter >> latencyFor: aMessage [
	^ latencyTable
		at: (Array with: aMessage sourceAddress with: aMessage destinationAddress)
		ifAbsent: [ defaultLatency ]
]

{ #category : 'modeling' }
DEVSTimedNetworkRouter >> outputFunction [
	| msg |
	queue ifEmpty: [ ^ self ].
	msg := queue first value.
	self poke: msg to: (hostMapping at: msg destinationAddress) name
]

{ #category : 'accessing' }
DEVSTimedNetworkRouter >> queuedCount [
	"Messages accepted and not yet delivered."

	^ queue size
]

{ #category : 'modeling' }
DEVSTimedNetworkRouter >> shouldDropMessage: aMessage [
	(super shouldDropMessage: aMessage) ifFalse: [ ^ false ].
	droppedCount := droppedCount + 1.
	^ true
]

{ #category : 'modeling' }
DEVSTimedNetworkRouter >> timeAdvance [
	^ queue
		ifEmpty: [ self infinityTime ]
		ifNotEmpty: [ (queue first key - now) max: 0 ]
]

{ #category : 'accessing' }
DEVSTimedNetworkRouter >> unroutableCount [
	"Messages for an address no host has registered."

	^ unroutableCount
]
