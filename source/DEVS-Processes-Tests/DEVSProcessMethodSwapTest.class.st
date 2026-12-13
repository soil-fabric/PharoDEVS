"
A method swap is required unless it is declared optional. A required swap whose selector the behavior does not have fails loudly at install, so that a typo is seen; an optional one - for a method that only some versions of Pharo have - is skipped at install and at restore and leaves the method table as it was.
"
Class {
	#name : 'DEVSProcessMethodSwapTest',
	#superclass : 'TestCase',
	#instVars : [
		'behavior'
	],
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessMethodSwapTest >> setUp [
	super setUp.
	behavior := Object newAnonymousSubclass.
	behavior compile: 'present
	^ #original'
]

{ #category : 'running' }
DEVSProcessMethodSwapTest >> swapFor: aSelector optional: aBoolean [
	| swap |
	swap := DEVSProcessMethodSwap
		in: behavior
		selector: aSelector
		source: aSelector asString , '
	^ #replaced'.
	aBoolean ifTrue: [ swap beOptional ].
	^ swap
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testARequiredSwapIsTheDefault [
	self deny: (self swapFor: #present optional: false) isOptional
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testARequiredSwapOfAMissingSelectorFailsAndChangesNothing [
	| swap before |
	before := behavior selectors asSet.
	swap := self swapFor: #absent optional: false.
	self should: [ swap install ] raise: KeyNotFound.
	self deny: swap isInstalled.
	self assert: behavior selectors asSet equals: before
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testAnOptionalSwapCreatedOnTheClassSideIsOptional [
	"The way DEVSProcessHooks declares the swap of Socket class>>newTCP:, which Pharo 12 does not have."

	| swap |
	swap := DEVSProcessMethodSwap
		optionalIn: behavior
		selector: #neverThere:
		source: 'neverThere: anObject
	^ {original} anObject'.
	self assert: swap isOptional.
	swap install.
	swap restore.
	self deny: (behavior includesSelector: #neverThere:)
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testAnOptionalSwapOfAMissingSelectorChangesNothing [
	| swap before |
	before := behavior selectors asSet.
	swap := self swapFor: #absent optional: true.
	self assert: swap isOptional.
	swap install.
	self deny: swap isInstalled.
	self assert: behavior selectors asSet equals: before.
	swap restore.
	self assert: behavior selectors asSet equals: before
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testAnOptionalSwapOfAPresentSelectorSwapsAndRestores [
	| swap method |
	method := behavior compiledMethodAt: #present.
	swap := self swapFor: #present optional: true.
	swap install.
	self assert: swap isInstalled.
	self assert: behavior new present equals: #replaced.
	swap restore.
	self assert: (behavior compiledMethodAt: #present) == method.
	self assert: behavior selectors asSet equals: #( #present ) asSet.
	self assert: behavior new present equals: #original
]
