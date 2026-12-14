"
One line of the log of a run: when it happened in model time, in which component, what kind of thing it was and what there is to say about it. Unhandled errors of processes end up here instead of in a debugger.
"
Class {
	#name : 'DEVSProcessLogEntry',
	#superclass : 'Object',
	#instVars : [
		'time',
		'componentName',
		'kind',
		'detail'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'accessing' }
DEVSProcessLogEntry >> componentName [
	^ componentName
]

{ #category : 'accessing' }
DEVSProcessLogEntry >> componentName: aString [
	componentName := aString
]

{ #category : 'accessing' }
DEVSProcessLogEntry >> detail [
	^ detail
]

{ #category : 'accessing' }
DEVSProcessLogEntry >> detail: aString [
	detail := aString
]

{ #category : 'testing' }
DEVSProcessLogEntry >> isUnhandledError [
	^ kind == #unhandledError
]

{ #category : 'testing' }
DEVSProcessLogEntry >> isWarning [
	^ kind == #warning
]

{ #category : 'accessing' }
DEVSProcessLogEntry >> kind [
	^ kind
]

{ #category : 'accessing' }
DEVSProcessLogEntry >> kind: aSymbol [
	kind := aSymbol
]

{ #category : 'printing' }
DEVSProcessLogEntry >> printOn: aStream [
	aStream
		print: time;
		<< ' ';
		<< componentName asString;
		<< ' ';
		<< kind asString;
		<< ' ';
		<< detail asString
]

{ #category : 'accessing' }
DEVSProcessLogEntry >> time [
	^ time
]

{ #category : 'accessing' }
DEVSProcessLogEntry >> time: aNumber [
	time := aNumber
]
