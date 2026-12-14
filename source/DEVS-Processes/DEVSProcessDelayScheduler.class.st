"
The delay scheduler of the image while a simulation runs: Delay scheduler: puts me in place of the real one. A process of a component that waits on a Delay is not the business of the real scheduler - its Delay becomes an alarm of the component, in model time -; for every other process I do what the real scheduler does, by asking it.

I answer what Pharo asks of a scheduler, and only that: Delay class>>schedule, unschedule, anyActive, nextWakeUpTime, schedulingProcess, startTimerEventLoop, stopTimerEventLoop, startUp and shutDown (so that a snapshot taken during a run is taken by the real one). A message I do not know is an error: DEVSProcessDelaySchedulerTest reads the senders in the image and checks that none is missing.
"
Class {
	#name : 'DEVSProcessDelayScheduler',
	#superclass : 'Object',
	#instVars : [
		'wrapped'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'instance creation' }
DEVSProcessDelayScheduler class >> wrapping: aScheduler [
	^ self new
		setWrapped: aScheduler;
		yourself
]

{ #category : 'delegating' }
DEVSProcessDelayScheduler >> anyActive [
	^ wrapped anyActive
]

{ #category : 'delegating' }
DEVSProcessDelayScheduler >> nextWakeUpTime [
	^ wrapped nextWakeUpTime
]

{ #category : 'printing' }
DEVSProcessDelayScheduler >> printOn: aStream [
	aStream << 'simulation of ' << wrapped printString
]

{ #category : 'scheduling' }
DEVSProcessDelayScheduler >> schedule: aDelay [
	^ DEVSProcessContext value
		ifNil: [ wrapped schedule: aDelay ]
		ifNotNil: [ :component | component scheduleDelay: aDelay ]
]

{ #category : 'delegating' }
DEVSProcessDelayScheduler >> schedulingProcess [
	^ wrapped schedulingProcess
]

{ #category : 'initialization' }
DEVSProcessDelayScheduler >> setWrapped: aScheduler [
	wrapped := aScheduler
]

{ #category : 'delegating' }
DEVSProcessDelayScheduler >> shutDown [
	^ wrapped shutDown
]

{ #category : 'delegating' }
DEVSProcessDelayScheduler >> startTimerEventLoop [
	^ wrapped startTimerEventLoop
]

{ #category : 'delegating' }
DEVSProcessDelayScheduler >> startUp [
	^ wrapped startUp
]

{ #category : 'delegating' }
DEVSProcessDelayScheduler >> stopTimerEventLoop [
	^ wrapped stopTimerEventLoop
]

{ #category : 'scheduling' }
DEVSProcessDelayScheduler >> unschedule: aDelay [
	^ (DEVSProcessSimulation current notNil and: [ DEVSProcessSimulation current unscheduleDelay: aDelay ])
		ifFalse: [ wrapped unschedule: aDelay ]
]

{ #category : 'accessing' }
DEVSProcessDelayScheduler >> wrapped [
	^ wrapped
]
