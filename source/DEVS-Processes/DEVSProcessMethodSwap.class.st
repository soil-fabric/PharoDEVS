"
Replaces one method of a class in its method table for a while, and puts the very same method back.

For the clocks of Time and the seeding of Random, where the original is a primitive or code of the image and an extension of the package would overwrite it for good in every image that loads PharoDEVS. Here the original CompiledMethod is untouched: it stays in the table under another selector while the replacement is in place, so the replacement can still reach it, and it goes back to its own selector at the end. The replacement source says {original} where it wants to send the original.

A swap is required unless it is declared optional (#beOptional, or the class side #optionalIn:selector:source:): a required swap whose behavior does not have the selector fails at install, so a typo in a selector is never hidden. An optional swap is for a method that only some versions of Pharo have; where the behavior does not have it, install does nothing and restore does nothing, and the method table is not touched.
"
Class {
	#name : 'DEVSProcessMethodSwap',
	#superclass : 'Object',
	#instVars : [
		'behavior',
		'selector',
		'source',
		'original',
		'optional'
	],
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'instance creation' }
DEVSProcessMethodSwap class >> in: aBehavior selector: aSymbol source: aString [
	^ self new
		setBehavior: aBehavior selector: aSymbol source: aString;
		yourself
]

{ #category : 'initialization' }
DEVSProcessMethodSwap class >> optionalIn: aBehavior selector: aSymbol source: aString [
	^ (self in: aBehavior selector: aSymbol source: aString)
		beOptional;
		yourself
]

{ #category : 'accessing' }
DEVSProcessMethodSwap >> alias [
	"Where the original is kept while it is replaced."

	^ ('devsOriginal' , (selector first asUppercase asString , (selector allButFirst: 1))) asSymbol
]

{ #category : 'initialization' }
DEVSProcessMethodSwap >> beOptional [
	"The behavior may not have the selector: then there is nothing to swap."

	optional := true
]

{ #category : 'operations' }
DEVSProcessMethodSwap >> install [
	| replacement |
	(self isOptional and: [ (behavior includesSelector: selector) not ]) ifTrue: [ ^ self ].
	original := behavior compiledMethodAt: selector.
	replacement := behavior compiler
		source: (source copyReplaceAll: '{original}' with: self alias asString);
		class: behavior;
		compile.
	behavior methodDict at: self alias put: original.
	behavior methodDict at: selector put: replacement.
	behavior flushCache
]

{ #category : 'testing' }
DEVSProcessMethodSwap >> isInstalled [
	^ original notNil
]

{ #category : 'testing' }
DEVSProcessMethodSwap >> isOptional [
	^ optional == true
]

{ #category : 'operations' }
DEVSProcessMethodSwap >> restore [
	original ifNil: [ ^ self ].
	behavior methodDict at: selector put: original.
	behavior methodDict removeKey: self alias.
	behavior flushCache.
	original := nil
]

{ #category : 'initialization' }
DEVSProcessMethodSwap >> setBehavior: aBehavior selector: aSymbol source: aString [
	behavior := aBehavior.
	selector := aSymbol.
	source := aString
]
