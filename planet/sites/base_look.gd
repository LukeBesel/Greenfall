class_name BaseLook
extends RefCounted
## One base's own pieces (see planet/sites/base_character.gd). Subclass it in
## planet/sites/character/<id>.gd and name the script in data/base_looks.json.


## After the town layout, before buildings: may open blocks (c.clear_block) for the base's own use.
func plan(_c: BaseCharacter) -> void:
	pass


## Places the base's pieces under c (c.add_kit, c.solid, c.keep_off). May await (BuildBudget.check).
func build(_c: BaseCharacter) -> void:
	pass


## The base's level changed: state is "broken" (1), "repaired" (2-3) or "restored" (4-5).
func set_state(_c: BaseCharacter, _state: String, _level: int) -> void:
	pass
