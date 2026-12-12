Class {
	#name : 'SimEvent',
	#superclass : 'Object',
	#instVars : [
		'time',
		'seq',
		'block',
		'label',
		'cancelled',
		'world'
	],
	#category : 'DEVS-Spike-Processes',
	#package : 'DEVS-Spike-Processes'
}

{ #category : 'spike' }
SimEvent >> block [ ^ block
]

{ #category : 'spike' }
SimEvent >> cancel [ cancelled := true
]

{ #category : 'spike' }
SimEvent >> cancelled [ ^ cancelled == true
]

{ #category : 'spike' }
SimEvent >> label [ ^ label
]

{ #category : 'spike' }
SimEvent >> seq [ ^ seq
]

{ #category : 'spike' }
SimEvent >> time [ ^ time
]

{ #category : 'spike' }
SimEvent >> time: t seq: s block: b label: l world: w [
	time := t. seq := s. block := b. label := l. world := w. cancelled := false
]

{ #category : 'spike' }
SimEvent >> world [ ^ world
]
