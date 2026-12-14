"
What Zinc needs, for a run of controlled processes, beyond the simulated sockets and the name lookup of DEVSProcessHooks: ZnNetworkingUtils default, the singleton that opens connections for ZnClient and the sockets of a ZnServer, is replaced for the run, with ZnNetworkingUtils default:, by a copy of a subclass (DEVSProcessZincNetworkingUtils) whose overrides look at the component the running process belongs to.

Zinc is not changed. ZnServer asks ZnNetworkingUtils for its server socket and so gets, in a component, the simulated socket from Socket class>>newTCP; a client stream is opened by ZdcSocketStream class, which does the same; and the host name is looked up by NetNameResolver, which a component asks of the simulation. What the subclass adds is what Zinc decides before it opens anything: a url with a scheme of TLS (https, wss) is an error in a component, a clear one, before any socket exists; so is a secure stream on a socket; and a proxy that the image may have set is not used. A process outside the components gets what the original does.
"
Class {
	#name : 'DEVSProcessZincHooks',
	#superclass : 'DEVSProcessHooksExtension',
	#category : 'DEVS-Processes-Zinc',
	#package : 'DEVS-Processes-Zinc'
}

{ #category : 'accessing' }
DEVSProcessZincHooks >> swaps [
	^ { DEVSProcessSettingSwap
		on: ZnNetworkingUtils
		getter: #default
		setter: #default:
		replacingWith: [ :utils | DEVSProcessZincNetworkingUtils copying: utils ]
		named: 'ZnNetworkingUtils default' }
]
