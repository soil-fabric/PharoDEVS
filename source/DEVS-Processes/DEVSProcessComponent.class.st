"
One simulated machine: real Pharo processes that run only inside the transitions of this component. A datagram that arrives (external transition) or an alarm that falls due (internal transition) wakes processes, and the transition returns when all of them wait again. Time does not pass meanwhile, so what the processes do at that moment of model time is one atomic step of the model.

What they send is collected and handed to the router one datagram per step, with a time advance of zero while there is more to send. Otherwise the component sleeps until its earliest alarm, or for ever.

Everything that blocks a process of a component has to be one of the simulated primitives: a Delay, a Semaphore with or without timeout, a mailbox. A process that something outside the simulation wakes up, or that waits on a file or a real socket, is not seen. A process that wakes without a transition of its own is reported in the log of the run.

I am a host of the network of my simulation: my address names me for the router, #in carries datagrams in and #out carries them out.
"
Class {
	#name : 'DEVSProcessComponent',
	#superclass : 'DEVSAtomicComponent',
	#instVars : [
		'processSimulation',
		'address',
		'generator',
		'pendingStart',
		'alarms',
		'outbox',
		'mailboxes',
		'inTransition',
		'undeliveredCount'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'accessing' }
DEVSProcessComponent >> address [
	^ address
]

{ #category : 'accessing' }
DEVSProcessComponent >> address: aString [
	address := aString
]

{ #category : 'alarms' }
DEVSProcessComponent >> after: milliseconds do: aBlock [
	"Run aBlock when that much model time has passed. Answers the alarm, which can be cancelled."

	| alarm |
	alarm := DEVSProcessAlarm new
		time: self now + milliseconds;
		sequence: processSimulation nextSequence;
		component: self;
		action: aBlock;
		yourself.
	alarms add: alarm.
	^ alarm
]

{ #category : 'transport' }
DEVSProcessComponent >> bind: anInteger [
	"Open a mailbox on that port. Datagrams for a port nobody has bound are dropped and counted."

	mailboxes at: anInteger ifPresent: [ :box | ^ self error: 'port ' , anInteger asString , ' is already bound' ].
	^ mailboxes at: anInteger put: (DEVSProcessMailbox component: self port: anInteger)
]

{ #category : 'alarms' }
DEVSProcessComponent >> cancelAlarm: anAlarm [
	alarms remove: anAlarm ifAbsent: [  ]
]

{ #category : 'alarms' }
DEVSProcessComponent >> earliestAlarm [
	^ alarms ifEmpty: [ nil ] ifNotEmpty: [ alarms first ]
]

{ #category : 'modeling' }
DEVSProcessComponent >> externalTransition [
	| message |
	message := self peekFrom: #in.
	message ifNil: [ ^ self ].
	self inTransitionDo: [ self receive: message ]
]

{ #category : 'alarms' }
DEVSProcessComponent >> fireAlarm: anAlarm [
	"Alarms fire in a transition of their own component - or, while a run is being taken down, one by one from the simulation."

	alarms remove: anAlarm ifAbsent: [ ^ self ].
	self inTransitionDo: [ anAlarm fire ]
]

{ #category : 'alarms' }
DEVSProcessComponent >> fireDueAlarms [
	[ alarms notEmpty and: [ alarms first time <= self now ] ] whileTrue: [
		self fireAlarm: alarms first ]
]

{ #category : 'accessing' }
DEVSProcessComponent >> generator [
	"The random generator of this component, seeded from the seed of the run."

	^ generator
]

{ #category : 'accessing' }
DEVSProcessComponent >> generator: aRandom [
	generator := aRandom
]

{ #category : 'modeling' }
DEVSProcessComponent >> inTransitionDo: aBlock [
	| outer |
	outer := inTransition.
	inTransition := true.
	^ aBlock ensure: [ inTransition := outer ]
]

{ #category : 'initialization' }
DEVSProcessComponent >> initialize [
	super initialize.
	self addInputPortNamed: #in.
	self addOutputPortNamed: #out.
	alarms := SortedCollection sortBlock: [ :a :b | a isBefore: b ].
	outbox := OrderedCollection new.
	mailboxes := Dictionary new.
	inTransition := false.
	undeliveredCount := 0
]

{ #category : 'modeling' }
DEVSProcessComponent >> internalTransition [
	"Either the datagram that went out in this step is done with, or - with nothing to send - it is time for the alarms that are due."

	outbox ifNotEmpty: [
		outbox removeFirst.
		^ self ].
	self inTransitionDo: [
		pendingStart ifNotNil: [ :block |
			pendingStart := nil.
			self spawn: block named: 'main' ].
		self fireDueAlarms ]
]

{ #category : 'processes' }
DEVSProcessComponent >> livingProcesses [
	^ processSimulation livingProcessesOf: self
]

{ #category : 'accessing' }
DEVSProcessComponent >> mailboxOn: anInteger [
	^ mailboxes at: anInteger ifAbsent: [ nil ]
]

{ #category : 'accessing' }
DEVSProcessComponent >> nextSeed [
	"A seed for a generator that a process of this component creates for itself, drawn from the generator of the component. Positive and below the modulus of the generator."

	^ generator nextInteger: 2147483646
]

{ #category : 'time' }
DEVSProcessComponent >> now [
	"Model time in milliseconds."

	^ processSimulation now
]

{ #category : 'time' }
DEVSProcessComponent >> nowMicroseconds [
	^ processSimulation nowMicroseconds
]

{ #category : 'modeling' }
DEVSProcessComponent >> outputFunction [
	outbox ifNotEmpty: [ self poke: outbox first to: #out ]
]

{ #category : 'processes' }
DEVSProcessComponent >> prepareTeardown [
	"The run is over: what has not gone out will not, and nobody is left to receive."

	pendingStart := nil.
	outbox removeAll.
	mailboxes values do: [ :box | box close ]
]

{ #category : 'printing' }
DEVSProcessComponent >> printOn: aStream [
	aStream << 'component ' << self name asString << ' ' << address asString
]

{ #category : 'accessing' }
DEVSProcessComponent >> processSimulation [
	^ processSimulation
]

{ #category : 'accessing' }
DEVSProcessComponent >> processSimulation: aSimulation [
	processSimulation := aSimulation
]

{ #category : 'transport' }
DEVSProcessComponent >> receive: aMessage [
	(mailboxes at: aMessage destinationPort ifAbsent: [ nil ])
		ifNil: [
			undeliveredCount := undeliveredCount + 1.
			processSimulation log: #undelivered component: self detail: aMessage printString ]
		ifNotNil: [ :box | box deliver: aMessage ]
]

{ #category : 'processes' }
DEVSProcessComponent >> reportUnhandledError: anError [
	"A process of this component raised an error nobody handled. It is written to the log of the run, not shown in a debugger, and the process ends."

	processSimulation
		log: #unhandledError
		component: self
		detail: anError class name , ': ' , anError messageText asString.
	Processor activeProcess terminate
]

{ #category : 'alarms' }
DEVSProcessComponent >> scheduleDelay: aDelay [
	"What the delay scheduler does with a Delay that a process of this component waits on."

	| alarm |
	aDelay beingWaitedOn ifTrue: [ ^ self error: 'This Delay has already been scheduled.' ].
	aDelay instVarNamed: 'beingWaitedOn' put: true.
	alarm := self after: aDelay millisecondDelayDuration do: [
		processSimulation forgetDelay: aDelay.
		aDelay timingPrioritySignalExpired ].
	processSimulation registerDelay: aDelay alarm: alarm
]

{ #category : 'transport' }
DEVSProcessComponent >> send: aMessage [
	inTransition ifFalse: [
		processSimulation log: #outsideTransition component: self detail: 'sent ' , aMessage printString ].
	outbox addLast: aMessage
]

{ #category : 'processes' }
DEVSProcessComponent >> spawn: aBlock named: aString [
	"A process of this component. It is at its own priority above the controller of the simulation, so it runs - until it waits - as soon as it is started.
	Its unhandled errors are caught here: under a test runner the process monitor of the test is the first to see an error of a process that is forked while the test runs, and what it does with it - it keeps the process suspended - never gets to the UI manager that the hooks take over. Processes that this one forks are not wrapped; where there is no test runner their errors reach the UI manager and so the log."

	| component |
	component := self.
	^ [
		DEVSProcessContext value: component.
		[ aBlock value ]
			on: UnhandledError
			do: [ :unhandled | component reportUnhandledError: unhandled exception ] ]
		forkAt: processSimulation processPriority
		named: self name , ' ' , aString
]

{ #category : 'processes' }
DEVSProcessComponent >> start: aBlock [
	"The block runs as the first process of this component, at the start of the run, in model time 0."

	processSimulation isNew ifFalse: [ ^ self error: 'A component is started before the run.' ].
	pendingStart := aBlock
]

{ #category : 'modeling' }
DEVSProcessComponent >> timeAdvance [
	"Nothing to wait for while there is something to send or to start. Otherwise the earliest alarm, or never."

	(outbox notEmpty or: [ pendingStart notNil ]) ifTrue: [ ^ 0 ].
	alarms ifEmpty: [ ^ self infinityTime ].
	^ (alarms first time - self now) max: 0
]

{ #category : 'transport' }
DEVSProcessComponent >> unbind: aMailbox [
	mailboxes removeKey: aMailbox port ifAbsent: [  ]
]

{ #category : 'accessing' }
DEVSProcessComponent >> undeliveredCount [
	"Datagrams that arrived for a port nobody had bound."

	^ undeliveredCount
]
