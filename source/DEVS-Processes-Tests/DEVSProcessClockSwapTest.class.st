"
The clock of a run is the one thing that is replaced while the rest of the image goes on: Time class>>primUTCMicrosecondsClock and millisecondClockValue are swapped in their method table, and the replacement answers model time to the processes of a component and the real clock to every other process. What this class looks at: that the other processes - the UI, the Zinc servers of the image, the process that drives the run - see a clock that is real; that the replacement reads nothing that could block or lead back to the clock; what it is like for a process that is inside the replacement when the swap is taken out; and where the two timelines meet.
"
Class {
	#name : 'DEVSProcessClockSwapTest',
	#superclass : 'TestCase',
	#instVars : [
		'simulation',
		'events'
	],
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessClockSwapTest >> setUp [
	super setUp.
	simulation := DEVSProcessSimulation seed: 1.
	events := OrderedCollection new
]

{ #category : 'running' }
DEVSProcessClockSwapTest >> tearDown [
	DEVSProcessSimulation releaseHooks.
	super tearDown
]

{ #category : 'tests' }
DEVSProcessClockSwapTest >> testAComponentSeesModelTimeAndEveryoneElseRealTime [
	"The two timelines in one run: what a component reads is the year 2000 of the model, what the process that drives the run reads is now. A value from one compared with a value from the other is the mixed case."

	| component real |
	component := simulation addComponentNamed: 'a' address: '10.0.0.1'.
	simulation installHooks.
	component spawn: [ events add: { DateAndTime now year. Date today year. Time millisecondClockValue } ] named: 'reader'.
	(Delay forMilliseconds: 50) wait.
	real := { DateAndTime now year. Date today year }.
	self assert: events asArray equals: { { 2000. 2000. 0 } }.
	self assert: real first >= 2025.
	self assert: real last >= 2025
]

{ #category : 'tests' }
DEVSProcessClockSwapTest >> testADeadlineInAComponentAgreesWithItsDelays [
	"The pattern of Socket>>waitForDataFor: and NetNameResolver: a start time, a loop that waits in slices, and Time millisecondsSince:. In model time the wait and the clock are the same clock, so the loop ends when the deadline is there and not a slice later."

	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| start slices |
		start := Time millisecondClockValue.
		slices := 0.
		[ (Time millisecondsSince: start) < 100 ] whileTrue: [ (Delay forMilliseconds: 30) wait. slices := slices + 1 ].
		events add: { slices. Time millisecondsSince: start }.
		start := Time millisecondClockValue.
		events add: ((Semaphore new) waitTimeoutMilliseconds: 75).
		events add: (Time millisecondsSince: start) ].
	simulation runTo: 1000.
	self assert: events asArray equals: { { 4. 120 }. true. 75 }
]

{ #category : 'tests' }
DEVSProcessClockSwapTest >> testAProcessForkedByAComponentReadsModelTimeFromItsFirstInstruction [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		(Delay forMilliseconds: 40) wait.
		[ events add: { Time millisecondClockValue. Time primUTCMicrosecondsClock } ] fork ].
	simulation runTo: 100.
	self assert: events size equals: 1.
	self assert: events first first equals: 40.
	self assert: events first last < 3200000000000000.
	self assert: events first last equals: (simulation utcMicroseconds - 60000)
]

{ #category : 'tests' }
DEVSProcessClockSwapTest >> testAProcessOutsideTheComponentsSeesARealMonotonicClockWhileInstalled [
	| last before value after realMs |
	simulation installHooks.
	last := 0.
	1 to: 2000 do: [ :each |
		before := Time devsOriginalPrimUTCMicrosecondsClock.
		value := Time primUTCMicrosecondsClock.
		after := Time devsOriginalPrimUTCMicrosecondsClock.
		self assert: value >= before.
		self assert: value <= after.
		self assert: value >= last.
		last := value ].
	"Everything that is made from it."
	self assert: (Time microsecondClockValue - Time devsOriginalPrimUTCMicrosecondsClock) abs < 1000000.
	self assert: (Time totalSeconds - (Time devsOriginalPrimUTCMicrosecondsClock // 1000000)) abs <= 1.
	self assert: ((DateAndTime now - DateAndTime epoch) asSeconds - (Time devsOriginalPrimUTCMicrosecondsClock // 1000000)) abs <= 1.
	self assert: DateAndTime now year >= 2025.
	"The millisecond clock is its own primitive."
	realMs := Time devsOriginalMillisecondClockValue.
	self assert: (Time millisecondClockValue - realMs) abs < 1000.
	self assert: Time millisecondClockValue >= realMs
]

{ #category : 'tests' }
DEVSProcessClockSwapTest >> testAProcessThatIsBeingTerminatedReadsTheRealClockInItsEnsureBlock [
	| process box |
	simulation installHooks.
	box := Array new: 1.
	process := [ [ Semaphore new wait ] ensure: [ box at: 1 put: Time primUTCMicrosecondsClock ] ] forkAt: Processor userBackgroundPriority.
	(Delay forMilliseconds: 20) wait.
	process terminate.
	self assert: (box at: 1) notNil.
	self assert: ((box at: 1) - Time devsOriginalPrimUTCMicrosecondsClock) abs < 1000000
]

{ #category : 'tests' }
DEVSProcessClockSwapTest >> testAProcessWithoutAnEnvironmentAtTimingPriorityReadsTheRealClock [
	"A process that never had a process-specific variable has no env at all; at the priority of the delay scheduler it reads the clock the moment it is started."

	| done box |
	simulation installHooks.
	done := Semaphore new.
	box := Array new: 3.
	[
		box at: 1 put: Time primUTCMicrosecondsClock.
		box at: 2 put: Time millisecondClockValue.
		box at: 3 put: Time devsOriginalPrimUTCMicrosecondsClock.
		done signal ] forkAt: Processor timingPriority.
	self deny: (done waitTimeoutMilliseconds: 2000).
	self assert: ((box at: 1) - (box at: 3)) abs < 1000000.
	self assert: (box at: 1) > 3000000000000000.
	self assert: ((box at: 2) - Time devsOriginalMillisecondClockValue) abs < 1000
]

{ #category : 'tests' }
DEVSProcessClockSwapTest >> testARealDelayAndASemaphoreTimeoutOutsideTheComponentsTakeRealTime [
	| delay timeout |
	simulation installHooks.
	delay := [ (Delay forMilliseconds: 80) wait ] timeToRun.
	timeout := [ Semaphore new waitTimeoutMilliseconds: 80 ] timeToRun.
	self assert: delay asMilliSeconds >= 75.
	self assert: delay asMilliSeconds < 1000.
	self assert: timeout asMilliSeconds >= 75.
	self assert: timeout asMilliSeconds < 1000
]

{ #category : 'tests' }
DEVSProcessClockSwapTest >> testARestoreWhileAProcessIsInsideTheReplacementDoesNotTakeAwayWhatItIsAboutToCall [
	"The replacement ends in a send of the alias under which the original is kept. A process that has asked the context and is about to send it - preempted in the lookup of the context, say - must still find it when the swap is restored meanwhile; restore removes the alias. Stepped by hand so that it is the same every time. This is how it is today: a process in that place gets doesNotUnderstand:, so the test is an expected failure until restore leaves the alias in place or waits for such processes."

	<expectedFailure>
	| swap probe process steps top seenContext |
	swap := DEVSProcessMethodSwap
		in: DEVSProcessSwapProbe
		selector: #answer
		source: 'answer
	^ DEVSProcessContext value
		ifNil: [ self {original} ]
		ifNotNil: [ :component | 0 ]'.
	probe := DEVSProcessSwapProbe new.
	swap install.
	[
		process := [ probe answer ] newProcess.
		steps := 0.
		seenContext := false.
		[ process step.
		steps := steps + 1.
		top := process suspendedContext.
		top method selector = #value ifTrue: [ seenContext := true ].
		(seenContext and: [ top method selector == #answer ]) or: [ steps > 400 ] ] whileFalse.
		self assert: steps < 400.
		swap restore.
		1 to: 8 do: [ :each |
			process suspendedContext ifNotNil: [
				process step.
				self deny: (process suspendedContext notNil and: [ process suspendedContext method selector == #doesNotUnderstand: ]) description: 'the process asked for the alias that restore removed' ] ] ] ensure: [
			swap restore.
			process terminate ]
]

{ #category : 'tests' }
DEVSProcessClockSwapTest >> testSteppingAComponentProcessFromAnotherProcessReadsModelTime [
	"What the debugger does: it steps the suspended process from its own process, on behalf of the stepped one (Process>>evaluate:onBehalfOf: sets the effective process), so that the process-specific variables are those of the stepped process. A clock read while stepping a component process is model time, not real time."

	| component process box steps |
	component := simulation addComponentNamed: 'a' address: '10.0.0.1'.
	simulation installHooks.
	box := Array new: 2.
	process := [
		DEVSProcessContext value: component.
		box at: 1 put: Time millisecondClockValue.
		box at: 2 put: Time primUTCMicrosecondsClock ] newProcess.
	steps := 0.
	[ (box at: 2) isNil and: [ steps < 1000 ] ] whileTrue: [
		process step.
		steps := steps + 1 ].
	self assert: (box at: 1) equals: 0.
	self assert: (box at: 2) equals: simulation utcMicroseconds
]

{ #category : 'tests' }
DEVSProcessClockSwapTest >> testTheContextVariableExistsBeforeTheFirstReadOfAProcessAtAnyPriority [
	"The first #value of a process-specific variable creates its sole instance, lazily and not atomically. After a run - and the run's processes read it from the first transition on - it is there; a clock read by a process at a high priority during install has nothing to create."

	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [ events add: DEVSProcessContext value ].
	simulation runTo: 10.
	self assert: events size equals: 1.
	self assert: (DEVSProcessContext instVarNamed: 'soleInstance') notNil
]

{ #category : 'tests' }
DEVSProcessClockSwapTest >> testTheMorphicWorldKeepsSteppingWhileTheClockIsReplaced [
	"Observed without touching the UI: the world records the millisecond clock of its own process each cycle, in WorldState's LastCycleTime."

	| ui before after |
	ui := Process allInstances detect: [ :each | each name = 'Morphic UI Process' and: [ each isTerminated not ] ] ifNone: [ nil ].
	ui ifNil: [ ^ self skip: 'the image has no Morphic UI process' ].
	before := WorldState classPool at: #LastCycleTime.
	(Delay forMilliseconds: 200) wait.
	before = (WorldState classPool at: #LastCycleTime) ifTrue: [ ^ self skip: 'the world does not cycle in this image' ].
	simulation installHooks.
	before := WorldState classPool at: #LastCycleTime.
	(Delay forMilliseconds: 400) wait.
	after := WorldState classPool at: #LastCycleTime.
	self assert: after > before.
	"The cycle time is the real millisecond clock, not model time (which starts at 0)."
	self assert: (Time devsOriginalMillisecondClockValue - after) abs < 1000
]

{ #category : 'tests' }
DEVSProcessClockSwapTest >> testTheReplacementAndWhatItCallsReadNothingThatCouldBlockOrComeBackToTheClock [
	"What the replacement sends, and what the methods it reaches send, read from the compiled methods: the context variable, the alias, and the model time of the component. Nothing of Time, Delay, Semaphore or Mutex."

	| forbidden methods |
	simulation installHooks.
	forbidden := #( primUTCMicrosecondsClock microsecondClockValue millisecondClockValue primMillisecondClock wait signal critical: schedule: waitTimeoutMilliseconds: ).
	methods := {
		Time class compiledMethodAt: #primUTCMicrosecondsClock.
		Time class compiledMethodAt: #millisecondClockValue.
		ProcessSpecificVariable class >> #value.
		ProcessSpecificVariable class >> #soleInstance.
		ProcessSpecificVariable >> #value.
		Process >> #psValueAt:.
		DEVSProcessComponent >> #utcMicroseconds.
		DEVSProcessComponent >> #now.
		DEVSProcessSimulation >> #utcMicroseconds.
		DEVSProcessSimulation >> #nowMicroseconds.
		DEVSProcessSimulation >> #now }.
	methods do: [ :method |
		method messages do: [ :selector |
			self deny: (forbidden includes: selector) description: method printString , ' sends ' , selector ] ].
	"Only the replacement sends the original, by its alias."
	self assert: ((Time class compiledMethodAt: #primUTCMicrosecondsClock) messages includes: #devsOriginalPrimUTCMicrosecondsClock)
]
