Class {
	#name : 'SimUIManager',
	#superclass : 'MorphicUIManager',
	#category : 'DEVS-Spike-Processes',
	#package : 'DEVS-Spike-Processes'
}

{ #category : 'spike' }
SimUIManager >> handleError: anError [
	"An unhandled exception in a simulated process: record it in the world instead of opening a debugger; the process ends."
	| comp |
	comp := SimContext value.
	comp ifNil: [ ^ super handleError: anError ].
	comp world log: comp name, ' UNHANDLED ', anError class name, ' ', anError messageText printString.
	Processor activeProcess terminate
]
