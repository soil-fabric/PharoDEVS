"
A place for hooks that only make sense with something that not every image has: a package that depends on Zinc brings its swaps in a subclass of mine, so that DEVS-Processes itself loads without it. DEVSProcessHooks asks every subclass for its swaps when it is made, installs them with its own and takes them out again with them, in the opposite order; so there is still one place that changes the image for a run, and one that puts it back.
"
Class {
	#name : 'DEVSProcessHooksExtension',
	#superclass : 'Object',
	#category : 'DEVS-Processes',
	#package : 'DEVS-Processes'
}

{ #category : 'accessing' }
DEVSProcessHooksExtension class >> allSwaps [
	"The swaps of every extension that is loaded, in the order of the names of the classes."

	^ (self subclasses sorted: [ :a :b | a name <= b name ])
		flatCollect: [ :each | each new swaps ]
]

{ #category : 'accessing' }
DEVSProcessHooksExtension >> swaps [
	"DEVSProcessClassSwaps and DEVSProcessMethodSwaps, made but not installed."

	^ self subclassResponsibility
]
