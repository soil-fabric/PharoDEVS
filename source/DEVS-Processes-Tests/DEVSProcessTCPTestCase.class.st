"
What the tests of the simulated TCP socket share: a run with a client at 10.0.0.1 and a server at 10.0.0.2, 20 milliseconds of latency each way, and the means to note what a process saw, and when.
"
Class {
	#name : 'DEVSProcessTCPTestCase',
	#superclass : 'TestCase',
	#instVars : [
		'simulation',
		'client',
		'server',
		'events'
	],
	#category : 'DEVS-Processes-Tests',
	#package : 'DEVS-Processes-Tests'
}

{ #category : 'running' }
DEVSProcessTCPTestCase >> note: anObject [
	"What a process saw, with the model time it saw it."

	events add: { Time millisecondClockValue. anObject }
]

{ #category : 'running' }
DEVSProcessTCPTestCase >> patternOfSize: anInteger [
	"Bytes that tell where in the stream they are, so that a wrong order or a missing piece shows."

	^ (1 to: anInteger) collect: [ :i | (i * 7 + (i // 251)) \\ 256 ] as: ByteArray
]

{ #category : 'running' }
DEVSProcessTCPTestCase >> readExactly: count from: aSocket [
	"The next count bytes, waiting for them."

	| buffer got |
	buffer := ByteArray new: count.
	got := 0.
	[ got < count ] whileTrue: [
		aSocket waitForDataFor: 30.
		got := got + (aSocket receiveSomeDataInto: buffer startingAt: got + 1 count: count - got) ].
	^ buffer
]

{ #category : 'running' }
DEVSProcessTCPTestCase >> runTo: milliseconds [
	"A process that died of an error would only show as a missing note; so a run of these has none."

	simulation runTo: milliseconds.
	self assert: simulation unhandledErrors isEmpty
]

{ #category : 'running' }
DEVSProcessTCPTestCase >> setUp [
	super setUp.
	simulation := DEVSProcessSimulation seed: 1.
	simulation router defaultLatency: 20.
	events := OrderedCollection new.
	client := simulation addComponentNamed: 'client' address: '10.0.0.1'.
	server := simulation addComponentNamed: 'server' address: '10.0.0.2'
]

{ #category : 'running' }
DEVSProcessTCPTestCase >> tearDown [
	DEVSProcessSimulation releaseHooks.
	super tearDown
]
