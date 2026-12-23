class_name LookBack
extends CanvasLayer
## [look-back] After a planet's finish film: the planet as it was found and as it is now, and what
## this save did there. Called by systems/homeward_director.gd _finish_over.

signal finished


## Null when there is nothing to show (then the game goes straight on).
static func play(_world: Node, _k: int) -> LookBack:
	return null
