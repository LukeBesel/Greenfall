extends Node
## Run: godot --headless --path . res://tools/fable/f116/compare.tscn -- --no-steam [--f116-stride=N] [--f116-planet=N]
const Compare := preload("res://tools/fable/f116/compare.gd")


func _ready() -> void:
	var c := Compare.new()
	c.build()
	print("[f116] ground: %d blocks within %.0f m of the pad, %d shore blocks, %d buried parts rolled, river half width %.0f m" % [
		c.area.size(), Compare.AREA_M, c.shore.size(), c.parts_rolled, float(c.g.geo.get("hw", 0.0))])
	for level: int in 5:
		print("[f116] " + Compare.line(c.run(level, int(DevHooks.get_f("f116-stride", 1.0)))))
	if DevHooks.has("f116-planet"):
		c.whole_planet(int(DevHooks.get_f("f116-planet", 20.0)))
		print("[f116] whole planet: %d shore blocks sampled, %d parts rolled" % [c.shore.size(), c.parts_rolled])
		for level: int in [0, 2, 4]:
			print("[f116] planet " + Compare.line(c.run(level, 1)))
	c.free_all()
	get_tree().quit()
