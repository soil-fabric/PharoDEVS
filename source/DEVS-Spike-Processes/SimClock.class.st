Class {
	#name : 'SimClock',
	#superclass : 'Object',
	#category : 'DEVS-Spike-Processes',
	#package : 'DEVS-Spike-Processes'
}

{ #category : 'spike' }
SimClock >> microsecondClockValue [
	^ SimContext value
		ifNil: [ Time primUTCMicrosecondsClock ]
		ifNotNil: [:comp | comp world epochMicros + (comp world now * 1000) ]
]

{ #category : 'spike' }
SimClock >> millisecondClockValue [
	^ self microsecondClockValue // 1000
]
