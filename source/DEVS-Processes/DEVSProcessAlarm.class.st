"
Something a component has to do at a point in model time: wake a process that waits on a delay, mostly. Alarms of a component are kept in the order of their time, and in the order they were set among those of one time.
"
Class {
	#name : 'DEVSProcessAlarm',
	#superclass : 'Object',
	#instVars : [
		'time',
		'sequence',
		'component',
		'action'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'accessing' }
DEVSProcessAlarm >> action: aBlock [
	action := aBlock
]

{ #category : 'accessing' }
DEVSProcessAlarm >> component [
	^ component
]

{ #category : 'accessing' }
DEVSProcessAlarm >> component: aComponent [
	component := aComponent
]

{ #category : 'evaluating' }
DEVSProcessAlarm >> fire [
	^ action value
]

{ #category : 'testing' }
DEVSProcessAlarm >> isBefore: anotherAlarm [
	^ time < anotherAlarm time or: [ time = anotherAlarm time and: [ sequence < anotherAlarm sequence ] ]
]

{ #category : 'accessing' }
DEVSProcessAlarm >> sequence [
	^ sequence
]

{ #category : 'accessing' }
DEVSProcessAlarm >> sequence: anInteger [
	sequence := anInteger
]

{ #category : 'accessing' }
DEVSProcessAlarm >> time [
	^ time
]

{ #category : 'accessing' }
DEVSProcessAlarm >> time: aNumber [
	time := aNumber
]
