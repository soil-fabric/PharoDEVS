"
ZnNetworkingUtils default while a run goes: a copy of the one the image had when the run began, of a subclass of its class, put in place with ZnNetworkingUtils default:. Zinc's own sends to it (ZnNetworkingUtils socketStreamToUrl: and the others ask default) therefore reach me, and so do the sends that I make to myself.

For a process of a component I decide what Zinc decides before it opens anything: a url with a scheme of TLS (https, wss) is an error, a clear one, before any socket exists; so is a secure stream on a socket; and a proxy that the image may have set is not used. For every other process I do what the original does.

I am a copy, not a wrapper: a send that the original makes to itself - socketStreamToUrl: asks streamClassForScheme: - has to come to me, and only an instance of a subclass gets that. What somebody sets on the singleton during a run (socketStreamClass:) is set on me and goes away with me when the run ends.
"
Class {
	#name : 'DEVSProcessZincNetworkingUtils',
	#superclass : 'ZnNetworkingUtils',
	#category : 'DEVS-Processes-Zinc',
	#package : 'DEVS-Processes-Zinc'
}

{ #category : 'instance creation' }
DEVSProcessZincNetworkingUtils class >> copying: aNetworkingUtils [
	| copy |
	copy := aNetworkingUtils shallowCopy.
	self adoptInstance: copy.
	^ copy
]

{ #category : 'proxy' }
DEVSProcessZincNetworkingUtils >> secureSocketStreamOn: socket [
	^ DEVSProcessContext value
		ifNil: [ super secureSocketStreamOn: socket ]
		ifNotNil: [ :component | DEVSProcessTLSNotSimulated signal: 'TLS is not simulated: a secure socket stream needs a real socket, which a component does not have.' ]
]

{ #category : 'proxy' }
DEVSProcessZincNetworkingUtils >> shouldProxyUrl: url [
	^ DEVSProcessContext value
		ifNil: [ super shouldProxyUrl: url ]
		ifNotNil: [ :component | false ]
]

{ #category : 'accessing' }
DEVSProcessZincNetworkingUtils >> streamClassForScheme: scheme [
	^ (DEVSProcessContext value notNil and: [ #(https wss) includes: scheme ])
		ifTrue: [ DEVSProcessTLSNotSimulated signal: 'TLS is not simulated: ' , scheme asString , ' needs a real socket, which a component does not have.' ]
		ifFalse: [ super streamClassForScheme: scheme ]
]
