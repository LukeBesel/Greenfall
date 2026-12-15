extends Node
## [F159] A listener that can be freed while events wait for it (tests/test_fable_159.gd uses it).
var log: Array

func on_done(id: int) -> void:
	log.append(["gone", id])
