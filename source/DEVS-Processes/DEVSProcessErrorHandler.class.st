"
What a process of a component asks when an error, a warning or a notification reaches it that nobody handled: Process>>handleError:, handleWarning: and handleNotification: hand it to the error handler of the process (Process>>errorHandler), which by default is the one of the image - the UIManager in Pharo 13, ErrorHandler default from Pharo 14 on. The component sets me on its processes and on those they fork, so that the answer is the same in every version of Pharo and no debugger opens: an error ends the process and is written to the log of the run, a warning is written and resumed, a notification is resumed.
"
Class {
	#name : 'DEVSProcessErrorHandler',
	#superclass : 'Object',
	#instVars : [
		'component'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'instance creation' }
DEVSProcessErrorHandler class >> component: aComponent [
	^ self new
		setComponent: aComponent;
		yourself
]

{ #category : 'accessing' }
DEVSProcessErrorHandler >> component [
	^ component
]

{ #category : 'error handling' }
DEVSProcessErrorHandler >> handleError: anError [
	^ component reportUnhandledError: anError
]

{ #category : 'error handling' }
DEVSProcessErrorHandler >> handleError: anError log: shouldLog [
	"Older callers of the UIManager ask this; the log of the run is the log."

	^ self handleError: anError
]

{ #category : 'error handling' }
DEVSProcessErrorHandler >> handleNotification: aNotification [
	^ aNotification resume
]

{ #category : 'error handling' }
DEVSProcessErrorHandler >> handleWarning: aWarning [
	component reportWarning: aWarning.
	^ aWarning resume
]

{ #category : 'initialization' }
DEVSProcessErrorHandler >> setComponent: aComponent [
	component := aComponent
]
