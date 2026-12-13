"
Puts a singleton of the image into a subclass of its class for a while, and puts it back. The subclass is made here, anonymous, from the class the singleton has when it is installed, and carries the overrides. The object stays the same object - everything that refers to it, and every process that runs in it, keeps doing so - and what an override does not handle goes to the original class by super.

The class the singleton had is kept and restored exactly; nothing is recompiled in it.
"
Class {
	#name : 'DEVSProcessClassSwap',
	#superclass : 'Object',
	#instVars : [
		'object',
		'overrides',
		'originalClass'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'instance creation' }
DEVSProcessClassSwap class >> on: anObject overrides: aDictionary [
	"aDictionary maps a selector to the source of the method that overrides it."

	^ self new
		setObject: anObject overrides: aDictionary;
		yourself
]

{ #category : 'operations' }
DEVSProcessClassSwap >> install [
	| subclass |
	originalClass := object class.
	subclass := originalClass newAnonymousSubclass.
	overrides keysAndValuesDo: [ :selector :source |
		subclass
			addSelectorSilently: selector
			withMethod: (subclass compiler source: source; class: subclass; compile) ].
	subclass adoptInstance: object
]

{ #category : 'testing' }
DEVSProcessClassSwap >> isInstalled [
	^ originalClass notNil
]

{ #category : 'accessing' }
DEVSProcessClassSwap >> originalClass [
	^ originalClass
]

{ #category : 'operations' }
DEVSProcessClassSwap >> restore [
	originalClass ifNil: [ ^ self ].
	originalClass adoptInstance: object.
	originalClass := nil
]

{ #category : 'initialization' }
DEVSProcessClassSwap >> setObject: anObject overrides: aDictionary [
	object := anObject.
	overrides := aDictionary
]
