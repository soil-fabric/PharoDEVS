"
What Zinc needs, for a run of controlled processes, beyond the simulated sockets and the name lookup of DEVSProcessHooks: ZnNetworkingUtils default, the singleton that opens connections for ZnClient and ZnWebSocket and the sockets of a ZnServer, is put into a subclass for the run (DEVSProcessClassSwap) and what it overrides looks at the component the running process belongs to.

Zinc is not changed. ZnServer asks ZnNetworkingUtils for its server socket and so gets, in a component, the simulated socket from Socket class>>newTCP; a client stream is opened by ZdcSocketStream class, which does the same; and the host name is looked up by NetNameResolver, which a component asks of the simulation. What the subclass adds is what Zinc decides before it opens anything: a url with a scheme of TLS (https, wss) is an error in a component, a clear one, before any socket exists; so is a secure stream on a socket; and a proxy that the image may have set is not used. A process outside the components gets what the original does.
"
Class {
	#name : 'DEVSProcessZincHooks',
	#superclass : 'DEVSProcessHooksExtension',
	#category : 'DEVS-Processes-Zinc',
	#package : 'DEVS-Processes-Zinc'
}

{ #category : 'sources' }
DEVSProcessZincHooks class >> networkingUtilsOverrides [
	^ Dictionary new
		at: #secureSocketStreamOn: put: 'secureSocketStreamOn: socket
	^ DEVSProcessContext value
		ifNil: [ super secureSocketStreamOn: socket ]
		ifNotNil: [ :component | DEVSProcessTLSNotSimulated signal: ''TLS is not simulated: a secure socket stream needs a real socket, which a component does not have.'' ]';
		at: #shouldProxyUrl: put: 'shouldProxyUrl: url
	^ DEVSProcessContext value
		ifNil: [ super shouldProxyUrl: url ]
		ifNotNil: [ :component | false ]';
		at: #streamClassForScheme: put: 'streamClassForScheme: scheme
	^ (DEVSProcessContext value notNil and: [ #(https wss) includes: scheme ])
		ifTrue: [ DEVSProcessTLSNotSimulated signal: ''TLS is not simulated: '' , scheme asString , '' needs a real socket, which a component does not have.'' ]
		ifFalse: [ super streamClassForScheme: scheme ]';
		yourself
]

{ #category : 'accessing' }
DEVSProcessZincHooks >> swaps [
	^ { DEVSProcessClassSwap on: ZnNetworkingUtils default overrides: self class networkingUtilsOverrides }
]
