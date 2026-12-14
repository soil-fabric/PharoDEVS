"
Stands in for a delay scheduler in a test: remembers what it was sent, and answers the selector.
"
Class {
	#name : 'DEVSProcessSchedulerRecorder',
	#superclass : 'Object',
	#instVars : [
		'sent'
	],
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'reflective operations' }
DEVSProcessSchedulerRecorder >> doesNotUnderstand: aMessage [
	sent add: aMessage.
	^ aMessage selector
]

{ #category : 'initialization' }
DEVSProcessSchedulerRecorder >> initialize [
	super initialize.
	sent := OrderedCollection new
]

{ #category : 'accessing' }
DEVSProcessSchedulerRecorder >> sent [
	^ sent
]
