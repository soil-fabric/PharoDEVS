"
A process of a component asked for TLS: an https or wss address, or a secure socket stream on a socket. TLS is not simulated - the simulated sockets carry plain bytes only - and a real socket is out of the question for a component, so this is what it gets instead.
"
Class {
	#name : 'DEVSProcessTLSNotSimulated',
	#superclass : 'Error',
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}
