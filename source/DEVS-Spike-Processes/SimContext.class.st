Class {
	#name : 'SimContext',
	#superclass : 'ProcessLocalVariable',
	#category : 'DEVS-Spike-Processes',
	#package : 'DEVS-Spike-Processes'
}

{ #category : 'spike' }
SimContext class >> component [
	^ self value
]

{ #category : 'spike' }
SimContext class >> isInheritable [
	^ true
]
