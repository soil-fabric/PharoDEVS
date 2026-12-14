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

{ #category : 'inheriting' }
DEVSProcessContext >> installValue: aComponent intoForked: newProcess from: ownerProcess [
	"A process forked by one of a component belongs to it, and asks its error handler what to do with an unhandled error."

	super installValue: aComponent intoForked: newProcess from: ownerProcess.
	newProcess errorHandler: aComponent errorHandler
]
