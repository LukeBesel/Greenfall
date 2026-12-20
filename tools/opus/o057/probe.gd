extends SceneTree
## O057 probe (dev only, never in startup). Boots the real game on a save where every planet has
## been landed on (--walk-planets --walk-planets-all), flies a route with the production launch
## path and, on each planet, measures (driver.gd):
##   - active frame cost (main-thread process + physics time per frame),
##   - one cell cleaned through the production path (SphereCrew.work_cell(c, 0.0)): its own cost,
##     each listener of the signals it fans out to, and the next frame against a matched control,
##   - the full-scan primitives a cell change invalidates (SiteManager.live_counts / planet_counts,
##     region_counts, SphereCells.clean_fraction),
##   - parked worlds: RemoteProgress.credit_elapsed and estimate_gain (the only per-second / per-view
##     work done for planets Lumi is not on).
## godot --headless --path . -s res://tools/opus/o057/probe.gd -- --orbit --no-intro --save-dir=NAME --o057-route=1,2,3,4,0
## Options: --o057-cells=N (single-cell samples, default 60), --o057-frames=N (default 300), --o057-seed=S (57).

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o057/driver.gd") as GDScript).new()
		root.add_child(d)
	return false
