"
The tests of Zinc as a client and a server, once more with SocketStream as the stream class of Zinc: that is what ZnNetworkingUtils has in a stock image, where it was made before Zodiac was loaded, while an image that loaded Zinc anew has the Zodiac stream. The two ask different things of a socket.
"
Class {
	#name : 'DEVSProcessZincPlainSocketStreamTest',
	#superclass : 'DEVSProcessZincClientServerTest',
	#instVars : [
		'originalStreamClass'
	],
	#category : 'DEVS-Processes-Zinc-Tests',
	#package : 'DEVS-Processes-Zinc-Tests'
}

{ #category : 'testing' }
DEVSProcessZincPlainSocketStreamTest class >> shouldInheritSelectors [
	^ true
]

{ #category : 'running' }
DEVSProcessZincPlainSocketStreamTest >> setUp [
	super setUp.
	originalStreamClass := ZnNetworkingUtils default socketStreamClass.
	ZnNetworkingUtils default socketStreamClass: SocketStream
]

{ #category : 'running' }
DEVSProcessZincPlainSocketStreamTest >> tearDown [
	ZnNetworkingUtils default socketStreamClass: originalStreamClass.
	super tearDown
]
