"
Everything a simulation changes in the image, in one place, for the length of one run.

Three singletons are put into a subclass of their class: the delay scheduler (Delay, and with it every Semaphore timeout), the UI manager (where an unhandled error of a simulated process goes to the log of the run, not to a debugger) and the shared random generator (what #atRandom draws from). Nine methods are swapped in their method table: the two clocks of Time - which is what DateAndTime now reads, too -, the clock-based seed of Random (every Random new), Socket class>>newUDP, which in a component answers a simulated UDP socket on the mailboxes of the component, Socket class>>newTCP and newTCP:, which answer a simulated TCP socket (newTCP: is swapped only where the image has it: Pharo 12 does not, and that swap is declared optional), and the three ways of NetNameResolver class to look up a name or an address, which a component answers from the names and addresses of the components of the run instead of from the network; outside a component each of them is the real one. What depends on more than the image has - Zinc - is added by subclasses of DEVSProcessHooksExtension, and installed and restored here like the rest. All of them look at the component the running process belongs to and do the ordinary thing for a process that belongs to none.

It is not a package extension on purpose: a method that the package overwrote would be overwritten in every image that loads PharoDEVS, not only during a run. Install and restore leave the classes of the singletons and the method tables of Time class, Random and Socket class as they were.
"
Class {
	#name : 'DEVSProcessHooks',
	#superclass : 'Object',
	#instVars : [
		'swaps',
		'installed'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'sources' }
DEVSProcessHooks class >> delaySchedulerOverrides [
	^ Dictionary new
		at: #schedule: put: 'schedule: aDelay
	^ DEVSProcessContext value
		ifNil: [ super schedule: aDelay ]
		ifNotNil: [ :component | component scheduleDelay: aDelay ]';
		at: #unschedule: put: 'unschedule: aDelay
	^ (DEVSProcessSimulation current notNil and: [ DEVSProcessSimulation current unscheduleDelay: aDelay ])
		ifFalse: [ super unschedule: aDelay ]';
		yourself
]

{ #category : 'sources' }
DEVSProcessHooks class >> sharedRandomOverrides [
	^ Dictionary new
		at: #next put: 'next
	^ DEVSProcessContext value
		ifNil: [ super next ]
		ifNotNil: [ :component | component generator next ]';
		at: #next:into: put: 'next: anInteger into: anArray
	^ DEVSProcessContext value
		ifNil: [ super next: anInteger into: anArray ]
		ifNotNil: [ :component | component generator next: anInteger into: anArray ]';
		at: #nextInteger: put: 'nextInteger: anInteger
	^ DEVSProcessContext value
		ifNil: [ super nextInteger: anInteger ]
		ifNotNil: [ :component | component generator nextInteger: anInteger ]';
		yourself
]

{ #category : 'sources' }
DEVSProcessHooks class >> uiManagerOverrides [
	^ Dictionary new
		at: #handleError: put: 'handleError: anError
	^ DEVSProcessContext value
		ifNil: [ super handleError: anError ]
		ifNotNil: [ :component | component reportUnhandledError: anError ]';
		at: #handleError:log: put: 'handleError: anError log: aBoolean
	^ DEVSProcessContext value
		ifNil: [ super handleError: anError log: aBoolean ]
		ifNotNil: [ :component | component reportUnhandledError: anError ]';
		yourself
]

{ #category : 'initialization' }
DEVSProcessHooks >> initialize [
	super initialize.
	installed := OrderedCollection new.
	swaps := {
		DEVSProcessClassSwap on: Delay scheduler overrides: self class delaySchedulerOverrides.
		DEVSProcessClassSwap on: UIManager default overrides: self class uiManagerOverrides.
		DEVSProcessClassSwap on: SharedRandom globalGenerator overrides: self class sharedRandomOverrides.
		DEVSProcessMethodSwap
			in: Time class
			selector: #microsecondClockValue
			source: 'microsecondClockValue
	^ DEVSProcessContext value
		ifNil: [ self {original} ]
		ifNotNil: [ :component | component nowMicroseconds ]'.
		DEVSProcessMethodSwap
			in: Time class
			selector: #millisecondClockValue
			source: 'millisecondClockValue
	^ DEVSProcessContext value
		ifNil: [ self {original} ]
		ifNotNil: [ :component | component now ]'.
		DEVSProcessMethodSwap
			in: Random
			selector: #useClockBasedSeed
			source: 'useClockBasedSeed
	^ DEVSProcessContext value
		ifNil: [ self {original} ]
		ifNotNil: [ :component | self seed: component nextSeed ]'.
		DEVSProcessMethodSwap
			in: Socket class
			selector: #newUDP
			source: 'newUDP
	^ DEVSProcessContext value
		ifNil: [ self {original} ]
		ifNotNil: [ :component | DEVSProcessUDPSocket component: component ]'.
		DEVSProcessMethodSwap
			in: Socket class
			selector: #newTCP
			source: 'newTCP
	^ DEVSProcessContext value
		ifNil: [ self {original} ]
		ifNotNil: [ :component | DEVSProcessTCPSocket component: component ]'.
		DEVSProcessMethodSwap
			optionalIn: Socket class
			selector: #newTCP:
			source: 'newTCP: addressFamily
	^ DEVSProcessContext value
		ifNil: [ self {original} addressFamily ]
		ifNotNil: [ :component | DEVSProcessTCPSocket component: component ]'.
		DEVSProcessMethodSwap
			in: NetNameResolver class
			selector: #addressForName:timeout:
			source: 'addressForName: hostName timeout: seconds
	^ DEVSProcessContext value
		ifNil: [ self perform: #{original} with: hostName with: seconds ]
		ifNotNil: [ :component | component resolveHost: hostName ]'.
		DEVSProcessMethodSwap
			in: NetNameResolver class
			selector: #addressForName:
			source: 'addressForName: hostName
	^ DEVSProcessContext value
		ifNil: [ self perform: #{original} with: hostName ]
		ifNotNil: [ :component | component resolveHost: hostName ]'.
		DEVSProcessMethodSwap
			in: NetNameResolver class
			selector: #nameForAddress:timeout:
			source: 'nameForAddress: anAddress timeout: seconds
	^ DEVSProcessContext value
		ifNil: [ self perform: #{original} with: anAddress with: seconds ]
		ifNotNil: [ :component | component nameOfAddress: anAddress ]' } , DEVSProcessHooksExtension allSwaps
]

{ #category : 'operations' }
DEVSProcessHooks >> install [
	"All or nothing: if one of them fails, those already in place are taken out again."

	[ swaps do: [ :swap |
		swap install.
		installed add: swap ] ]
		ifCurtailed: [ self restore ]
]

{ #category : 'testing' }
DEVSProcessHooks >> isInstalled [
	^ installed notEmpty
]

{ #category : 'operations' }
DEVSProcessHooks >> restore [
	"In the opposite order, and each one even if another fails to; the first failure is signaled when all are done."

	| failure |
	installed reverseDo: [ :swap |
		[ swap restore ] on: Error do: [ :error | failure ifNil: [ failure := error ]. error return ] ].
	installed removeAll.
	failure ifNotNil: [ failure signal ]
]
