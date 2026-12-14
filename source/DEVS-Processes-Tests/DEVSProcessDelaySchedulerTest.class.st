"
The delay scheduler of a run: put in with Delay scheduler:, wrapping the real one, diverting the Delays of component processes into model time and leaving every other Delay to the real scheduler, and put back - only where it still is. And that it answers everything that Pharo asks of a delay scheduler, read from the senders in the image at hand.
"
Class {
	#name : 'DEVSProcessDelaySchedulerTest',
	#superclass : 'TestCase',
	#instVars : [
		'simulation',
		'swap'
	],
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessDelaySchedulerTest >> newSwap [
	^ DEVSProcessSettingSwap
		on: Delay
		getter: #scheduler
		setter: #scheduler:
		replacingWith: [ :scheduler | DEVSProcessDelayScheduler wrapping: scheduler ]
		named: 'The delay scheduler'
]

{ #category : 'running' }
DEVSProcessDelaySchedulerTest >> setUp [
	super setUp.
	simulation := DEVSProcessSimulation seed: 1.
	swap := self newSwap
]

{ #category : 'running' }
DEVSProcessDelaySchedulerTest >> tearDown [
	"What a failing test left in place is put back, so that one failure does not become many."

	| real |
	real := Delay scheduler.
	[ real isKindOf: DEVSProcessDelayScheduler ] whileTrue: [ real := real wrapped ].
	Delay scheduler == real ifFalse: [ Delay scheduler: real ].
	DEVSProcessSimulation releaseHooks.
	super tearDown
]

{ #category : 'tests' }
DEVSProcessDelaySchedulerTest >> testADelayOfAProcessOutsideTheComponentsRunsInRealTimeWhileInstalled [
	| elapsed |
	swap install.
	elapsed := [ (Delay forMilliseconds: 60) wait ] timeToRun.
	swap restore.
	self assert: elapsed asMilliSeconds >= 55.
	self assert: elapsed asMilliSeconds < 1000
]

{ #category : 'tests' }
DEVSProcessDelaySchedulerTest >> testADelayThatWaitedInTheRealSchedulerBeforeTheInstallStillEndsAfterTheRestore [
	| real done |
	real := Delay scheduler.
	done := Semaphore new.
	[ (Delay forMilliseconds: 300) wait. done signal ] fork.
	(Delay forMilliseconds: 20) wait.
	swap install.
	swap restore.
	self assert: Delay scheduler == real.
	self deny: (done waitTimeoutMilliseconds: 2000)
]

{ #category : 'tests' }
DEVSProcessDelaySchedulerTest >> testAForgottenSwapIsRestoredByTheNextRun [
	| real |
	real := Delay scheduler.
	simulation addComponentNamed: 'a' address: '10.0.0.1'.
	simulation runTo: 10.
	self assert: Delay scheduler == real.
	self deny: (Delay scheduler isKindOf: DEVSProcessDelayScheduler)
]

{ #category : 'tests' }
DEVSProcessDelaySchedulerTest >> testDelayAsksOurSchedulerAndSaysItsClass [
	| real |
	real := Delay scheduler.
	swap install.
	self assert: (Delay scheduler isKindOf: DEVSProcessDelayScheduler).
	self assert: Delay scheduler wrapped == real.
	self assert: Delay delaySchedulerClass equals: DEVSProcessDelayScheduler.
	swap restore.
	self assert: Delay scheduler == real.
	self assert: Delay delaySchedulerClass equals: real class
]

{ #category : 'tests' }
DEVSProcessDelaySchedulerTest >> testEverythingElseGoesToTheWrappedScheduler [
	| recorder wrapper |
	recorder := DEVSProcessSchedulerRecorder new.
	wrapper := DEVSProcessDelayScheduler wrapping: recorder.
	#( anyActive nextWakeUpTime schedulingProcess shutDown startTimerEventLoop startUp stopTimerEventLoop ) do: [ :selector |
		self assert: (wrapper perform: selector) equals: selector ].
	self assert: (recorder sent collect: #selector) asArray equals: #( anyActive nextWakeUpTime schedulingProcess shutDown startTimerEventLoop startUp stopTimerEventLoop ).
	"A Delay of a process outside the components is for the wrapped scheduler, to schedule and to unschedule."
	wrapper schedule: (Delay forMilliseconds: 1).
	wrapper unschedule: (Delay forMilliseconds: 1).
	self assert: (recorder sent last: 2) first selector equals: #schedule:.
	self assert: recorder sent last selector equals: #unschedule:
]

{ #category : 'tests' }
DEVSProcessDelaySchedulerTest >> testRestoreDoesNotPutTheOriginalOverAnotherScheduler [
	| real other |
	real := Delay scheduler.
	swap install.
	other := DEVSProcessSchedulerRecorder new.
	Delay scheduler: other.
	self should: [ swap restore ] raise: DEVSProcessSwapReplaced.
	self assert: Delay scheduler == other.
	"Nothing is left to restore; the one who replaced it owns the place."
	self deny: swap isInstalled.
	Delay scheduler: real
]

{ #category : 'tests' }
DEVSProcessDelaySchedulerTest >> testTheSchedulerAnswersEveryMessageThatTheImageSendsToOne [
	"The senders of #scheduler and #delaySchedulerClass in the image at hand - Delay, its settings, tests - and what they send to the scheduler: all of it is answered, in every version of Pharo."

	| methods sent missing |
	methods := (SystemNavigation default allSendersOf: #scheduler) , (SystemNavigation default allSendersOf: #delaySchedulerClass).
	methods := methods select: [ :method | method methodClass == Delay or: [ method methodClass == Delay class ] ].
	self assert: methods notEmpty.
	sent := Set new.
	methods do: [ :method |
		method ast nodesDo: [ :node |
			(node isMessage and: [
				(node receiver isMessage and: [ node receiver selector = #scheduler ])
					or: [ node receiver isVariable and: [ #('Scheduler' 'newScheduler' 'oldScheduler') includes: node receiver name ] ] ])
				ifTrue: [ sent add: node selector ] ] ].
	self assert: sent notEmpty.
	missing := sent reject: [ :selector | DEVSProcessDelayScheduler canUnderstand: selector ].
	self assert: missing isEmpty description: 'The simulation delay scheduler does not understand: ' , (', ' join: missing asSortedCollection)
]

{ #category : 'tests' }
DEVSProcessDelaySchedulerTest >> testTheWaitOfAComponentProcessIsInModelTimeThroughTheSwap [
	| events |
	events := OrderedCollection new.
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		(Delay forMilliseconds: 250) wait.
		events add: Time millisecondClockValue.
		events add: ([ (Semaphore new) waitTimeoutMilliseconds: 100 ] value) ].
	simulation runTo: 1000.
	self assert: events asArray equals: #( 250 true )
]
