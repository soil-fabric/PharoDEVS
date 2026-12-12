Class {
	#name : 'SimScenario',
	#superclass : 'Object',
	#category : 'DEVS-Spike-Processes',
	#package : 'DEVS-Spike-Processes'
}

{ #category : 'spike' }
SimScenario class >> ping: configBlock [ ^ self ping: configBlock handlerMs: 0
]

{ #category : 'spike' }
SimScenario class >> ping: configBlock handlerMs: ms [
	"One client GET against one ZnServer in another component, through the fault-injecting router. Answers {result. world}."
	| w r s c result server |
	w := SimWorld new. r := DEVSFaultInjectingNetworkRouter new.
	s := w addComponent: 'srv'. c := w addComponent: 'cli'.
	r setLatencyBetween: c address and: s address delay: 30; setLatencyBetween: s address and: c address delay: 20.
	w router: r.
	configBlock value: w value: r value: s value: c.
	w at: 0 do: [
		s spawn: [ server := ZnServer on: 8080. server loggingOff. server onRequestRespond: [:req | [ (Delay forMilliseconds: ms) wait ] ensure: [ w log: 'handler ensure ran' ]. ZnResponse ok: (ZnEntity text: 'pong')]. server start. w log: 'server started' ] named: #main ] label: #bootS.
	w at: 100 do: [
		c spawn: [ [ result := ZnClient new timeout: 5; get: 'http://srv:8080/ping'. w log: 'client got ', result printString ] on: Error do: [:e | result := e. w log: 'client error ', e class name, ' ', e messageText printString ]] named: #main ] label: #bootC.
	w runUntil: 60000 while: [ result isNil ] realTimeout: 20.
	^ {result. w}
]
