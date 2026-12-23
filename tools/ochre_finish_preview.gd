extends Node3D
## Dev: plays Ochre's finish film (story/finish/ochre_finish.gd) without building the globe, so it
## renders in about a minute. A stand-in world gives the film helper what it asks of the game.
##   flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 960x540x24" godot --path . \
##       --rendering-driver opengl3 --resolution 960x540 --fixed-fps 10 res://tools/ochre_finish_preview.tscn -- \
##       --quality=0 --intro-frames=screenshots/ochre_finish/frames --intro-every=5 [--ochre-finish-at=20 --intro-to-t=30]
##   python3 tools/intro_sheet.py screenshots/ochre_finish/frames screenshots/ochre_finish/sheet
## Headless (no pictures, script errors only): godot --headless --path . res://tools/ochre_finish_preview.tscn
## In the real game the film plays when Ochre reaches 100% (--planet-start=ochre --orbit-planet=ochre
## --all-tech --planet-restore=3; without --all-tech a fresh Ochre stops at 75% until the later planets' tools are found). docs/planets/OCHRE.md "Finish moment".


func _ready() -> void:
	if DevHooks.has("ochre-finish-probe"):  # dev: the ground and the water along the stream, then quit
		_probe()
		get_tree().quit()
		return
	var cam := Camera3D.new()
	add_child(cam)
	var film := OchreFinish.play(self, {"world": self}, func() -> void:
		print("[ochre-finish] preview done")
		get_tree().quit())
	film.name = "OchreFinish"


func _probe() -> void:
	var s := OchreFinishSet.new()
	s.cfg = OchreFinish.table()
	s.call("_layout")
	var rho: float = OchrePit.RIM_RHO + 4.0
	while rho > OchrePit.POND_R:
		var th: float = s.path_th(rho)
		print("[probe] rho %5.1f  %3.0f m along  ground %7.2f  bed %7.2f  water %7.2f  17 m aside %7.2f" % [rho, s.metres_at(rho),
			float(s.ground(th, rho)[0]), float(s.call("_base_y", th, rho)), (s.call("_water_point", rho) as Vector3).y, float(s.ground(th + 17.0 / (rho * OchrePit.squash(th)), rho)[0])])
		rho -= DevHooks.get_f("ochre-finish-probe", 4.0)
	s.free()
