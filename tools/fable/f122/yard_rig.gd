extends RefCounted
## [F122] One far yard of the real Verdance globe with the game's own level rule round it:
## the real SiteManager (levels, built, save_state / load_state), the real HubPurpose._update_levels
## and HubPlan wake state, and a real SitePrefab (or the latched one) whose town is a stand-in that
## takes as long to build as the test says. Events are single letters so orders can be enumerated:
##   C  the yard's whole survey is cleaned (a crew or the keepers, wherever Lumi is)
##   A  Lumi arrives: the yard is his site and its town starts building
##   B  the town's build ends
##   W  the landmark is woken (the state part of HubPurpose.wake: HubPlan.wake, set_built, level 2)
##   T  the 3 s level tick (HubPurpose._update_levels)
##   S  save and load (SiteManager.save_state into a fresh SiteManager; HubPlan state is in GameState.orbit)
##   L  Lumi leaves: no site, the town is freed (SiteManager.free_hub)

const World := preload("res://systems/fable/f121/real_world.gd")


class Town extends Node3D:
	signal made
	var _made: bool = false
	var built_stage: int = 0


class Purpose extends HubPurpose:
	func landmark(_site: int) -> Dictionary:
		return {}

	func crew_summary(_i: int) -> Dictionary:
		return {"robots": 0}


var world: World
var sm: SiteManager
var purpose: Purpose
var yard: int
var prefab_script: GDScript
var prefab: SitePrefab
var towns: Array[Town] = []     # every town build started, in order
var builds_started: int = 0
var rebuilt_count: int = 0
var grow_toasts: Array[String] = []
var _host: Node


func _init(p_world: World, p_host: Node, p_yard: int, p_prefab: GDScript) -> void:
	world = p_world
	_host = p_host
	yard = p_yard
	prefab_script = p_prefab
	sm = SiteManager.new()  # its own, so every order starts from a new game's levels
	sm.set_process(false)
	world.globe.add_child(sm)
	sm.setup(world.globe, "verdance", world.globe.sites)
	purpose = Purpose.new()
	purpose.sm = sm
	purpose.planet = "verdance"
	EventBus.toast.connect(_on_toast)


func done() -> void:
	EventBus.toast.disconnect(_on_toast)
	_free_prefab()
	purpose.free()
	sm.free()


func _on_toast(text: String, _kind: String) -> void:
	if "level" in text:
		grow_toasts.append(text)


func run(order: String) -> void:
	for ch: String in order:
		match ch:
			"C": clean()
			"A": arrive()
			"B": finish_build()
			"W": wake()
			"T": purpose._update_levels()
			"S": save_load()
			"L": leave()


func clean() -> void:
	for c: int in sm.regions[yard]:
		if sm.cells.is_dirty(c):
			sm.cells.set_junk(c, 0.0)
			sm.cells.set_state(c, 1)


func arrive() -> void:
	purpose.site = yard
	if prefab != null:
		return
	prefab = prefab_script.new()
	prefab.planet_id = "verdance"
	prefab.stage = sm.levels[yard]
	prefab.builder = func(parent: Node3D, st: int, _r: float) -> Variant:
		var t := Town.new()
		t.built_stage = st
		parent.add_child(t)
		towns.append(t)
		builds_started += 1
		return t
	prefab.restyler = func(content: Node3D, st: int, _r: float) -> bool:
		for n: Node in content.get_children():
			if n is Town:
				(n as Town).built_stage = st
				return true
		return false
	prefab.rebuilt.connect(func() -> void: rebuilt_count += 1)
	sm.roots[yard].add_child(prefab)
	sm.prefabs[yard] = prefab
	prefab.build()  # not awaited: the town builds across frames, as in play


## Ends every town build in flight, oldest first.
func finish_build() -> void:
	for t: Town in towns:
		if is_instance_valid(t) and not t._made:
			t._made = true
			t.made.emit()


func wake() -> void:
	if HubPlan.woken(yard):
		return
	HubPlan.wake("verdance", yard)
	sm.set_built(yard)
	sm.set_level(yard, maxi(2, sm.levels[yard]))


func leave() -> void:
	purpose.site = -1
	finish_build()
	_free_prefab()


func _free_prefab() -> void:
	if prefab != null and is_instance_valid(prefab):
		prefab.free()
	prefab = null
	if sm.prefabs.size() > yard:
		sm.prefabs[yard] = null


func save_load() -> void:
	var saved: Dictionary = sm.save_state().duplicate(true)
	var here: bool = purpose.site == yard
	finish_build()
	_free_prefab()
	var next := SiteManager.new()
	next.set_process(false)
	world.globe.add_child(next)
	next.setup(world.globe, "verdance", world.globe.sites)
	next.load_state(saved)
	sm.free()
	sm = next
	purpose.sm = sm
	purpose._apply_saved()
	if here:
		arrive()  # Continue at the yard: its town builds again


## Town nodes alive under the prefab now (1 = one town; 2 = it stands twice).
func towns_standing() -> int:
	var n := 0
	for t: Town in towns:
		if is_instance_valid(t) and prefab != null and prefab.is_ancestor_of(t):
			n += 1
	return n


func shown_stage() -> int:
	for i: int in range(towns.size() - 1, -1, -1):
		if is_instance_valid(towns[i]) and prefab != null and prefab.is_ancestor_of(towns[i]):
			return towns[i].built_stage
	return 0


## Every order of the events in `must` (each once) that keeps every pair in `before` in order
## ("AW" = A happens before W).
static func orders(must: String, before: Array[String]) -> Array[String]:
	var out: Array[String] = []
	_permute("", must, before, out)
	return out


static func _permute(done_: String, left: String, before: Array[String], out: Array[String]) -> void:
	if left == "":
		out.append(done_)
		return
	for k: int in left.length():
		var ch := left[k]
		var ok := true
		for pair: String in before:
			if pair[1] == ch and pair[0] in left:
				ok = false
		if ok:
			_permute(done_ + ch, left.substr(0, k) + left.substr(k + 1), before, out)


static func with_ticks(order: String) -> String:
	var s := ""
	for ch: String in order:
		s += ch + "T"
	return s
