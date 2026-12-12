"
What the test does to the run while it goes: crash a component, stop it, start it again, or evaluate a block - heal a partition, read a state. It is a component of the model without input ports, and everything it does is an event in model time.

A command for a component is not applied from here. It leaves through a port of its own to the #control port of the component, and so reaches the component in a transition of that component - the only place where its processes may run. Blocks are evaluated in the transition of the scenario itself; they run in the controller process, not in a process of a component.
"
Class {
	#name : 'DEVSProcessScenario',
	#superclass : 'DEVSAtomicComponent',
	#instVars : [
		'processSimulation',
		'commands'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'adding' }
DEVSProcessScenario >> add: aCommand [
	aCommand sequence: processSimulation nextSequence.
	aCommand isForComponent ifTrue: [ self ensurePortFor: aCommand targetName ].
	commands add: aCommand
]

{ #category : 'adding' }
DEVSProcessScenario >> ensurePortFor: aComponentName [
	(self outputPortNamed: aComponentName) ifNotNil: [ ^ self ].
	self addOutputPortNamed: aComponentName.
	parent addCouplings: { { self name. aComponentName } -> { aComponentName. #control } }
]

{ #category : 'modeling' }
DEVSProcessScenario >> externalTransition [
	"Nothing reaches the scenario."
]

{ #category : 'initialization' }
DEVSProcessScenario >> initialize [
	super initialize.
	commands := SortedCollection sortBlock: [ :a :b | a isBefore: b ]
]

{ #category : 'modeling' }
DEVSProcessScenario >> internalTransition [
	| command |
	command := commands removeFirst.
	command isForComponent ifFalse: [ command block value: processSimulation ]
]

{ #category : 'modeling' }
DEVSProcessScenario >> outputFunction [
	commands ifEmpty: [ ^ self ].
	commands first isForComponent ifTrue: [
		self poke: commands first to: commands first targetName ]
]

{ #category : 'accessing' }
DEVSProcessScenario >> processSimulation: aSimulation [
	processSimulation := aSimulation
]

{ #category : 'modeling' }
DEVSProcessScenario >> timeAdvance [
	commands ifEmpty: [ ^ self infinityTime ].
	^ (commands first time - processSimulation now) max: 0
]
