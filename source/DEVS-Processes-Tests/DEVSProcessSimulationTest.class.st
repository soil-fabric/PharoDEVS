"
Processes of components under model time: what a Delay, a Semaphore timeout, the clocks and the random generators do inside a component, that two runs with one seed are the same run, and that what a process does when it ends is part of the run too.

Whatever a process wants to say it adds to #events with the time its own clock reads, which is model time.
"
Class {
	#name : 'DEVSProcessSimulationTest',
	#superclass : 'TestCase',
	#instVars : [
		'simulation',
		'events'
	],
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessSimulationTest >> randomnessWithSeed: anInteger [
	"What each of three components draws from #atRandom, from a new Random and from #shuffled."

	| run |
	run := DEVSProcessSimulation seed: anInteger.
	events := OrderedCollection new.
	#('a' 'b' 'c') withIndexDo: [ :name :index |
		(run addComponentNamed: name address: '10.0.0.' , index printString) start: [
			events add: { name. 1000000 atRandom. Random new next. #(1 2 3 4 5 6 7 8) shuffled } ] ].
	run runTo: 10.
	^ events asArray sort: [ :x :y | x first <= y first ]
]

{ #category : 'running' }
DEVSProcessSimulationTest >> ringEventsWithSeed: anInteger [
	"Three components that wake up on delays and semaphores with random intervals, wait with timeouts, and send each other datagrams with a random content around a ring."

	| ring names |
	ring := DEVSProcessSimulation seed: anInteger.
	ring router defaultLatency: 15.
	events := OrderedCollection new.
	names := #('alpha' 'beta' 'gamma').
	names withIndexDo: [ :name :index |
		(ring addComponentNamed: name address: '10.0.0.' , index printString)
			start: [ self ringProcessNamed: name next: '10.0.0.' , (index \\ names size + 1) printString ] ].
	ring runTo: 3000.
	^ events asArray
]

{ #category : 'running' }
DEVSProcessSimulationTest >> ringProcessNamed: aName next: anAddress [
	| mailbox semaphore |
	mailbox := DEVSProcessContext value bind: 7.
	semaphore := Semaphore new.
	[ [ (Delay forMilliseconds: 30 + 50 atRandom) wait. semaphore signal ] repeat ] fork.
	[
		| timedOut |
		timedOut := semaphore waitTimeoutMilliseconds: 40.
		events add: { Time millisecondClockValue. aName. timedOut ifTrue: [ 'timeout' ] ifFalse: [ 'signal' ] }.
		mailbox send: { aName. 1000 atRandom. Random new next } printString asByteArray toAddress: anAddress port: 7.
		(mailbox receiveTimeout: 25) ifNotNil: [ :message |
			events add: { Time millisecondClockValue. aName. 'got'. message payload asString. message sourceAddress } ] ] repeat
]

{ #category : 'running' }
DEVSProcessSimulationTest >> setUp [
	super setUp.
	simulation := DEVSProcessSimulation seed: 42.
	events := OrderedCollection new
]

{ #category : 'running' }
DEVSProcessSimulationTest >> tearDown [
	DEVSProcessSimulation releaseHooks.
	super tearDown
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testADelayTakesModelTimeNotRealTime [
	| took |
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		(Delay forMilliseconds: 250) wait.
		events add: Time millisecondClockValue.
		(Delay forSeconds: 3600) wait.
		events add: Time millisecondClockValue ].
	took := [ simulation runTo: 100000000 ] timeToRun.
	self assert: events asArray equals: #(250 3600250).
	self assert: took < 5 seconds
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testASemaphoreTimeoutTakesModelTime [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| semaphore |
		semaphore := Semaphore new.
		[ (Delay forMilliseconds: 200) wait. semaphore signal ] fork.
		events add: (semaphore waitTimeoutMilliseconds: 500) -> Time millisecondClockValue.
		events add: (semaphore waitTimeoutMilliseconds: 100) -> Time millisecondClockValue ].
	simulation runTo: 10000.
	self assert: events asArray equals: { false -> 200. true -> 300 }
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testAnUnhandledErrorGoesToTheLogAndEndsOnlyThatProcess [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		[ (Delay forMilliseconds: 10) wait. events add: 'worker' ] fork.
		Error signal: 'boom'.
		events add: 'not reached' ].
	simulation runTo: 100.
	self assert: events asArray equals: #('worker').
	self assert: simulation unhandledErrors size equals: 1.
	self assert: (simulation unhandledErrors first detail includesSubstring: 'boom').
	self assert: simulation unhandledErrors first componentName equals: 'a'.
	self assert: simulation unhandledErrors first time equals: 0
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testEnsureBlocksOfTheProcessesRunInModelTimeWhenTheRunIsTakenDown [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		[ (Delay forSeconds: 1000) wait ] ensure: [
			(Delay forMilliseconds: 50) wait.
			events add: Time millisecondClockValue ] ].
	simulation runTo: 100.
	self assert: events asArray equals: #(150).
	self assert: simulation leakedProcesses isEmpty
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testEveryWayToAskForTheTimeAnswersModelTime [
	"At model time 250 ms after the epoch of the run, 1 January 2000 UTC, whichever door the question comes in by: Time now, Time nowUTC, the seconds and milliseconds clocks, DateAndTime now and Date today."

	| epoch |
	epoch := DateAndTime year: 2000 month: 1 day: 1 hour: 0 minute: 0 second: 0 offset: Duration zero.
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		(Delay forMilliseconds: 250) wait.
		events add: {
			DateAndTime now asUTC.
			Time nowUTC.
			Time now.
			Time totalSeconds.
			Time primUTCSecondsClock.
			Time primUTCMillisecondsClock.
			Time primUTCMicrosecondsClock.
			Time microsecondClockValue.
			Date today } ].
	simulation runTo: 1000.
	self
		assert: events first first
		equals: (epoch + 250 milliSeconds) asUTC.
	self assert: events first second equals: (Time seconds: 0 nanoSeconds: 250000000).
	self
		assert: events first third asSeconds
		equals: (DateAndTime localTimeZone offset asSeconds) \\ 86400.
	self assert: (events first copyFrom: 4 to: 5) equals: { 3124137600. 3124137600 }.
	self assert: events first sixth equals: 3124137600250.
	self assert: (events first copyFrom: 7 to: 8) equals: { 3124137600250000. 3124137600250000 }.
	self assert: events first ninth equals: (DateAndTime year: 2000 month: 1 day: 1 hour: 0 minute: 0 second: 0 offset: DateAndTime localOffset) asDate
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testProcessesOfOneComponentWakeInTheOrderTheyWaited [
	"The main process waits first: a process that is forked has the priority of the one that forks it, and so does not run before that one waits."

	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		[ (Delay forMilliseconds: 10) wait. events add: 'first' ] fork.
		[ (Delay forMilliseconds: 10) wait. events add: 'second' ] fork.
		(Delay forMilliseconds: 10) wait.
		events add: 'main' ].
	simulation runTo: 100.
	self assert: events asArray equals: #('main' 'first' 'second')
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testRandomnessComesFromTheSeedPerComponent [
	| once again other |
	once := self randomnessWithSeed: 7.
	again := self randomnessWithSeed: 7.
	other := self randomnessWithSeed: 8.
	self assert: once equals: again.
	self deny: once = other.
	self assert: once size equals: 3.
	self assert: (once collect: #second) asSet size equals: 3
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testTheProcessesStartAtTimeZero [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [ events add: Time millisecondClockValue ].
	(simulation addComponentNamed: 'b' address: '10.0.0.2') start: [ events add: Time millisecondClockValue ].
	simulation runTo: 10.
	self assert: events asArray equals: #(0 0)
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testTheRunEndsAtTheLastEventNotBeyondTheEnd [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		[ (Delay forMilliseconds: 100) wait. events add: Time millisecondClockValue ] repeat ].
	simulation runTo: 350.
	self assert: events asArray equals: #(100 200 300)
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testTheUIManagerOfTheImageTakesErrorsOfForkedProcessesToTheLog [
	"What a test runner does not intercept: the unhandled error of a process that a simulated process forked reaches the UI manager, which would open a debugger. Here it ends in the log."

	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		[
			(Delay forMilliseconds: 10) wait.
			UIManager default handleError: (Error new messageText: 'forked boom'; yourself).
			events add: 'not reached' ] fork ].
	simulation runTo: 100.
	self assert: events isEmpty.
	self assert: simulation unhandledErrors size equals: 1.
	self assert: (simulation unhandledErrors first detail includesSubstring: 'forked boom').
	self assert: simulation unhandledErrors first time equals: 10
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testTheUnixEpochIsWhereTheModelClockStartsFrom [
	"The run starts at 1 January 2000 UTC, counted from the Unix epoch in epochMicroseconds and from 1901, as Pharo counts, in utcMicroseconds."

	self assert: simulation epochMicroseconds equals: 946684800 * 1000000.
	self
		assert: simulation utcMicroseconds
		equals: simulation epochMicroseconds + (((DateAndTime fromUnixTime: 0) asUTC - DateAndTime epoch asUTC) asSeconds * 1000000)
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testTheWallClockIsModelTime [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		| before |
		before := DateAndTime now.
		(Delay forMilliseconds: 250) wait.
		events add: (DateAndTime now - before) asMilliSeconds.
		events add: Time microsecondClockValue - simulation utcMicroseconds ].
	simulation runTo: 1000.
	self assert: events asArray equals: #(250 0)
]

{ #category : 'tests' }
DEVSProcessSimulationTest >> testThreeComponentsGiveTheSameEventSequenceInTwoRuns [
	| first second other |
	first := self ringEventsWithSeed: 5.
	second := self ringEventsWithSeed: 5.
	other := self ringEventsWithSeed: 6.
	self assert: first equals: second.
	self deny: first = other.
	self assert: first size > 60.
	self assert: ((first select: [ :each | each size = 3 ]) collect: #third) asSet equals: #('timeout' 'signal') asSet.
	self assert: (first anySatisfy: [ :each | each size = 5 ])
]
