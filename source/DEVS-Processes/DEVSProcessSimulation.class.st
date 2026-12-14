"
A simulation of components that run real Pharo processes, under model time. One millisecond of the real code - a Delay of 250, a Semaphore timeout of 1000 - is one tick of the model. The same seed gives the same run.

The model is a DEVSNetwork of DEVSProcessComponents with a DEVSTimedNetworkRouter between them, driven by the ordinary DEVSRootSolver. The solver runs in a controller process of priority 25 and the processes of the components run above it, at 30 or more. So the solver is only scheduled when every process waits - which is exactly when the model's next event may happen - and the test that calls #runTo: waits for the controller in real time, with a deadline.

Time, randomness and unhandled errors reach the processes through hooks that are installed in the image for the length of the run, and only for that, by DEVSProcessHooks. There can be one simulation at a time in an image. A run ends - normally, by an error in the model, or at the deadline - by taking the processes of the components down while the hooks and the clock are still there, so that what they do when they end happens in model time and nothing of the simulation is waited on after it is gone; only then do the hooks go. The run is then over: a simulation runs once.
"
Class {
	#name : 'DEVSProcessSimulation',
	#superclass : 'Object',
	#instVars : [
		'seed',
		'epochMicroseconds',
		'network',
		'devsSimulation',
		'components',
		'log',
		'delays',
		'sequence',
		'realTimeout',
		'teardownTimeout',
		'state',
		'finishedAt',
		'teardownTime',
		'hooks',
		'terminating',
		'scenario',
		'leakedProcesses'
	],
	#classVars : [
		'Current'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'accessing' }
DEVSProcessSimulation class >> current [
	"The simulation that has its hooks in the image right now, if any."

	^ Current
]

{ #category : 'recovery' }
DEVSProcessSimulation class >> releaseHooks [
	"For an image whose run was cut short by something that no ensure block survives: put the hooks out."

	Current ifNotNil: [ :simulation | simulation uninstallHooks ]
]

{ #category : 'instance creation' }
DEVSProcessSimulation class >> seed: anInteger [
	^ self new
		seed: anInteger;
		yourself
]

{ #category : 'scenario' }
DEVSProcessSimulation >> addCommand: aSelector for: aComponentName at: aTime block: aBlock [
	state == #new ifFalse: [ ^ self error: 'The scenario is given before the run.' ].
	components at: aComponentName ifAbsent: [ ^ self error: 'There is no component ' , aComponentName printString ].
	self scenario add: (DEVSProcessCommand new
		time: aTime;
		selector: aSelector;
		targetName: aComponentName;
		block: aBlock;
		yourself)
]

{ #category : 'components' }
DEVSProcessSimulation >> addComponentNamed: aString address: anAddress [
	"A machine of the simulation. Its address is what the router knows it by."

	| component |
	state == #new ifFalse: [ ^ self error: 'Components are added before the run.' ].
	(#(#router #scenario) includes: aString asSymbol) ifTrue: [ ^ self error: aString , ' is not a name for a component.' ].
	components at: aString ifPresent: [ :each | ^ self error: 'There is a component ' , aString , ' already.' ].
	components do: [ :each |
		each address = anAddress ifTrue: [ ^ self error: 'There is a component at ' , anAddress asString , ' already.' ] ].
	component := DEVSProcessComponent new
		name: aString;
		address: anAddress;
		processSimulation: self;
		generator: (Random seed: (self seedFor: aString));
		yourself.
	network addHost: component.
	^ components at: aString put: component
]

{ #category : 'components' }
DEVSProcessSimulation >> addressOfHost: aString seenFrom: aComponent [
	"What a host name means in this run, which has no name service: localhost is the component asking, the name of a component is its address, an address is itself (even where nobody is - the router drops what is sent there). Anything else is nil. Case does not matter in a name."

	| name |
	name := aString asString.
	name asLowercase = 'localhost' ifTrue: [ ^ aComponent address ].
	components do: [ :each | each name asLowercase = name asLowercase ifTrue: [ ^ each address ] ].
	components do: [ :each | each address = name ifTrue: [ ^ name ] ].
	^ (self isDottedQuad: name) ifTrue: [ name ] ifFalse: [ nil ]
]

{ #category : 'scenario' }
DEVSProcessSimulation >> at: aTime crash: aComponentName [
	"At that model time the component crashes: its processes are gone, no ensure block runs."

	self addCommand: #crash for: aComponentName at: aTime block: nil
]

{ #category : 'scenario' }
DEVSProcessSimulation >> at: aTime do: aBlock [
	"At that model time aBlock is evaluated, with the simulation, in the controller process: to heal a partition, or to read a state."

	self scenario add: (DEVSProcessCommand new
		time: aTime;
		selector: #do;
		block: aBlock;
		yourself)
]

{ #category : 'scenario' }
DEVSProcessSimulation >> at: aTime restart: aComponentName with: aBlock [
	"At that model time the component starts, again or for the first time, with a new block: its processes are those the block starts, and what it builds is the state of the component."

	self addCommand: #restart: for: aComponentName at: aTime block: aBlock
]

{ #category : 'scenario' }
DEVSProcessSimulation >> at: aTime stop: aComponentName [
	"At that model time the component stops orderly: its processes are terminated and their ensure blocks run, in model time."

	self addCommand: #stop for: aComponentName at: aTime block: nil
]

{ #category : 'delays' }
DEVSProcessSimulation >> cancelDelaysOf: aComponent [
	"The processes of a component are gone: the delays they waited on do not fire."

	(delays keys select: [ :each | (delays at: each) component == aComponent ])
		do: [ :each | delays removeKey: each ]
]

{ #category : 'accessing' }
DEVSProcessSimulation >> componentNamed: aString [
	^ components at: aString
]

{ #category : 'accessing' }
DEVSProcessSimulation >> components [
	^ components values
]

{ #category : 'running' }
DEVSProcessSimulation >> controlDo: aBlock within: seconds [
	"Run aBlock in a controller process, below every process of the components, and wait for it in real time. Answers nil when it finished, the error that ended it, or #timeout."

	| done failure controller |
	done := Semaphore new.
	controller := [
		[ aBlock value ] on: Error do: [ :error |
			failure := error.
			error return ].
		done signal ] newProcess.
	controller
		priority: self controllerPriority;
		name: 'devs processes controller'.
	controller resume.
	(done waitTimeoutSeconds: seconds) ifTrue: [
		controller terminate.
		^ #timeout ].
	"The controller has said it is done; it still has to end, and it is below the caller."
	[ controller isTerminated ] whileFalse: [ (Delay forMilliseconds: 1) wait ].
	^ failure
]

{ #category : 'accessing' }
DEVSProcessSimulation >> controllerPriority [
	^ 25
]

{ #category : 'accessing' }
DEVSProcessSimulation >> devsSimulation [
	"The DEVSSimulation underneath, for its event log and for subscribing to what the model does."

	^ devsSimulation
]

{ #category : 'accessing' }
DEVSProcessSimulation >> epochMicroseconds [
	"What the wall clock reads, in microseconds since the Unix epoch, when the model is at time 0."

	^ epochMicroseconds
]

{ #category : 'accessing' }
DEVSProcessSimulation >> epochMicroseconds: anInteger [
	epochMicroseconds := anInteger
]

{ #category : 'delays' }
DEVSProcessSimulation >> forgetDelay: aDelay [
	delays removeKey: aDelay ifAbsent: [ nil ]
]

{ #category : 'initialization' }
DEVSProcessSimulation >> initialize [
	super initialize.
	seed := 0.
	epochMicroseconds := 946684800000000.
	network := DEVSNetwork new
		name: #net;
		yourself.
	network router: DEVSTimedNetworkRouter new.
	devsSimulation := DEVSSimulation new
		model: network;
		coordinator: DEVSRootSolver new;
		yourself.
	components := OrderedDictionary new.
	log := OrderedCollection new.
	delays := IdentityDictionary new.
	sequence := 0.
	realTimeout := 30.
	teardownTimeout := 5.
	state := #new.
	terminating := IdentitySet new.
	leakedProcesses := #()
]

{ #category : 'hooks' }
DEVSProcessSimulation >> installHooks [
	Current ifNotNil: [
		^ DEVSProcessSimulationBusy signal: 'Another simulation of controlled processes is installed in this image.' ].
	hooks := DEVSProcessHooks new.
	hooks install.
	Current := self
]

{ #category : 'testing' }
DEVSProcessSimulation >> isDottedQuad: aString [
	| parts |
	parts := aString substrings: '.'.
	^ parts size = 4 and: [ parts allSatisfy: [ :each | each isAllDigits and: [ each asInteger < 256 ] ] ]
]

{ #category : 'testing' }
DEVSProcessSimulation >> isNew [
	^ state == #new
]

{ #category : 'testing' }
DEVSProcessSimulation >> isRunning [
	^ state == #running
]

{ #category : 'accessing' }
DEVSProcessSimulation >> leakedProcesses [
	"Processes of the components that could not be ended when the run was taken down. None, normally."

	^ leakedProcesses
]

{ #category : 'processes' }
DEVSProcessSimulation >> livingProcesses [
	"Every process that belongs to a component of this simulation."

	| index |
	index := DEVSProcessContext soleInstance index.
	^ Process allInstances select: [ :each |
		each isTerminated not and: [
			(each psValueAt: index)
				ifNil: [ false ]
				ifNotNil: [ :component | component processSimulation == self ] ] ]
]

{ #category : 'processes' }
DEVSProcessSimulation >> livingProcessesOf: aComponent [
	| index |
	index := DEVSProcessContext soleInstance index.
	^ Process allInstances select: [ :each |
		each isTerminated not and: [ (each psValueAt: index) == aComponent ] ]
]

{ #category : 'accessing' }
DEVSProcessSimulation >> log [
	"What happened in the run besides what the processes did themselves, as DEVSProcessLogEntry: unhandled errors, datagrams to a port nobody listened on."

	^ log
]

{ #category : 'logging' }
DEVSProcessSimulation >> log: aSymbol component: aComponent detail: aString [
	log add: (DEVSProcessLogEntry new
		time: self now;
		componentName: (aComponent ifNotNil: [ :each | each name ]);
		kind: aSymbol;
		detail: aString;
		yourself)
]

{ #category : 'components' }
DEVSProcessSimulation >> nameOfHostAt: anAddressString [
	"The name of the component with that address, or nil."

	components do: [ :each | each address = anAddressString ifTrue: [ ^ each name ] ].
	^ nil
]

{ #category : 'accessing' }
DEVSProcessSimulation >> network [
	^ network
]

{ #category : 'accessing' }
DEVSProcessSimulation >> nextSequence [
	^ sequence := sequence + 1
]

{ #category : 'time' }
DEVSProcessSimulation >> now [
	"Model time in milliseconds. While the run is taken down it goes on from where the run ended."

	^ teardownTime ifNil: [ devsSimulation coordinator time ]
]

{ #category : 'time' }
DEVSProcessSimulation >> nowMicroseconds [
	^ epochMicroseconds + (self now * 1000)
]

{ #category : 'accessing' }
DEVSProcessSimulation >> processPriority [
	"The priority of the processes of the components: above the controller, and below what a test runs at."

	^ Processor userBackgroundPriority
]

{ #category : 'accessing' }
DEVSProcessSimulation >> realTimeout [
	"How long, in real seconds, the run may take."

	^ realTimeout
]

{ #category : 'accessing' }
DEVSProcessSimulation >> realTimeout: seconds [
	realTimeout := seconds
]

{ #category : 'delays' }
DEVSProcessSimulation >> registerDelay: aDelay alarm: anAlarm [
	delays at: aDelay put: anAlarm
]

{ #category : 'accessing' }
DEVSProcessSimulation >> router [
	^ network router
]

{ #category : 'running' }
DEVSProcessSimulation >> runTo: endTime [
	"Run the model up to endTime milliseconds, and take everything down. Raises what ended the run early - an error in the model, or a DEVSProcessRunTimeout - after the simulation is down and the hooks are out. A simulation runs once."

	| solved tornDown |
	state == #new ifFalse: [ ^ self error: 'A simulation runs once.' ].
	self installHooks.
	[
		state := #running.
		solved := self controlDo: [
			self solveTo: endTime.
			finishedAt := endTime ] within: realTimeout.
		state := #tearingDown.
		tornDown := self controlDo: [ self terminateComponentProcesses ] within: teardownTimeout.
		leakedProcesses := self livingProcesses ]
		ensure: [
			state := #finished.
			self uninstallHooks ].
	solved == #timeout ifTrue: [
		^ DEVSProcessRunTimeout signal: 'The run did not end within ' , realTimeout printString , ' seconds of real time, at model time ' , finishedAt printString ].
	solved ifNotNil: [ ^ solved signal ].
	tornDown ifNotNil: [ ^ tornDown == #timeout
		ifTrue: [ DEVSProcessRunTimeout signal: 'The processes could not be ended in time.' ]
		ifFalse: [ tornDown signal ] ].
	leakedProcesses ifNotEmpty: [
		^ DEVSProcessRunTimeout signal: leakedProcesses size printString , ' processes were left over.' ]
]

{ #category : 'scenario' }
DEVSProcessSimulation >> scenario [
	state == #new ifFalse: [ ^ self error: 'The scenario is given before the run.' ].
	^ scenario ifNil: [
		scenario := DEVSProcessScenario new
			name: #scenario;
			processSimulation: self;
			yourself.
		network addComponent: scenario.
		scenario ]
]

{ #category : 'accessing' }
DEVSProcessSimulation >> seed [
	^ seed
]

{ #category : 'accessing' }
DEVSProcessSimulation >> seed: anInteger [
	seed := anInteger
]

{ #category : 'private' }
DEVSProcessSimulation >> seedFor: aString [
	"A seed for the generator of a component, from the seed of the run and the name of the component only - not from how many components there are, or in which order they were added."

	^ ((seed * 7919) + aString hash) \\ 2147483646 + 1
]

{ #category : 'processes' }
DEVSProcessSimulation >> settleAlarms [
	"Fire the earliest alarm of any component, and answer true; or false if there is none. This is how the run is taken down: it is not the solver that goes on, but what the ending processes wait for does."

	| next |
	components do: [ :each |
		each earliestAlarm ifNotNil: [ :alarm |
			(next isNil or: [ alarm isBefore: next ]) ifTrue: [ next := alarm ] ] ].
	next ifNil: [ ^ false ].
	teardownTime := teardownTime max: next time.
	next component fireAlarm: next.
	^ true
]

{ #category : 'running' }
DEVSProcessSimulation >> solveTo: endTime [
	"The solver, up to and including the events at endTime; it does not do the first one beyond it, as DEVSSimulation>>runTo: does."

	| solver |
	solver := devsSimulation coordinator.
	solver component: network.
	solver prepareToStart.
	[ network timeNext <= endTime ] whileTrue: [ solver simulationStep ].
	solver prepareToStop
]

{ #category : 'accessing' }
DEVSProcessSimulation >> teardownTimeout [
	"How long, in real seconds, taking down the processes may take."

	^ teardownTimeout
]

{ #category : 'accessing' }
DEVSProcessSimulation >> teardownTimeout: seconds [
	teardownTimeout := seconds
]

{ #category : 'processes' }
DEVSProcessSimulation >> terminateAsync: aProcess [
	"End a process, unwinding it, from a process of its own: #terminate waits until the unwinding is done, and what the process does while it unwinds may wait for the controller, which is the one that calls this."

	(terminating includes: aProcess) ifTrue: [ ^ self ].
	terminating add: aProcess.
	[ aProcess terminate ] forkAt: self processPriority named: 'devs terminator'
]

{ #category : 'processes' }
DEVSProcessSimulation >> terminateComponentProcesses [
	"The order is the point. The hooks are still in, so what the ending processes do - an ensure block that waits, a socket that closes - goes to the model's clock and nowhere else; the controller is still there to fire what they wait for; and each process is ended from a process of its own, because #terminate waits for the unwinding of the process, which may wait for this one."

	| deadline |
	teardownTime := finishedAt ifNil: [ devsSimulation coordinator time ].
	components do: [ :each | each prepareTeardown ].
	deadline := Time primUTCMicrosecondsClock + (teardownTimeout * 900000).
	[ self livingProcesses isEmpty ] whileFalse: [
		self terminateNewcomers.
		self settleAlarms ifFalse: [
			Time primUTCMicrosecondsClock > deadline ifTrue: [ ^ self ].
			(Delay forMilliseconds: 5) wait ] ]
]

{ #category : 'processes' }
DEVSProcessSimulation >> terminateNewcomers [
	self livingProcesses do: [ :each | self terminateAsync: each ]
]

{ #category : 'accessing' }
DEVSProcessSimulation >> unhandledErrors [
	^ log select: #isUnhandledError
]

{ #category : 'hooks' }
DEVSProcessSimulation >> uninstallHooks [
	[ hooks ifNotNil: [ :each | each restore ] ]
		ensure: [ Current == self ifTrue: [ Current := nil ] ]
]

{ #category : 'delays' }
DEVSProcessSimulation >> unscheduleDelay: aDelay [
	"A process stops waiting on a Delay. Answers true when that is no business of the image's scheduler: the Delay was one of the alarms here, or the process belongs to a component and so did not use the scheduler of the image at all."

	| alarm |
	alarm := delays removeKey: aDelay ifAbsent: [ nil ].
	alarm ifNotNil: [
		alarm component cancelAlarm: alarm.
		aDelay instVarNamed: 'beingWaitedOn' put: false.
		^ true ].
	^ DEVSProcessContext value notNil
]

{ #category : 'time' }
DEVSProcessSimulation >> utcMicroseconds [
	"What the clock of Pharo reads at this model time: microseconds since 1 January 1901 UTC, which is where Time primUTCMicrosecondsClock counts from, and what Time now, Time nowUTC, Time totalSeconds and DateAndTime now are made from. #epochMicroseconds counts from the Unix epoch, 2177452800 seconds later."

	^ self nowMicroseconds + (2177452800 * 1000000)
]

{ #category : 'accessing' }
DEVSProcessSimulation >> warnings [
	^ log select: #isWarning
]
