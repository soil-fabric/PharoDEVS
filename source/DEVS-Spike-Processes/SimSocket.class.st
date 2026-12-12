Class {
	#name : 'SimSocket',
	#superclass : 'Object',
	#instVars : [
		'component',
		'peer',
		'inbuf',
		'dataSem',
		'state',
		'otherEndClosed',
		'reset',
		'localPort',
		'remotePort',
		'acceptQueue',
		'acceptSem',
		'remoteComponent',
		'finSent'
	],
	#category : 'DEVS-Spike-Processes',
	#package : 'DEVS-Spike-Processes'
}

{ #category : 'spike' }
SimSocket >> abort [
	"Component crash: drop everything, tell the peer with a reset."
	state == #connected ifTrue: [ self sendFin: true ].
	self destroy
]

{ #category : 'spike' }
SimSocket >> address [ ^ component address
]

{ #category : 'spike' }
SimSocket >> beAcceptedFor: rp on: lp peer: aPeer [
	localPort := lp. remotePort := rp. peer := aPeer. remoteComponent := aPeer component. state := #connected
]

{ #category : 'spike' }
SimSocket >> beConnectingFrom: lp to: rp [ localPort := lp. remotePort := rp. state := #connecting
]

{ #category : 'spike' }
SimSocket >> beListeningOn: p [ localPort := p. state := #listening
]

{ #category : 'spike' }
SimSocket >> close [
	state == #connected ifTrue: [ self sendFin: false ]
]

{ #category : 'spike' }
SimSocket >> closeAndDestroy [ self closeAndDestroy: 0
]

{ #category : 'spike' }
SimSocket >> closeAndDestroy: t [
	self close. self destroy
]

{ #category : 'spike' }
SimSocket >> component [ ^ component
]

{ #category : 'spike' }
SimSocket >> component: comp [
	component := comp. inbuf := ByteArray new. dataSem := Semaphore new. acceptSem := Semaphore new.
	acceptQueue := OrderedCollection new. otherEndClosed := false. reset := false. finSent := false. state := #new
]

{ #category : 'spike' }
SimSocket >> connectedTo: serverSock [
	state == #connecting ifFalse: [ ^ self ].
	peer := serverSock. remoteComponent := serverSock component. state := #connected. dataSem signal
]

{ #category : 'spike' }
SimSocket >> dataAvailable [ ^ inbuf notEmpty
]

{ #category : 'spike' }
SimSocket >> destroy [
	| wasConnected |
	state == #destroyed ifTrue: [ ^ self ].
	wasConnected := state == #connected.
	state == #listening ifTrue: [ component removeListener: self ].
	state := #destroyed.
	wasConnected ifTrue: [ self sendFin: false ].
	dataSem signal. acceptSem signal
]

{ #category : 'spike' }
SimSocket >> enqueueAccepted: s [ acceptQueue add: s. acceptSem signal
]

{ #category : 'spike' }
SimSocket >> isConnected [ ^ state == #connected and: [ otherEndClosed not ]
]

{ #category : 'spike' }
SimSocket >> isOtherEndClosed [ ^ otherEndClosed
]

{ #category : 'spike' }
SimSocket >> isValid [ ^ state ~~ #destroyed and: [ state ~~ #new ]
]

{ #category : 'spike' }
SimSocket >> localAddress [ ^ component address
]

{ #category : 'spike' }
SimSocket >> localPort [ ^ localPort
]

{ #category : 'spike' }
SimSocket >> peerClosed: isReset [
	state == #connected ifFalse: [ ^ self ].
	otherEndClosed := true. reset := isReset. dataSem signal
]

{ #category : 'spike' }
SimSocket >> port [ ^ localPort
]

{ #category : 'spike' }
SimSocket >> primSocket: handle receiveDataInto: buffer startingAt: start count: n [
	"Non-blocking read of what has arrived, like the VM primitive."
	^ self receiveSomeDataInto: buffer startingAt: start
]

{ #category : 'spike' }
SimSocket >> printOn: aStream [
	aStream << 'SimSocket(' << component name << ':' << localPort printString << ' ' << state << ')'
]

{ #category : 'spike' }
SimSocket >> receiveAvailableDataInto: buffer startingAt: start [
	| pos |
	pos := start.
	[ self dataAvailable and: [ pos - 1 < buffer size ] ] whileTrue: [ pos := pos + (self receiveSomeDataInto: buffer startingAt: pos) ].
	^ pos - start
]

{ #category : 'spike' }
SimSocket >> receiveBytes: bytes [
	state == #connected ifFalse: [ ^ self ].
	inbuf := inbuf, bytes. dataSem signal
]

{ #category : 'spike' }
SimSocket >> receiveDataInto: buffer startingAt: start [
	[ self waitForData ] on: ConnectionClosed do: [:e | ^ 0 ].
	^ self receiveSomeDataInto: buffer startingAt: start
]

{ #category : 'spike' }
SimSocket >> receiveDataSignallingClosedInto: buffer startingAt: start [
	self waitForData.
	^ self receiveSomeDataInto: buffer startingAt: start
]

{ #category : 'spike' }
SimSocket >> receiveDataSignallingTimeout: timeout into: buffer startingAt: start [
	self waitForDataFor: timeout.
	^ self receiveSomeDataInto: buffer startingAt: start
]

{ #category : 'spike' }
SimSocket >> receiveDataTimeout: timeout into: buffer startingAt: start [
	[ self waitForDataFor: timeout ] on: ConnectionClosed, ConnectionTimedOut do: [:e | ^ 0 ].
	^ self receiveSomeDataInto: buffer startingAt: start
]

{ #category : 'spike' }
SimSocket >> receiveSomeDataInto: buffer startingAt: start [
	| n |
	n := (buffer size - start + 1) min: inbuf size.
	buffer replaceFrom: start to: start + n - 1 with: inbuf startingAt: 1.
	inbuf := inbuf allButFirst: n.
	^ n
]

{ #category : 'spike' }
SimSocket >> refused [
	state == #connecting ifFalse: [ ^ self ].
	state := #refused. dataSem signal
]

{ #category : 'spike' }
SimSocket >> remoteAddress [ ^ remoteComponent ifNotNil: [:r | r address]
]

{ #category : 'spike' }
SimSocket >> remotePort [ ^ remotePort
]

{ #category : 'spike' }
SimSocket >> sendData: buffer count: n [
	| sent |
	sent := 0.
	[ sent < n ] whileTrue: [ sent := sent + (self sendSomeData: buffer startIndex: sent + 1 count: n - sent) ]
]

{ #category : 'spike' }
SimSocket >> sendFin: isReset [
	| target |
	finSent ifTrue: [ ^ self ].
	finSent := true.
	peer ifNil: [ ^ self ].
	target := peer.
	self world send: [ target peerClosed: isReset ] from: component address to: remoteComponent address label: (isReset ifTrue: [ #rst ] ifFalse: [ #fin ])
]

{ #category : 'spike' }
SimSocket >> sendSomeData: buffer startIndex: i count: n [
	| bytes target |
	state == #connected ifFalse: [ ^ ConnectionClosed signal: 'Cannot send, socket not connected (simulated)' ].
	otherEndClosed ifTrue: [ ^ ConnectionClosed signal: 'Cannot send, other end closed (simulated)' ].
	bytes := buffer asByteArray copyFrom: i to: i + n - 1.
	target := peer.
	self world log: component name, ' send ', n printString, 'b -> ', remoteComponent name.
	self world send: [ target receiveBytes: bytes ] from: component address to: remoteComponent address label: #data.
	^ n
]

{ #category : 'spike' }
SimSocket >> setOption: n value: v [ ^ true
]

{ #category : 'spike' }
SimSocket >> socketHandle [ ^ self
]

{ #category : 'spike' }
SimSocket >> state [ ^ state
]

{ #category : 'spike' }
SimSocket >> waitConnectedUntil: deadline [
	[ state == #connecting ] whileTrue: [
		| remaining |
		remaining := deadline - self world now.
		remaining <= 0 ifTrue: [ state := #destroyed. ^ ConnectionTimedOut signal: 'Cannot connect (simulated)' ].
		self world waitOn: dataSem upTo: remaining ].
	state == #refused ifTrue: [ ^ ConnectionRefused signal: 'Connection refused (simulated)' ].
	state == #connected ifFalse: [ ^ ConnectionClosed signal: 'Connect aborted (simulated)' ]
]

{ #category : 'spike' }
SimSocket >> waitForAcceptFor: seconds [
	| deadline |
	deadline := self world now + (seconds * 1000).
	[ acceptQueue isEmpty ] whileTrue: [
		| remaining |
		state == #listening ifFalse: [ ^ nil ].
		remaining := deadline - self world now.
		remaining <= 0 ifTrue: [ ^ nil ].
		self world waitOn: acceptSem upTo: remaining ].
	^ acceptQueue removeFirst
]

{ #category : 'spike' }
SimSocket >> waitForAcceptFor: seconds ifClosed: a ifTimedOut: b [ ^ self waitForAcceptFor: seconds
]

{ #category : 'spike' }
SimSocket >> waitForData [
	[ inbuf isEmpty ] whileTrue: [
		(otherEndClosed or: [ state ~~ #connected ]) ifTrue: [ ^ ConnectionClosed signal: 'Connection closed while waiting for data (simulated)' ].
		dataSem wait ]
]

{ #category : 'spike' }
SimSocket >> waitForDataFor: seconds [
	| deadline |
	deadline := self world now + (seconds * 1000).
	[ inbuf isEmpty ] whileTrue: [
		| remaining |
		(otherEndClosed or: [ state ~~ #connected ]) ifTrue: [ ^ ConnectionClosed signal: 'Connection closed while waiting for data (simulated)' ].
		remaining := deadline - self world now.
		remaining <= 0 ifTrue: [ ^ ConnectionTimedOut signal: 'Data receive timed out (simulated)' ].
		self world waitOn: dataSem upTo: remaining ]
]

{ #category : 'spike' }
SimSocket >> waitForSendDoneFor: seconds [ ^ true
]

{ #category : 'spike' }
SimSocket >> world [ ^ component world
]
