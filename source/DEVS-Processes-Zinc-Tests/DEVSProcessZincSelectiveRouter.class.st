"
A router for tests that has to lose one particular segment, not just the next one: it drops the first message that a given block says yes to, once for each block, and counts it as dropped like any other loss.
"
Class {
	#name : 'DEVSProcessZincSelectiveRouter',
	#superclass : 'DEVSTimedNetworkRouter',
	#instVars : [
		'droppers'
	],
	#category : 'DEVS-Processes-Zinc-Tests',
	#package : 'DEVS-Processes-Zinc-Tests'
}

{ #category : 'accessing' }
DEVSProcessZincSelectiveRouter >> dropFirstMessageMatching: aBlock [
	"The first message after now for which aBlock is true is lost. Only that one."

	droppers add: aBlock
]

{ #category : 'initialization' }
DEVSProcessZincSelectiveRouter >> initialize [
	super initialize.
	droppers := OrderedCollection new
]

{ #category : 'modeling' }
DEVSProcessZincSelectiveRouter >> shouldDropMessage: aMessage [
	droppers copy do: [ :each |
		(each value: aMessage) ifTrue: [
			droppers remove: each.
			droppedCount := droppedCount + 1.
			^ true ] ].
	^ super shouldDropMessage: aMessage
]
