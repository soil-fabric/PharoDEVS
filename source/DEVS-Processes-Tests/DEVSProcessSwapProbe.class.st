"
A class whose method a test swaps, the way the hooks swap a method of Time class: so that the test can look at what the swap does to a process that is inside the replacement.
"
Class {
	#name : 'DEVSProcessSwapProbe',
	#superclass : 'Object',
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'accessing' }
DEVSProcessSwapProbe >> answer [
	^ 42
]

{ #category : 'accessing' }
DEVSProcessSwapProbe >> other [
	^ 7
]
