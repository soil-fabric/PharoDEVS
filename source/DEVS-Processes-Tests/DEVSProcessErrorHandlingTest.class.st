"
What an error, a warning or a notification that nobody handles does in a process of a component: it ends in the log of the run, and no debugger opens. The way there is the error handler of the process (Process>>errorHandler:), which the component sets on its processes and on every process they fork - not the UIManager, which Pharo 14 no longer asks.
"
Class {
	#name : 'DEVSProcessErrorHandlingTest',
	#superclass : 'TestCase',
	#instVars : [
		'simulation',
		'events'
	],
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessErrorHandlingTest >> setUp [
	super setUp.
	simulation := DEVSProcessSimulation seed: 1.
	events := OrderedCollection new
]

{ #category : 'running' }
DEVSProcessErrorHandlingTest >> tearDown [
	DEVSProcessSimulation releaseHooks.
	super tearDown
]

{ #category : 'tests' }
DEVSProcessErrorHandlingTest >> testAForkedProcessHasTheHandlerOfItsComponent [
	| component |
	component := simulation addComponentNamed: 'a' address: '10.0.0.1'.
	component start: [
		events add: Processor activeProcess errorHandler.
		[ events add: Processor activeProcess errorHandler.
		[ events add: Processor activeProcess errorHandler ] fork ] fork ].
	simulation runTo: 10.
	self assert: events size equals: 3.
	self assert: events asSet size equals: 1.
	self assert: events first equals: component errorHandler.
	self deny: Processor activeProcess errorHandler == component errorHandler
]

{ #category : 'tests' }
DEVSProcessErrorHandlingTest >> testANotificationNobodyHandlesIsResumed [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		events add: (SystemNotification signal: 'fyi').
		events add: 'went on' ].
	simulation runTo: 10.
	self assert: events asArray equals: #( nil 'went on' ).
	self assert: simulation unhandledErrors isEmpty.
	self assert: simulation warnings isEmpty
]

{ #category : 'tests' }
DEVSProcessErrorHandlingTest >> testAProcessOfAnotherComponentHasItsOwnHandler [
	| a b |
	a := simulation addComponentNamed: 'a' address: '10.0.0.1'.
	b := simulation addComponentNamed: 'b' address: '10.0.0.2'.
	a start: [ events add: Processor activeProcess errorHandler ].
	b start: [ events add: Processor activeProcess errorHandler ].
	simulation runTo: 10.
	self assert: events asArray equals: { a errorHandler. b errorHandler }.
	self deny: a errorHandler == b errorHandler
]

{ #category : 'tests' }
DEVSProcessErrorHandlingTest >> testAWarningIsLoggedAndTheProcessGoesOn [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		(Delay forMilliseconds: 10) wait.
		events add: (Warning signal: 'careful').
		events add: 'went on' ].
	simulation runTo: 100.
	self assert: events asArray equals: #( nil 'went on' ).
	self assert: simulation unhandledErrors isEmpty.
	self assert: simulation warnings size equals: 1.
	self assert: (simulation warnings first detail includesSubstring: 'careful').
	self assert: simulation warnings first time equals: 10
]

{ #category : 'tests' }
DEVSProcessErrorHandlingTest >> testAnErrorInAForkedProcessEndsInTheLog [
	"A real Error, outside the test runner: under SUnit the execution environment wraps every process that is forked while a test runs, and its process monitor keeps an errored process suspended, so the error never reaches the error handler of the process. A run in production is not under SUnit; DefaultExecutionEnvironment is what it has."

	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		[
			(Delay forMilliseconds: 10) wait.
			Error signal: 'forked boom'.
			events add: 'not reached' ] fork ].
	DefaultExecutionEnvironment beActiveDuring: [ simulation runTo: 100 ].
	self assert: events isEmpty.
	self assert: simulation unhandledErrors size equals: 1.
	self assert: (simulation unhandledErrors first detail includesSubstring: 'forked boom').
	self assert: simulation unhandledErrors first time equals: 10
]

{ #category : 'tests' }
DEVSProcessErrorHandlingTest >> testAnErrorInAForkedProcessOfAForkedProcessEndsInTheLog [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		[ [
			(Delay forMilliseconds: 10) wait.
			Error signal: 'deep boom' ] fork ] fork ].
	DefaultExecutionEnvironment beActiveDuring: [ simulation runTo: 100 ].
	self assert: simulation unhandledErrors size equals: 1.
	self assert: (simulation unhandledErrors first detail includesSubstring: 'deep boom')
]

{ #category : 'tests' }
DEVSProcessErrorHandlingTest >> testAnErrorInAProcessOfAComponentEndsInTheLog [
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		(Delay forMilliseconds: 10) wait.
		Error signal: 'boom'.
		events add: 'not reached' ].
	simulation runTo: 100.
	self assert: events isEmpty.
	self assert: simulation unhandledErrors size equals: 1.
	self assert: (simulation unhandledErrors first detail includesSubstring: 'boom').
	self assert: simulation unhandledErrors first componentName equals: 'a'.
	self assert: simulation unhandledErrors first time equals: 10
]

{ #category : 'tests' }
DEVSProcessErrorHandlingTest >> testTheProcessesOfTheImageKeepTheirHandlerWhileTheRunGoes [
	| before |
	before := { Processor activeProcess errorHandler. UIManager default class. UIManager default identityHash }.
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		events add: { UIManager default class. UIManager default identityHash } ].
	simulation runTo: 10.
	"The UIManager is not touched at all: the way of an unhandled error does not lead through it."
	self assert: events first equals: (before copyFrom: 2 to: 3).
	self assert: Processor activeProcess errorHandler equals: before first
]

{ #category : 'tests' }
DEVSProcessErrorHandlingTest >> testTheSocketHandlerUnderstandsWhatProcessSendsToItsHandler [
	"Process hands an unhandled error, warning or notification to its error handler, and nothing else: read here from the methods of Process in the image at hand, for every version of Pharo."

	| sent missing |
	sent := Set new.
	Process methods do: [ :method |
		method ast nodesDo: [ :node |
			(node isMessage and: [
				(node receiver isMessage and: [ node receiver selector = #errorHandler ])
					or: [ node receiver isVariable and: [ node receiver name = 'errorHandler' ] ] ])
				ifTrue: [ sent add: node selector ] ] ].
	self assert: sent notEmpty.
	missing := sent reject: [ :selector | DEVSProcessErrorHandler canUnderstand: selector ].
	self assert: missing isEmpty description: 'The error handler of a component does not understand: ' , (', ' join: missing asSortedCollection)
]
