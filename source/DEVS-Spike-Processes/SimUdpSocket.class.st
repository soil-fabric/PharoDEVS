Class {
	#name : 'SimUdpSocket',
	#superclass : 'Object',
	#instVars : [
		'component',
		'port',
		'queue',
		'sem',
		'open'
	],
	#category : 'DEVS-Spike-Processes',
	#package : 'DEVS-Spike-Processes'
}

{ #category : 'spike' }
SimUdpSocket >> closeAndDestroy [
	open := false. component unbindUdp: self. sem signal
]

{ #category : 'spike' }
SimUdpSocket >> closeAndDestroy: t [ self closeAndDestroy
]

{ #category : 'spike' }
SimUdpSocket >> component: comp [
	component := comp. queue := OrderedCollection new. sem := Semaphore new. open := true
]

{ #category : 'spike' }
SimUdpSocket >> dataAvailable [ ^ queue notEmpty
]

{ #category : 'spike' }
SimUdpSocket >> deliver: bytes from: addr port: p [
	open ifFalse: [ ^ self ].
	queue add: {bytes. addr. p}. sem signal
]

{ #category : 'spike' }
SimUdpSocket >> destroy [ self closeAndDestroy
]

{ #category : 'spike' }
SimUdpSocket >> isValid [ ^ open
]

{ #category : 'spike' }
SimUdpSocket >> port [ ^ port
]

{ #category : 'spike' }
SimUdpSocket >> receiveUDPDataInto: buffer [
	| d n |
	d := queue removeFirst.
	n := d first size min: buffer size.
	buffer replaceFrom: 1 to: n with: d first startingAt: 1.
	^ { n. d second. d third. false }
]

{ #category : 'spike' }
SimUdpSocket >> sendUDPData: data toHost: host port: p [
	| target bytes fromPort |
	bytes := data asByteArray. fromPort := port. target := component world componentForHost: host.
	target ifNil: [ ^ data size ].
	component world log: component name, ' udp ', bytes size printString, 'b -> ', target name, ':', p printString.
	component world send: [ target deliverUdp: bytes from: component address port: fromPort toPort: p ] from: component address to: target address label: #udp.
	^ data size
]

{ #category : 'spike' }
SimUdpSocket >> setPort: p [
	port := p. component bindUdp: self
]

{ #category : 'spike' }
SimUdpSocket >> waitForData [
	[ queue isEmpty ] whileTrue: [
		open ifFalse: [ ^ ConnectionClosed signal: 'socket destroyed (simulated)' ].
		sem wait ]
]

{ #category : 'spike' }
SimUdpSocket >> waitForDataFor: seconds [
	| deadline |
	deadline := component world now + (seconds * 1000).
	[ queue isEmpty ] whileTrue: [
		| remaining |
		open ifFalse: [ ^ ConnectionClosed signal: 'socket destroyed (simulated)' ].
		remaining := deadline - component world now.
		remaining <= 0 ifTrue: [ ^ ConnectionTimedOut signal: 'Data receive timed out (simulated)' ].
		component world waitOn: sem upTo: remaining ]
]
