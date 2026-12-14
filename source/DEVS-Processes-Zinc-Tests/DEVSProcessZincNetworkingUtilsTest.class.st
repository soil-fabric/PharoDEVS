"
ZnNetworkingUtils default for the length of a run: a copy of the original of a subclass, put in with default:, and put back only where it still is.
"
Class {
	#name : 'DEVSProcessZincNetworkingUtilsTest',
	#superclass : 'TestCase',
	#instVars : [
		'swap',
		'original'
	],
	#category : 'DEVS-Processes-Zinc-Tests',
	#package : 'DEVS-Processes-Zinc-Tests'
}

{ #category : 'running' }
DEVSProcessZincNetworkingUtilsTest >> setUp [
	super setUp.
	original := ZnNetworkingUtils default.
	swap := DEVSProcessZincHooks new swaps first
]

{ #category : 'running' }
DEVSProcessZincNetworkingUtilsTest >> tearDown [
	ZnNetworkingUtils default: original.
	super tearDown
]

{ #category : 'tests' }
DEVSProcessZincNetworkingUtilsTest >> testRestoreDoesNotPutTheOriginalOverAnotherDefault [
	| other |
	swap install.
	other := ZnNetworkingUtils new.
	ZnNetworkingUtils default: other.
	self should: [ swap restore ] raise: DEVSProcessSwapReplaced.
	self assert: ZnNetworkingUtils default == other
]

{ #category : 'tests' }
DEVSProcessZincNetworkingUtilsTest >> testTheClassSideAsksTheCopy [
	swap install.
	self assert: (ZnNetworkingUtils shouldProxyUrl: 'http://localhost/' asZnUrl) equals: (ZnNetworkingUtils default shouldProxyUrl: 'http://localhost/' asZnUrl).
	swap restore
]

{ #category : 'tests' }
DEVSProcessZincNetworkingUtilsTest >> testTheCopyHasTheStateOfTheOriginalAndTheOriginalIsLeftAlone [
	| copy |
	swap install.
	copy := ZnNetworkingUtils default.
	self deny: copy == original.
	self assert: copy class equals: DEVSProcessZincNetworkingUtils.
	self assert: original class equals: ZnNetworkingUtils.
	self assert: copy socketStreamClass equals: original socketStreamClass.
	self assert: copy secureSocketStreamClass equals: original secureSocketStreamClass.
	"What is set during the run is set on the copy."
	copy socketStreamClass: Object.
	self deny: original socketStreamClass == Object.
	swap restore.
	self assert: ZnNetworkingUtils default == original
]

{ #category : 'tests' }
DEVSProcessZincNetworkingUtilsTest >> testTheSelfSendsOfTheOriginalReachTheCopy [
	"socketStreamToUrl: asks streamClassForScheme: of itself: a wrapper would not see that; the copy does, and refuses TLS for a process of a component."

	| simulation answer |
	simulation := DEVSProcessSimulation seed: 1.
	(simulation addComponentNamed: 'a' address: '10.0.0.1') start: [
		answer := [ ZnNetworkingUtils socketStreamToUrl: 'https://10.0.0.2/' asZnUrl ] on: DEVSProcessTLSNotSimulated do: [ :e | e class ] ].
	simulation runTo: 10.
	self assert: answer equals: DEVSProcessTLSNotSimulated
]
