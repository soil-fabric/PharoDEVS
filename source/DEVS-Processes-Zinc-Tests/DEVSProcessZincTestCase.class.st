"
What the tests of Zinc in simulated components share: a run with a client at 10.0.0.1 and a server at 10.0.0.2, 20 milliseconds of latency each way, a way to start a real ZnServer in the server component, and the means to note what a process saw, and when.
"
Class {
	#name : 'DEVSProcessZincTestCase',
	#superclass : 'TestCase',
	#instVars : [
		'simulation',
		'client',
		'server',
		'events'
	],
	#category : 'DEVS-Processes-Zinc-Tests',
	#package : 'DEVS-Processes-Zinc-Tests'
}

{ #category : 'running' }
DEVSProcessZincTestCase >> dropFirstDataFromServerAfter: aSequence [
	"The first segment with bytes that the server sends beyond that sequence number is lost: a piece in the middle of what it is answering."

	simulation router dropFirstMessageMatching: [ :message |
		message sourceAddress = '10.0.0.2' and: [
			message payload isData and: [ message payload sequence > aSequence ] ] ]
]

{ #category : 'running' }
DEVSProcessZincTestCase >> note: anObject [
	"What a process saw, with the model time it saw it."

	events add: { Time millisecondClockValue. anObject }
]

{ #category : 'running' }
DEVSProcessZincTestCase >> runTo: milliseconds [
	"A process that died of an error would only show as a missing note; so a run of these has none, and when there is one the failure says what it was."

	simulation runTo: milliseconds.
	self
		assert: simulation unhandledErrors isEmpty
		description: 'A process died of an unhandled error: ' , (', ' join: (simulation unhandledErrors collect: #printString))
]

{ #category : 'running' }
DEVSProcessZincTestCase >> setUp [
	super setUp.
	simulation := DEVSProcessSimulation seed: 1.
	simulation network router: DEVSProcessZincSelectiveRouter new.
	simulation router defaultLatency: 20.
	events := OrderedCollection new.
	client := simulation addComponentNamed: 'client' address: '10.0.0.1'.
	server := simulation addComponentNamed: 'server' address: '10.0.0.2'
]

{ #category : 'running' }
DEVSProcessZincTestCase >> startServerAnswering: aBlock [
	"A ZnServer on port 80 of the server component, which answers every request with what aBlock makes of it."

	server start: [
		(ZnServer on: 80)
			onRequestRespond: aBlock;
			start.
		(Delay forSeconds: 100000) wait ]
]

{ #category : 'running' }
DEVSProcessZincTestCase >> tearDown [
	DEVSProcessSimulation releaseHooks.
	super tearDown
]
