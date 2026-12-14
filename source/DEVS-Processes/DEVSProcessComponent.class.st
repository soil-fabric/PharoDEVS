"
One simulated machine: real Pharo processes that run only inside the transitions of this component. A datagram that arrives (external transition) or an alarm that falls due (internal transition) wakes processes, and the transition returns when all of them wait again. Time does not pass meanwhile, so what the processes do at that moment of model time is one atomic step of the model.

What they send is collected and handed to the router one datagram per step, with a time advance of zero while there is more to send. Otherwise the component sleeps until its earliest alarm, or for ever.

Everything that blocks a process of a component has to be one of the simulated primitives: a Delay, a Semaphore with or without timeout, a mailbox. A process that something outside the simulation wakes up, or that waits on a file or a real socket, is not seen. A process that wakes without a transition of its own is reported in the log of the run.

I am a host of the network of my simulation: my address names me for the router, #in carries datagrams in and #out carries them out. What happens to me from outside - a crash, a stop, a start with a new block - reaches me at #control, from the scenario of the run, so that it too happens in a transition of mine.

A crash is a power cut: the processes are gone where they stood, no ensure block runs, nothing that was queued to be sent leaves, and what the block built is lost with the processes - the state of a component is what its block builds. A stop is orderly: the processes are terminated, their ensure blocks run, and they may wait and send while they do, in model time. A datagram that arrives at a component that is down is dropped and counted.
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
		'state',
		'undeliveredCount',
		'droppedWhileDownCount',
		'ephemeralPort',
		'tcp',
		'errorHandler'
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

{ #category : 'private' }
DEVSProcessComponent >> assertInTransition [
	inTransition ifFalse: [
		self error: 'A component is crashed, stopped and started by an event of the model: see DEVSProcessSimulation>>at:crash: and its siblings.' ]
]

{ #category : 'transport' }
DEVSProcessComponent >> bind: anInteger [
	"Open a mailbox on that port. Datagrams for a port nobody has bound are dropped and counted."

	mailboxes at: anInteger ifPresent: [ :box | ^ self error: 'port ' , anInteger asString , ' is already bound' ].
	^ mailboxes at: anInteger put: (DEVSProcessMailbox component: self port: anInteger)
]

{ #category : 'transport' }
DEVSProcessComponent >> bindEphemeral [
	"A mailbox on a port of the component's own choosing, for whoever sends without having bound one: an answer has to find its way back. The ports count up from 49152 and are not given out twice, so a late answer to a closed socket does not reach the next one."

	| port |
	[ port := self nextEphemeralPort.
	mailboxes includesKey: port ] whileTrue.
	^ self bind: port
]

{ #category : 'alarms' }
DEVSProcessComponent >> cancelAlarm: anAlarm [
	alarms remove: anAlarm ifAbsent: [  ]
]

{ #category : 'control' }
DEVSProcessComponent >> crash [
	"A power cut. Applied by the scenario, in a transition of this component."

	self assertInTransition.
	state := #crashed.
	processSimulation log: #crash component: self detail: ''.
	self livingProcesses do: [ :each | self kill: each ].
	processSimulation cancelDelaysOf: self.
	alarms removeAll.
	outbox removeAll.
	pendingStart := nil.
	mailboxes values do: [ :box | box close ].
	tcp dropAll
]

{ #category : 'accessing' }
DEVSProcessComponent >> droppedWhileDownCount [
	"Datagrams that arrived while this component was crashed or stopped."

	^ droppedWhileDownCount
]

{ #category : 'alarms' }
DEVSProcessComponent >> earliestAlarm [
	^ alarms ifEmpty: [ nil ] ifNotEmpty: [ alarms first ]
]

{ #category : 'accessing' }
DEVSProcessComponent >> errorHandler [
	"What the processes of this component ask for an unhandled error, warning or notification: Process>>errorHandler."

	^ errorHandler ifNil: [ errorHandler := DEVSProcessErrorHandler component: self ]
]

{ #category : 'modeling' }
DEVSProcessComponent >> externalTransition [
	(self peekFrom: #control) ifNotNil: [ :command |
		^ self inTransitionDo: [ command applyTo: self ] ].
	(self peekFrom: #in) ifNotNil: [ :message |
		self inTransitionDo: [ self receive: message ] ]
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
	self addInputPortNamed: #control.
	self addOutputPortNamed: #out.
	state := #new.
	droppedWhileDownCount := 0.
	ephemeralPort := 49152.
	alarms := SortedCollection sortBlock: [ :a :b | a isBefore: b ].
	outbox := OrderedCollection new.
	mailboxes := Dictionary new.
	inTransition := false.
	undeliveredCount := 0.
	tcp := DEVSProcessTCPStack component: self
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
			self restart: block ].
		self fireDueAlarms ]
]

{ #category : 'testing' }
DEVSProcessComponent >> isDown [
	^ state == #crashed or: [ state == #stopped ]
]

{ #category : 'testing' }
DEVSProcessComponent >> isRunning [
	^ state == #running
]

{ #category : 'private' }
DEVSProcessComponent >> kill: aProcess [
	"As a power cut would: the process is not unwound, so no ensure block of it runs."

	aProcess suspend.
	aProcess suspendedContext: nil
]

{ #category : 'processes' }
DEVSProcessComponent >> livingProcesses [
	^ processSimulation livingProcessesOf: self
]

{ #category : 'accessing' }
DEVSProcessComponent >> mailboxOn: anInteger [
	^ mailboxes at: anInteger ifAbsent: [ nil ]
]

{ #category : 'transport' }
DEVSProcessComponent >> nameOfAddress: anAddress [
	"The name of the component that has this address (a SocketAddress, bytes or a string), or nil."

	^ processSimulation nameOfHostAt: (NetNameResolver stringFromAddress: anAddress)
]

{ #category : 'transport' }
DEVSProcessComponent >> nextEphemeralPort [
	"The next port of the component's own choosing, from 49152 on, for UDP and TCP alike. A port is not given out twice."

	ephemeralPort := ephemeralPort + 1.
	^ ephemeralPort - 1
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
	mailboxes values do: [ :box | box closeQuietly ].
	tcp releaseQuietly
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
	(aMessage payload isKindOf: DEVSProcessTCPSegment) ifTrue: [ ^ self receiveSegment: aMessage ].
	self isDown ifTrue: [
		droppedWhileDownCount := droppedWhileDownCount + 1.
		^ self ].
	(mailboxes at: aMessage destinationPort ifAbsent: [ nil ])
		ifNil: [
			undeliveredCount := undeliveredCount + 1.
			processSimulation log: #undelivered component: self detail: aMessage printString ]
		ifNotNil: [ :box | box deliver: aMessage ]
]

{ #category : 'transport' }
DEVSProcessComponent >> receiveSegment: aMessage [
	"A segment of a TCP connection: a crashed component does not hear it, a stopped one only for the connections it was closing."

	state == #crashed ifTrue: [
		droppedWhileDownCount := droppedWhileDownCount + 1.
		^ self ].
	(tcp receive: aMessage stopped: state == #stopped) ifFalse: [ droppedWhileDownCount := droppedWhileDownCount + 1 ]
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

{ #category : 'processes' }
DEVSProcessComponent >> reportWarning: aWarning [
	"A process of this component signaled a warning nobody handled. It is written to the log of the run, and goes on."

	processSimulation
		log: #warning
		component: self
		detail: aWarning class name , ': ' , aWarning messageText asString
]

{ #category : 'transport' }
DEVSProcessComponent >> resolveHost: aString [
	"What a name means to a process of this component, without a look at the network: a SocketAddress for the address of a component, nil for a name nobody has. See DEVSProcessSimulation>>addressOfHost:seenFrom:."

	^ (processSimulation addressOfHost: aString seenFrom: self) ifNotNil: [ :string |
		[ SocketAddress fromDottedString: string ] on: Error do: [ :error | error return: string ] ]
]

{ #category : 'control' }
DEVSProcessComponent >> restart: aBlock [
	"Start the component, again or for the first time, with a block that builds what the component has: its state is whatever the block makes."

	self assertInTransition.
	state == #running ifTrue: [
		^ processSimulation log: #restartIgnored component: self detail: 'it is running' ].
	state := #running.
	processSimulation log: #start component: self detail: ''.
	mailboxes values do: [ :box | box close ].
	tcp dropAll.
	self spawn: aBlock named: 'main'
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
	Its error handler is the one of this component, and so is that of every process it forks (see DEVSProcessContext>>installValue:intoForked:from:); an unhandled error, warning or notification reaches it by Process>>handleError: and the like.
	Besides that, an unhandled exception is caught here and given to that same handler: under a test runner the process monitor of the test is the first to see an error of a process that is forked while the test runs, and what it does with it - it keeps the process suspended - never gets to the error handler of the process. Processes that this one forks are not wrapped: under a test runner their errors are the monitor's, where there is none they reach the error handler and so the log."

	| component |
	component := self.
	^ [
		DEVSProcessContext value: component.
		Processor activeProcess errorHandler: component errorHandler.
		[ aBlock value ]
			on: UnhandledError
			do: [ :unhandled | unhandled exception unhandledErrorAction ] ]
		forkAt: processSimulation processPriority
		named: self name , ' ' , aString
]

{ #category : 'processes' }
DEVSProcessComponent >> start: aBlock [
	"The block runs as the first process of this component, at the start of the run, in model time 0."

	processSimulation isNew ifFalse: [ ^ self error: 'A component is started before the run.' ].
	pendingStart := aBlock
]

{ #category : 'control' }
DEVSProcessComponent >> stop [
	"An orderly stop. Applied by the scenario, in a transition of this component. The processes are terminated, so their ensure blocks run, in model time, and may wait and send."

	self assertInTransition.
	state := #stopped.
	processSimulation log: #stop component: self detail: ''.
	pendingStart := nil.
	self livingProcesses do: [ :each | processSimulation terminateAsync: each ].
	tcp closeAll
]

{ #category : 'accessing' }
DEVSProcessComponent >> tcp [
	"The TCP connections and listeners of this component."

	^ tcp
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

{ #category : 'time' }
DEVSProcessComponent >> utcMicroseconds [
	"What Time primUTCMicrosecondsClock answers to a process of this component, see DEVSProcessSimulation>>utcMicroseconds."

	^ processSimulation utcMicroseconds
]
