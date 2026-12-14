"
Puts an object of mine in the place that Pharo gives a setter for - Delay scheduler:, ZnNetworkingUtils default: - for a while, and puts the original back. The object is made from the original when it is installed; it wraps it. It is not a hack into the class of a singleton: everything that asks the place gets my object, everything that my object does not decide goes on to the original.

Restore puts the original back only where mine still is. If somebody has set another object meanwhile, the original is not put over it: that is an error, and signaled, so that it is seen.
"
Class {
	#name : 'DEVSProcessSettingSwap',
	#superclass : 'Object',
	#instVars : [
		'owner',
		'getter',
		'setter',
		'maker',
		'name',
		'original',
		'replacement'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'instance creation' }
DEVSProcessSettingSwap class >> on: anObject getter: aGetter setter: aSetter replacingWith: aBlock named: aString [
	"aBlock makes the replacement from the original."

	^ self new
		setOwner: anObject getter: aGetter setter: aSetter maker: aBlock name: aString;
		yourself
]

{ #category : 'operations' }
DEVSProcessSettingSwap >> install [
	original := owner perform: getter.
	replacement := maker value: original.
	owner perform: setter with: replacement
]

{ #category : 'testing' }
DEVSProcessSettingSwap >> isInstalled [
	^ replacement notNil
]

{ #category : 'accessing' }
DEVSProcessSettingSwap >> original [
	^ original
]

{ #category : 'accessing' }
DEVSProcessSettingSwap >> replacement [
	^ replacement
]

{ #category : 'operations' }
DEVSProcessSettingSwap >> restore [
	| put |
	replacement ifNil: [ ^ self ].
	put := replacement.
	replacement := nil.
	(owner perform: getter) == put ifFalse: [
		original := nil.
		^ DEVSProcessSwapReplaced signal: name , ' was replaced while the run went on; the original is not put back over it.' ].
	owner perform: setter with: original.
	original := nil
]

{ #category : 'initialization' }
DEVSProcessSettingSwap >> setOwner: anObject getter: aGetter setter: aSetter maker: aBlock name: aString [
	owner := anObject.
	getter := aGetter.
	setter := aSetter.
	maker := aBlock.
	name := aString
]
