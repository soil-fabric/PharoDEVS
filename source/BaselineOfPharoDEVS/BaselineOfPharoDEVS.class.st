Class {
	#name : 'BaselineOfPharoDEVS',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfPharoDEVS',
	#package : 'BaselineOfPharoDEVS'
}

{ #category : 'baselines' }
BaselineOfPharoDEVS >> baseline: spec [
	<baseline>
	spec
		for: #common
		do: [ 
			self zinc: spec.
			spec
				package: 'DEVS-Core';
				package: 'DEVS-Core-Tests' with: [ spec requires: #('DEVS-Core') ];
				package: 'DEVS-Examples' with: [ spec requires: #('DEVS-Core') ];
				package: 'DEVS-Models' with: [ spec requires: #('DEVS-Core') ];
				package: 'DEVS-Models-Tests' with: [ spec requires: #('DEVS-Models') ];
				package: 'DEVS-Processes' with: [ spec requires: #('DEVS-Core' 'DEVS-Models') ];
				package: 'DEVS-Processes-Tests' with: [ spec requires: #('DEVS-Processes') ];
				package: 'DEVS-Processes-Zinc' with: [ spec requires: #('DEVS-Processes' 'ZincHTTPComponents') ];
				package: 'DEVS-Processes-Zinc-Tests' with: [ spec requires: #('DEVS-Processes-Zinc' 'ZincHTTPComponents') ].
				
			spec 
				group: 'default' with: #('Core' 'Models' 'Processes');
				group: 'Core' with: #('DEVS-Core' 'DEVS-Core-Tests' );
				group: 'Models' with: #('DEVS-Models' 'DEVS-Models-Tests');
				group: 'Processes' with: #('DEVS-Processes' 'DEVS-Processes-Tests');
				group: 'ProcessesZinc' with: #('DEVS-Processes-Zinc' 'DEVS-Processes-Zinc-Tests') ]
]

{ #category : 'baselines' }
BaselineOfPharoDEVS >> zinc: spec [
	"Only the packages of ProcessesZinc need this. The tests drive a ZnWebSocket, and a stock Pharo image has Zinc-HTTP but not Zinc-WebSocket-Core; so the WebSocket group is loaded, from the same repository as Rhizome does."

	spec baseline: 'ZincHTTPComponents' with: [
		spec
			loads: #('WebSocket');
			repository: 'github://svenvc/zinc/repository' ]
]
