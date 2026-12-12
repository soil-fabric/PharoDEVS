Extension { #name : 'Time' }

{ #category : '*DEVS-Spike-Processes' }
Time class >> microsecondClockValue [
	"SPIKE PATCH, restore original (^ self primUTCMicrosecondsClock) when done."
	^ SimContext value
		ifNil: [ self primUTCMicrosecondsClock ]
		ifNotNil: [:comp | comp world epochMicros + (comp world now * 1000) ]
]

{ #category : '*DEVS-Spike-Processes' }
Time class >> millisecondClockValue [
	"SPIKE PATCH, restore original (primitive 135, ^ 0) when done."
	^ SimContext value
		ifNil: [ self realMillisecondClockValue ]
		ifNotNil: [:comp | comp world now ]
]

{ #category : '*DEVS-Spike-Processes' }
Time class >> realMillisecondClockValue [
	<primitive: 135>
	^ 0
]
