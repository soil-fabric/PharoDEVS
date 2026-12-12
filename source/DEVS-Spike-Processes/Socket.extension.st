Extension { #name : 'Socket' }

{ #category : '*DEVS-Spike-Processes' }
Socket class >> newUDP [
	"SPIKE PATCH, restore original (^ self newUDP: SocketAddressInformation addressFamilyUnspecified) when done."
	SimContext value ifNotNil: [:comp | ^ comp newUdpSocket ].
	^ self newUDP: SocketAddressInformation addressFamilyUnspecified
]
