extends Node3D
## One kind of small surprise on Tidewell (fun.gd keeps them). A part keeps its own state in mine(),
## builds its things when Lumi comes to an island and lets them go when he leaves.
## A new one: planet/planets/tidewell/fun_<name>.gd, one word, that extends this file and says
## `const IN_THE_GAME: bool = true` once it is finished. Without that line it only plays by --tw-fun=<name>.

const Fun := preload("res://planet/planets/tidewell/fun.gd")

var fun: Fun
var id: String = ""


func mine() -> Dictionary:
	return Fun.state(id)


## Lumi has come to island `site` (-1: outside every island). Also called once after a load.
func came(_site: int) -> void:
	pass


## He has left island `site`: free what stood there.
func left(_site: int) -> void:
	pass


## About twice a second, but not during a race.
func poll(_dt: float) -> void:
	pass


## True from the first second of the part's own moment to the last. Meanwhile no other small surprise
## begins and nobody chats, this part neither. It must end by itself, and soon: what lies there waiting
## for Lumi, or only drifts by, is no moment.
func on_now() -> bool:
	return false


## For tools/tw_fun_preview.gd: plays the part from first to last with `p`'s helpers and checks it.
func demo(_p: Node) -> void:
	pass
