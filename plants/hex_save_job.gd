class_name HexSaveJob
extends GardenSaveJob
## The autosave's hex levels, built on the save thread like the garden (GardenSaveJob): on a finished
## planet they were 80 ms of the autosave's one long frame. take() copies what HexLevels.persist()
## reads, in the save's frame. build() makes the same dictionary from the copies.

var _args: Array = []


static func take_levels(hl: HexLevels) -> HexSaveJob:
	var j := HexSaveJob.new()
	j.token = j.get_instance_id()
	j.key = "hex_levels"
	j._args = hl.persist_args(true)
	j.shell = {MARK: j.token}
	return j


## Main thread, once GameState.orbit is made: where the shell stands until land().
func stand_in(orbit: Dictionary) -> void:
	home = orbit
	orbit[key] = shell


func build() -> Dictionary:
	var r: Dictionary = HexLevels.encode.callv(_args)
	_args = []
	r.make_read_only()  # shared with the next save's frame, never changed (GameState.to_dict)
	result = r
	return r
