"
The component the running process belongs to, or nil for a process of the image.

Inheritable, so a process that a simulated process forks belongs to the same component. Every hook of a simulation asks this first: with an answer it acts on the simulation's time, randomness and error log, without one it leaves the image alone.
"
Class {
	#name : 'DEVSProcessContext',
	#superclass : 'ProcessLocalVariable',
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'testing' }
DEVSProcessContext class >> isInheritable [
	^ true
]
