"
Something the scenario of a run does at a point in model time: send a component a command - crash, stop, restart with a block - or evaluate a block of the test, to heal a partition for instance. Commands are kept in the order of their time, and in the order they were given among those of one time.
"
Class {
	#name : 'DEVSProcessCommand',
	#superclass : 'Object',
	#instVars : [
		'time',
		'sequence',
		'targetName',
		'selector',
		'block'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'evaluating' }
DEVSProcessCommand >> applyTo: aComponent [
	"What a component does when the command reaches it, in its own transition."

	^ block
		ifNil: [ aComponent perform: selector ]
		ifNotNil: [ aComponent perform: selector with: block ]
]

{ #category : 'accessing' }
DEVSProcessCommand >> block [
	^ block
]

{ #category : 'accessing' }
DEVSProcessCommand >> block: aBlock [
	block := aBlock
]

{ #category : 'testing' }
DEVSProcessCommand >> isBefore: anotherCommand [
	^ time < anotherCommand time or: [ time = anotherCommand time and: [ sequence < anotherCommand sequence ] ]
]

{ #category : 'testing' }
DEVSProcessCommand >> isForComponent [
	^ targetName notNil
]

{ #category : 'printing' }
DEVSProcessCommand >> printOn: aStream [
	aStream
		<< 'command at ';
		print: time;
		<< ' ';
		<< selector asString.
	targetName ifNotNil: [ aStream << ' ' << targetName asString ]
]

{ #category : 'accessing' }
DEVSProcessCommand >> selector [
	^ selector
]

{ #category : 'accessing' }
DEVSProcessCommand >> selector: aSymbol [
	selector := aSymbol
]

{ #category : 'accessing' }
DEVSProcessCommand >> sequence [
	^ sequence
]

{ #category : 'accessing' }
DEVSProcessCommand >> sequence: anInteger [
	sequence := anInteger
]

{ #category : 'accessing' }
DEVSProcessCommand >> targetName [
	^ targetName
]

{ #category : 'accessing' }
DEVSProcessCommand >> targetName: aString [
	targetName := aString
]

{ #category : 'accessing' }
DEVSProcessCommand >> time [
	^ time
]

{ #category : 'accessing' }
DEVSProcessCommand >> time: aNumber [
	time := aNumber
]
