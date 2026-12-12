Class {
	#name : 'SimComponent',
	#superclass : 'Object',
	#instVars : [
		'world',
		'name',
		'address',
		'listeners',
		'sockets',
		'nextPort',
		'crashed',
		'udpSockets'
	],
	#category : 'DEVS-Spike-Processes',
	#package : 'DEVS-Spike-Processes'
}

{ #category : 'spike' }
SimComponent >> address [ ^ address
]

{ #category : 'spike' }
SimComponent >> bindUdp: s [
	udpSockets ifNil: [ udpSockets := Dictionary new ].
	udpSockets at: s port put: s
]

{ #category : 'spike' }
SimComponent >> connectTo: hostName port: port timeout: seconds [
	| server sock deadline |
	server := world componentNamed: hostName ifAbsent: [ ^ NameLookupFailure signalFor: hostName ].
	sock := SimSocket new component: self.
	sock beConnectingFrom: self nextEphemeralPort to: port.
	self registerSocket: sock.
	world log: name, ' syn -> ', hostName, ':', port printString.
	world send: [ server incomingFrom: sock toPort: port ] from: address to: server address label: #syn.
	deadline := world now + (seconds * 1000).
	sock waitConnectedUntil: deadline.
	^ sock
]

{ #category : 'spike' }
SimComponent >> crash [
	"Hard crash (kill -9): processes are frozen, no ensure: block runs; the OS closes the sockets, so peers see a reset."
	crashed := true.
	world log: name, ' CRASH'.
	self processes do: [:p | p suspend ].
	sockets copy do: [:s | s abort ].
	listeners removeAll.
	udpSockets ifNotNil: [ udpSockets removeAll ]
]

{ #category : 'spike' }
SimComponent >> crashed [ ^ crashed
]

{ #category : 'spike' }
SimComponent >> deliverUdp: bytes from: addr port: fromPort toPort: p [
	crashed ifTrue: [ ^ self ].
	udpSockets ifNil: [ ^ self ].
	(udpSockets at: p ifAbsent: [ nil ]) ifNotNil: [:s | s deliver: bytes from: addr port: fromPort ]
]

{ #category : 'spike' }
SimComponent >> incomingFrom: clientSock toPort: port [
	| listener serverSock |
	crashed ifTrue: [ ^ self ].
	listener := listeners at: port ifAbsent: [ nil ].
	listener ifNil: [
		world log: name, ' rst (no listener) :', port printString.
		world send: [ clientSock refused ] from: address to: clientSock component address label: #rst.
		^ self ].
	serverSock := SimSocket new component: self.
	serverSock beAcceptedFor: clientSock localPort on: port peer: clientSock.
	self registerSocket: serverSock.
	listener enqueueAccepted: serverSock.
	world send: [ clientSock connectedTo: serverSock ] from: address to: clientSock component address label: #synack
]

{ #category : 'spike' }
SimComponent >> listenOn: port [
	| s |
	(listeners includesKey: port) ifTrue: [ ^ self error: 'address in use' ].
	s := SimSocket new component: self. s beListeningOn: port.
	listeners at: port put: s.
	self registerSocket: s.
	^ s
]

{ #category : 'spike' }
SimComponent >> name [ ^ name
]

{ #category : 'spike' }
SimComponent >> newUdpSocket [ ^ SimUdpSocket new component: self
]

{ #category : 'spike' }
SimComponent >> nextEphemeralPort [
	nextPort := nextPort + 1. ^ nextPort
]

{ #category : 'spike' }
SimComponent >> printOn: aStream [ aStream << 'SimComponent(' << name << ')'
]

{ #category : 'spike' }
SimComponent >> processes [ ^ world processesOf: self
]

{ #category : 'spike' }
SimComponent >> registerSocket: s [ sockets add: s. ^ s
]

{ #category : 'spike' }
SimComponent >> removeListener: s [ listeners keysAndValuesDo: [:k :v | v == s ifTrue: [ listeners removeKey: k. ^ self ] ]
]

{ #category : 'spike' }
SimComponent >> spawn: aBlock named: aName [
	"Start a simulated process of this component at priority 50. All processes it forks inherit the component."
	| comp |
	comp := self.
	^ [ SimContext value: comp.
		[ aBlock value ] on: Error do: [:e | world log: name, ' process ', aName, ' died: ', e class name, ' ', e messageText printString. e return: nil ] ]
			forkAt: 50 named: name, ' ', aName
]

{ #category : 'spike' }
SimComponent >> stop [
	"Orderly stop: processes are terminated, so their ensure: blocks run (in simulated time) and close the sockets."
	crashed := true.
	world log: name, ' STOP'.
	self processes do: [:p | [ p terminate ] forkAt: 26 named: 'sim terminator' ]
]

{ #category : 'spike' }
SimComponent >> unbindUdp: s [
	udpSockets ifNotNil: [ udpSockets keysAndValuesDo: [:k :v | v == s ifTrue: [ udpSockets removeKey: k. ^ self ] ] ]
]

{ #category : 'spike' }
SimComponent >> world [ ^ world
]

{ #category : 'spike' }
SimComponent >> world: w name: n address: a [
	world := w. name := n. address := a. listeners := Dictionary new. sockets := OrderedCollection new. nextPort := 49151. crashed := false
]
