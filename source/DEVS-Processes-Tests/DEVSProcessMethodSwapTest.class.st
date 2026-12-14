"
The life cycle of a method swap whose alias stays in the method table: install, restore, install again, a method that was recompiled in between, a replacement that somebody left, and what a process that is inside a replacement meets when the swap is restored or installed again. All of it on DEVSProcessSwapProbe, with a replacement of the same form as the hooks use.
"
Class {
	#name : 'DEVSProcessMethodSwapTest',
	#superclass : 'TestCase',
	#instVars : [
		'originalAnswer',
		'swaps'
	],
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessMethodSwapTest >> finish: aProcess until: aBlock [
	"Steps the process until aBlock is true - not to the end of the process, whose last step ends the active process; a doesNotUnderstand: on the way is a failure."

	| steps |
	steps := 0.
	[ aBlock value ] whileFalse: [
		self assert: steps < 4000.
		aProcess step.
		steps := steps + 1.
		self deny: aProcess suspendedContext method selector == #doesNotUnderstand: description: 'the process asked for the alias and found nothing' ]
]

{ #category : 'running' }
DEVSProcessMethodSwapTest >> newSwap [
	^ self newSwapOn: #answer
]

{ #category : 'running' }
DEVSProcessMethodSwapTest >> newSwapOn: aSelector [
	| swap |
	swap := DEVSProcessMethodSwap
		in: DEVSProcessSwapProbe
		selector: aSelector
		source: aSelector , '
	^ DEVSProcessContext value
		ifNil: [ self {original} ]
		ifNotNil: [ :component | 0 ]'.
	swaps add: swap.
	^ swap
]

{ #category : 'running' }
DEVSProcessMethodSwapTest >> setUp [
	super setUp.
	swaps := OrderedCollection new.
	originalAnswer := DEVSProcessSwapProbe compiledMethodAt: #answer
]

{ #category : 'running' }
DEVSProcessMethodSwapTest >> stepToTheEndOfTheContextLookup: aProcess [
	"Until the process is back in the replacement after it asked for its component: the next thing it does is the send of the alias."

	| steps seenContext top |
	steps := 0.
	seenContext := false.
	[ aProcess step.
	steps := steps + 1.
	top := aProcess suspendedContext.
	top method selector = #value ifTrue: [ top receiver == DEVSProcessContext ifTrue: [ seenContext := true ] ].
	(seenContext and: [ top method selector == #answer ]) or: [ steps > 4000 ] ] whileFalse.
	self assert: steps < 4000
]

{ #category : 'running' }
DEVSProcessMethodSwapTest >> tearDown [
	"What a failing test left is taken out, and the probe is as it was written."

	swaps reverseDo: [ :each | [ each restore ] on: Error do: [ :error | error return ] ].
	DEVSProcessSwapProbe methodDict at: #answer put: originalAnswer.
	DEVSProcessSwapProbe methodDict at: #other put: (DEVSProcessSwapProbe compiledMethodAt: #other).
	DEVSProcessSwapProbe selectors do: [ :each | (each beginsWith: 'devsOriginal') ifTrue: [ DEVSProcessSwapProbe methodDict removeKey: each ] ].
	DEVSProcessSwapProbe flushCache.
	super tearDown
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testAMethodThatWasRecompiledInBetweenIsTheNewOriginal [
	| swap changed |
	swap := self newSwap.
	swap install.
	swap restore.
	changed := DEVSProcessSwapProbe compile: 'answer ^ 43'.
	changed := DEVSProcessSwapProbe compiledMethodAt: #answer.
	self deny: changed == originalAnswer.
	swap install.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #devsOriginalAnswer) == changed.
	self assert: DEVSProcessSwapProbe new answer equals: 43.
	swap restore.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #answer) == changed.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #devsOriginalAnswer) == changed
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testARestoreOverAChangedMethodIsAnErrorAndLeavesTheOtherAlone [
	| swap other |
	swap := self newSwap.
	swap install.
	DEVSProcessSwapProbe compile: 'answer ^ 99'.
	other := DEVSProcessSwapProbe compiledMethodAt: #answer.
	self should: [ swap restore ] raise: DEVSProcessSwapReplaced.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #answer) == other.
	self deny: swap isInstalled.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #devsOriginalAnswer) == originalAnswer
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testARestoreWhileAProcessIsInsideTheReplacementDoesNotTakeAwayWhatItIsAboutToCall [
	"The replacement ends in a send of the alias. A process that has asked the context and is about to send it - preempted somewhere in the lookup of the context, say - must find the alias when the swap is restored meanwhile. Stepped by hand so that it is the same every time; the process ends in the original."

	| swap probe process result |
	swap := self newSwap.
	probe := DEVSProcessSwapProbe new.
	swap install.
	process := [ result := probe answer ] newProcess.
	self stepToTheEndOfTheContextLookup: process.
	swap restore.
	self finish: process until: [ result notNil ].
	self assert: result equals: 42
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testAnInstallThatFindsAReplacementFailsBeforeChangingAnything [
	| first second replacement |
	first := self newSwap.
	second := self newSwap.
	first install.
	replacement := DEVSProcessSwapProbe compiledMethodAt: #answer.
	self should: [ second install ] raise: DEVSProcessSwapFoundReplacement.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #answer) == replacement.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #devsOriginalAnswer) == originalAnswer.
	self deny: second isInstalled.
	first restore.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #answer) == originalAnswer
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testAnInstallTwiceWithoutARestoreIsAnError [
	| swap |
	swap := self newSwap.
	swap install.
	self should: [ swap install ] raise: Error.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #devsOriginalAnswer) == originalAnswer.
	swap restore.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #answer) == originalAnswer
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testAnotherInstallWhileAProcessIsInsideTheOldReplacementLeavesItsAliasInPlace [
	"The mirror case: the process is inside the replacement of the run before when the next run installs. The new install writes the alias again - with the same original - and a new replacement; the process goes on in the old replacement, sends the alias and ends in the original."

	| swap next probe process result |
	swap := self newSwap.
	next := self newSwap.
	probe := DEVSProcessSwapProbe new.
	swap install.
	process := [ result := probe answer ] newProcess.
	self stepToTheEndOfTheContextLookup: process.
	swap restore.
	next install.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #devsOriginalAnswer) == originalAnswer.
	self finish: process until: [ result notNil ].
	self assert: result equals: 42.
	next restore
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testHooksTakeOutWhatIsInIfOneSwapCannotBeInstalled [
	"The all-or-nothing install of the hooks: the swap that comes first is installed and is restored again, the alias of it stays, and the failure is the one of the swap that found a replacement."

	| left good bad hooks |
	left := self newSwapOn: #other.
	left install.
	good := self newSwapOn: #answer.
	bad := self newSwapOn: #other.
	hooks := DEVSProcessHooks new.
	hooks instVarNamed: 'swaps' put: { good. bad }.
	self should: [ hooks install ] raise: DEVSProcessSwapFoundReplacement.
	self deny: good isInstalled.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #answer) == originalAnswer.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #devsOriginalAnswer) == originalAnswer.
	self assert: left isInstalled.
	left restore
]

{ #category : 'tests' }
DEVSProcessMethodSwapTest >> testInstallAndRestoreLeaveTheAliasAndTheVeryOriginal [
	| swap |
	swap := self newSwap.
	self deny: (DEVSProcessSwapProbe includesSelector: #devsOriginalAnswer).
	swap install.
	self deny: (DEVSProcessSwapProbe compiledMethodAt: #answer) == originalAnswer.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #devsOriginalAnswer) == originalAnswer.
	self assert: DEVSProcessSwapProbe new answer equals: 42.
	swap restore.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #answer) == originalAnswer.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #devsOriginalAnswer) == originalAnswer.
	swap install.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #devsOriginalAnswer) == originalAnswer.
	swap restore.
	self assert: (DEVSProcessSwapProbe compiledMethodAt: #answer) == originalAnswer
]
