"
Replaces one method of a class in its method table for a while, and puts the very same method back.

For the clocks of Time and the seeding of Random, where the original is a primitive or code of the image and an extension of the package would overwrite it for good in every image that loads PharoDEVS. Here the original CompiledMethod is untouched: it stays in the table under another selector, the alias, while the replacement is in place, so the replacement can still reach it, and it goes back to its own selector at the end. The replacement source says {original} where it wants to send the original.

The alias stays when the swap is restored, on purpose. A process that is inside the replacement when restore runs - it has asked which component it belongs to and is about to send the alias - would find nothing and get doesNotUnderstand: if restore took the alias away; no ordering of the writes can prevent that, because the process is already past its lookup of the context. With the alias in place it ends in the original, which is what it would have got a moment later anyway. The alias costs one more entry in the method table, whose method is the very original, and is checked and refreshed at every install: it points to the original or install fails; it is never made from a replacement.
"
Class {
	#name : 'DEVSProcessMethodSwap',
	#superclass : 'Object',
	#instVars : [
		'behavior',
		'selector',
		'source',
		'original',
		'replacement'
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

{ #category : 'accessing' }
DEVSProcessMethodSwap >> alias [
	"Where the original is kept while it is replaced."

	^ ('devsOriginal' , (selector first asUppercase asString , (selector allButFirst: 1))) asSymbol
]

{ #category : 'operations' }
DEVSProcessMethodSwap >> install [
	"The method under the selector is the original, or this fails before anything is changed: a method that sends the alias is a replacement that somebody left, and is not made into an alias. An alias that is left from an earlier run is made to point to the original that is there now; so a method that was recompiled in between is the new original."

	| current |
	replacement ifNotNil: [ ^ self error: 'Already installed.' ].
	current := behavior compiledMethodAt: selector.
	(current sendsSelector: self alias) ifTrue: [
		^ DEVSProcessSwapFoundReplacement signal: 'Under ' , behavior name , '>>' , selector , ' there is a replacement that sends ' , self alias , ' and not the original.' ].
	replacement := behavior compiler
		source: (source copyReplaceAll: '{original}' with: self alias asString);
		class: behavior;
		compile.
	original := current.
	behavior methodDict at: self alias put: original.
	behavior methodDict at: selector put: replacement.
	behavior flushCache
]

{ #category : 'testing' }
DEVSProcessMethodSwap >> isInstalled [
	^ replacement notNil
]

{ #category : 'operations' }
DEVSProcessMethodSwap >> restore [
	"Puts the original back under its selector - if the replacement is still there; the alias stays (see the class comment)."

	| put |
	replacement ifNil: [ ^ self ].
	put := replacement.
	replacement := nil.
	(behavior compiledMethodAt: selector ifAbsent: [ nil ]) == put ifFalse: [
		original := nil.
		^ DEVSProcessSwapReplaced signal: behavior name , '>>' , selector , ' was changed while the run went on; the original is not put back over it.' ].
	behavior methodDict at: selector put: original.
	behavior flushCache.
	original := nil
]

{ #category : 'initialization' }
DEVSProcessMethodSwap >> setBehavior: aBehavior selector: aSymbol source: aString [
	behavior := aBehavior.
	selector := aSymbol.
	source := aString
]
