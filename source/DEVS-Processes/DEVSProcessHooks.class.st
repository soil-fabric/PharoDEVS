"
Everything a simulation changes in the image, in one place, for the length of one run.

Three things are put in place for a run, in three ways. The delay scheduler (Delay, and with it every Semaphore timeout) is replaced through its setter, Delay scheduler:, by a DEVSProcessDelayScheduler that wraps the real one; the same way, with ZnNetworkingUtils default:, the networking utils of Zinc are replaced - see DEVSProcessZincHooks. An unhandled error, warning or notification of a simulated process goes to the log of the run, not to a debugger, through the error handler that the component sets on its processes (DEVSProcessErrorHandler), so no hook is needed. One class swap is left: the shared random generator (what #atRandom draws from) is put into a subclass of its class, because it has no setter. Nine methods are swapped in their method table: the two clocks of Time - which is what DateAndTime now reads, too -, the clock-based seed of Random (every Random new), Socket class>>newUDP, which in a component answers a simulated UDP socket on the mailboxes of the component, Socket class>>newTCP and newTCP:, which answer a simulated TCP socket, and the three ways of NetNameResolver class to look up a name or an address, which a component answers from the names and addresses of the components of the run instead of from the network; outside a component each of them is the real one. What depends on more than the image has - Zinc - is added by subclasses of DEVSProcessHooksExtension, and installed and restored here like the rest. All of them look at the component the running process belongs to and do the ordinary thing for a process that belongs to none.

It is not a package extension on purpose: a method that the package overwrote would be overwritten in every image that loads PharoDEVS, not only during a run. Install and restore leave the class of the shared random generator and what the setters held as they were, and the method tables of Time class, Random and Socket class with their methods as they were, plus one entry each that stays: the alias devsOriginal<Selector> of a swapped method, which is the very original (DEVSProcessMethodSwap says why it is not taken out); a setter's place is restored only if it still holds what the run put there.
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

{ #category : 'initialization' }
DEVSProcessHooks >> initialize [
	super initialize.
	installed := OrderedCollection new.
	swaps := {
		DEVSProcessSettingSwap
			on: Delay
			getter: #scheduler
			setter: #scheduler:
			replacingWith: [ :scheduler | DEVSProcessDelayScheduler wrapping: scheduler ]
			named: 'The delay scheduler'.
		DEVSProcessClassSwap on: SharedRandom globalGenerator overrides: self class sharedRandomOverrides.
		DEVSProcessMethodSwap
			in: Time class
			selector: #primUTCMicrosecondsClock
			source: 'primUTCMicrosecondsClock
	^ DEVSProcessContext value
		ifNil: [ self {original} ]
		ifNotNil: [ :component | component utcMicroseconds ]'.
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
			in: Socket class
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
