Class {
	#name : 'SimNetworkingUtils',
	#superclass : 'ZnNetworkingUtils',
	#category : 'DEVS-Spike-Processes',
	#package : 'DEVS-Spike-Processes'
}

{ #category : 'spike' }
SimNetworkingUtils >> serverSocketOn: port [
	| comp |
	comp := SimContext value.
	comp ifNil: [ ^ super serverSocketOn: port ].
	^ comp listenOn: port
]

{ #category : 'spike' }
SimNetworkingUtils >> serverSocketOn: port interface: address [
	| comp |
	comp := SimContext value.
	comp ifNil: [ ^ super serverSocketOn: port interface: address ].
	^ comp listenOn: port
]

{ #category : 'spike' }
SimNetworkingUtils >> socketStreamToUrl: url [
	| comp sock |
	comp := SimContext value.
	comp ifNil: [ ^ super socketStreamToUrl: url ].
	url hasHost ifFalse: [ ZnMissingHost signal ].
	sock := comp connectTo: url host port: url portOrDefault timeout: self timeout.
	^ self socketStreamOn: sock
]
