Class {
	#name : 'SimWorld',
	#superclass : 'Object',
	#instVars : [
		'now',
		'queue',
		'seq',
		'components',
		'router',
		'trace',
		'epochMicros',
		'sleepers',
		'stopFlag'
	],
	#category : 'DEVS-Spike-Processes',
	#package : 'DEVS-Spike-Processes'
}

{ #category : 'spike' }
SimWorld >> addComponent: aName [
	| comp |
	comp := SimComponent new world: self name: aName address: (ByteArray with: 10 with: 0 with: 0 with: components size + 1).
	components at: aName put: comp.
	^ comp
]

{ #category : 'spike' }
SimWorld >> after: ms do: aBlock label: l [
	^ self at: now + ms do: aBlock label: l
]

{ #category : 'spike' }
SimWorld >> at: t do: aBlock label: l [
	| ev |
	seq := seq + 1.
	ev := SimEvent new time: (t max: now) seq: seq block: aBlock label: l world: self.
	queue add: ev.
	^ ev
]

{ #category : 'spike' }
SimWorld >> blockedReport [
	"Quiescence audit: every simulated process of this world, its priority and what it is suspended on. A priority at or below the controller (25) would starve; a process suspended on a plain Semaphore or Mutex with an empty event queue is a deadlock or a wakeup that only a real process could deliver."
	^ self simProcesses collect: [:p | {p name. p priority. p suspendingList class name. p priority <= 25} ]
]

{ #category : 'spike' }
SimWorld >> cancel: ev [
	ev cancel. queue remove: ev ifAbsent: [nil]
]

{ #category : 'spike' }
SimWorld >> componentForHost: host [
	"A host is an address ByteArray or a name."
	^ host isString
		ifTrue: [ components at: host ifAbsent: [ nil ] ]
		ifFalse: [ components values detect: [:x | x address = host asByteArray ] ifNone: [ nil ] ]
]

{ #category : 'spike' }
SimWorld >> componentNamed: aName ifAbsent: aBlock [
	^ components at: aName ifAbsent: aBlock
]

{ #category : 'spike' }
SimWorld >> componentWithAddress: addr [
	^ components values detect: [:x | x address = addr]
]

{ #category : 'spike' }
SimWorld >> epochMicros [ ^ epochMicros
]

{ #category : 'spike' }
SimWorld >> initialize [
	super initialize.
	now := 0. seq := 0. epochMicros := 1000000000000000.
	queue := SortedCollection sortBlock: [:a :b | a time < b time or: [a time = b time and: [a seq <= b seq]]].
	components := Dictionary new.
	trace := OrderedCollection new
]

{ #category : 'spike' }
SimWorld >> installHooks [
	SimDelayScheduler adoptInstance: Delay scheduler.
	SimNetworkingUtils adoptInstance: ZnNetworkingUtils default.
	SimUIManager adoptInstance: UIManager default.
	DateAndTime classPool at: #ClockProvider put: SimClock new
]

{ #category : 'spike' }
SimWorld >> log: aString [
	trace add: now printString, '  ', aString
]

{ #category : 'spike' }
SimWorld >> now [ ^ now
]

{ #category : 'spike' }
SimWorld >> processesOf: comp [
	^ self simProcesses select: [:p | (p psValueAt: SimContext soleInstance index) == comp ]
]

{ #category : 'spike' }
SimWorld >> router [ ^ router
]

{ #category : 'spike' }
SimWorld >> router: r [ router := r
]

{ #category : 'spike' }
SimWorld >> runUntil: limit while: aCondition [
	[ queue notEmpty and: [ queue first time <= limit and: [ aCondition value ] ] ] whileTrue: [
		| ev |
		ev := queue removeFirst.
		now := ev time.
		ev cancelled ifFalse: [ trace add: now printString, ' @', ev label asString. ev block value ] ].
	^ now
]

{ #category : 'spike' }
SimWorld >> runUntil: limit while: aCondition realTimeout: seconds [
	"Run the controller at a priority below all simulated processes; the caller waits (with a real-time safety net)."
	| done failure p |
	done := Semaphore new.
	p := [ [ self runUntil: limit while: aCondition ] on: Error do: [:e | failure := e. e return: nil ].
		done signal ] newProcess.
	p priority: 25. p name: 'sim controller'.
	p resume.
	(done waitTimeoutSeconds: seconds) ifTrue: [ p terminate. self error: 'controller did not finish in real time' ].
	failure ifNotNil: [:f | f signal].
	^ now
]

{ #category : 'spike' }
SimWorld >> send: aBlock from: srcAddr to: dstAddr label: l [
	"Transport one packet through the router policy: drop, or deliver aBlock after the latency."
	| msg lat |
	lat := 0.
	router ifNotNil: [
		msg := DEVSNetworkMessage new sourceAddress: srcAddr; destinationAddress: dstAddr; yourself.
		(router shouldDropMessage: msg) ifTrue: [ self log: 'drop ', l. ^ false ].
		lat := router latencyFor: msg ].
	self after: lat do: aBlock label: l.
	^ true
]

{ #category : 'spike' }
SimWorld >> shutdown [
	"Terminate every simulated process, then keep the controller running so their ensure blocks (which may sleep or close sockets in simulated time) can finish."
	self simProcesses do: [:p | [ p terminate ] forkAt: 26 named: 'sim terminator' ].
	^ self runUntil: now + 600000 while: [ self simProcesses notEmpty ] realTimeout: 10
]

{ #category : 'spike' }
SimWorld >> simProcesses [
	"Live processes carrying a component context of this world (audit; slow, uses allInstances)."
	^ Process allInstances select: [:p | p isTerminated not and: [ ((p psValueAt: SimContext soleInstance index) ifNotNil: [:comp | comp world == self ]) == true ]]
]

{ #category : 'spike' }
SimWorld >> sleepFor: ms [
	| sem |
	sem := Semaphore new.
	self after: ms do: [sem signal] label: #sleep.
	sem wait
]

{ #category : 'spike' }
SimWorld >> trace [ ^ trace
]

{ #category : 'spike' }
SimWorld >> uninstallHooks [
	DelaySemaphoreScheduler adoptInstance: Delay scheduler.
	ZnNetworkingUtils adoptInstance: ZnNetworkingUtils default.
	MorphicUIManager adoptInstance: UIManager default.
	DateAndTime classPool at: #ClockProvider put: Time
]

{ #category : 'spike' }
SimWorld >> waitOn: aSemaphore upTo: ms [
	"Wait on aSemaphore, but wake up after ms of simulated time at the latest. Callers re-check their condition in a loop."
	| ev |
	ev := self after: ms do: [aSemaphore signal] label: #timeout.
	aSemaphore wait.
	self cancel: ev
]
