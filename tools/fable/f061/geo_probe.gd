extends Node
## F061/F063/F064: facts about the real Verdance starter ground that the story model needs.
## Which bank each early base stands on, and whether Lumi can walk there without the bridge.
## Run: godot --headless --path . res://tools/fable/f061/geo_probe.tscn -- --no-steam

const Ground := preload("res://systems/fable/f061/real_ground.gd")


func _ready() -> void:
	var g := Ground.new()
	g.build()
	for line: String in g.report():
		print("[f061-geo] " + line)
	g.free_all()
	get_tree().quit()
