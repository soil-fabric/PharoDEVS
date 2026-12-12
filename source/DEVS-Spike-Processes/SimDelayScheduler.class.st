Class {
	#name : 'SimDelayScheduler',
	#superclass : 'DelaySemaphoreScheduler',
	#classVars : [
		'SimDelays'
	],
	#category : 'DEVS-Spike-Processes',
	#package : 'DEVS-Spike-Processes'
}

{ #category : 'spike' }
SimDelayScheduler class >> simDelays [
	^ SimDelays ifNil: [ SimDelays := IdentityDictionary new ]
]

{ #category : 'spike' }
SimDelayScheduler >> schedule: aDelay [
	| ctx ev |
	ctx := SimContext value.
	ctx ifNil: [ ^ super schedule: aDelay ].
	aDelay instVarNamed: 'beingWaitedOn' put: true.
	ev := ctx world after: (aDelay instVarNamed: 'millisecondDelayDuration') do: [
		SimDelayScheduler simDelays removeKey: aDelay ifAbsent: [ nil ].
		aDelay instVarNamed: 'beingWaitedOn' put: false.
		aDelay delaySemaphore signal ] label: #delay.
	SimDelayScheduler simDelays at: aDelay put: ev
]

{ #category : 'spike' }
SimDelayScheduler >> unschedule: aDelay [
	| ev |
	ev := SimDelayScheduler simDelays removeKey: aDelay ifAbsent: [ nil ].
	ev ifNil: [ ^ super unschedule: aDelay ].
	ev world cancel: ev.
	aDelay instVarNamed: 'beingWaitedOn' put: false
]
