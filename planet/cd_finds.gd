class_name CdFinds
extends Node3D
## [tunes] CDs in the rubble: now and then a cleaned hex turns up an old CD in a cracked jewel
## case (only where junk was, never out of thin air). Walk over it to pick it up: the song joins
## the CD player and the shuffle (Tunes.grant, toast "New CD: <song> by <artist>").
## - Each planet's CDs are found on that planet (data/songs.json found_on); songs without an MP3
##   never drop.
## - A bit rarer than ordinary finds, with a pity counter so every CD turns up in time: the chance
##   grows with each cleaned hex since the last CD and is certain after cd_find.guarantee_hexes.
## - A CD left lying stays where it surfaced (flags.songs.pending) until Lumi picks it up.
## - Scratched CDs: rarer still, 5-10 per planet, of songs you don't own yet (other planets'
##   first; never an owned one, skipped when none qualify). Picking one up asks "Play now?" or
##   keeps it in the CD case (ui/scratched_cd_ui.gd). It plays once, then breaks.
## State: GameState.flags.songs {found, pity, pending: {song id or "s:"+id: {hub, hex, planet,
## scratched}}, scratch_left: {planet: n}, scratch_cool, scratched (held), plays}.

const PICK_R: float = 1.7
## [v10snd] The first CD (owner: "the first song should play when you find a cd in the rubble close
## by at the start"; 24 Dec: the radio has the main theme, "and then you find another song after like
## 5 mins of playing"): after first_cd.after_s of play (flags.songs.first_s) the next trash Lumi scoops
## by the start pad has it under it. It glints there for FIRST_LOOK_S, then flies to him, so nobody
## walks past it: Tunes.find_first_cd() plays its song at once and says how to play CDs at will.
## In a save from before 24 Dec it already lies in a hex (flags.songs.pending) and stays there: coming
## within FIRST_PICK_R picks it up.
const FIRST_KEY: String = "first:"
const FIRST_PICK_R: float = 2.4
const FIRST_MIN_M: float = 5.0
const FIRST_RINGS: int = 5
const FIRST_LOOK_S: float = 1.2
const FIRST_DISC_UP: float = 0.4  # where its glint and sparkles sit over the spot
const FIRST_RAY_H: float = 3.2  # a short pale shaft (was a 9 m gold beam: see _first_guide_free)
const OFFSET := Vector3(-0.9, 0.04, 1.1)

var world: Node
var rng := RandomNumberGenerator.new()
var _discs: Dictionary = {}  # song id -> Node3D
var _offered: Dictionary = {}  # a scratched disc asks once per approach
var _t: float = 0.0
var _spin: float = 0.0
var _first_t: float = 0.0
var _first_done: bool = false
var _first_wait: bool = false  # the first CD has not turned up yet
var _first_look: float = 0.0  # counts down while it glints, before it flies to Lumi
var _looked: bool = false
var _last_t: float = 5.0  # until the next look for CDs that nothing would turn up any more
var _first_show: float = 0.0  # 0..1: the first CD's shaft (0 during the opening checklist)


func _ready() -> void:
	name = "CdFinds"
	DevHooks.seed_rng(rng, "cd_finds")
	EventBus.hex_cleaned.connect(func(hid: int, _p: Vector3, _b: BigNum) -> void: on_hex_cleaned(hid))
	EventBus.junk_scooped.connect(_on_scooped)
	_restore.call_deferred()


# --- Rules (static) ----------------------------------------------------------------------

static func tuning() -> Dictionary:
	return Tunes.cfg().get("cd_find", {})


static func pending() -> Dictionary:
	var st: Dictionary = Tunes.st()
	if not (st.get("pending") is Dictionary):
		st["pending"] = {}
	return st["pending"]


static func pity() -> int:
	return int(Tunes.st().get("pity", 0))


## Chance that the next cleaned hex turns up a CD after `since` hexes without one.
static func chance(since: int) -> float:
	var c: Dictionary = tuning()
	if since + 1 >= int(c.get("guarantee_hexes", 18)):
		return 1.0
	return clampf(float(c.get("base_chance", 0.05)) + float(c.get("pity_step", 0.035)) * since, 0.0, 1.0)


## CDs that may drop here now: this planet's, not owned and not already lying in this district.
static func candidates(planet: String, hub: int) -> Array[String]:
	var out: Array[String] = []
	var pend: Dictionary = pending()
	# [treasures] CDs hidden at a base are found there, not in the rubble. One pass over the
	# hidden list: Treasures.cd_hidden walks the whole song table per call, and this runs on
	# every cleaned hex (O057: 3-5 ms a hex on Verdance).
	var hidden: Dictionary = {}
	for d: Dictionary in Treasures.cds(planet):
		hidden[str(d["cd"])] = true
	for id: String in Tunes.cds_left(planet):
		if hidden.has(id):
			continue
		var p: Variant = pend.get(id)
		if p is Dictionary and int((p as Dictionary).get("hub", -1)) == hub and str((p as Dictionary).get("planet", "")) == planet:
			continue
		out.append(id)
	return out


## One cleaned hex: maybe a CD (returns its id, or ""). Pure apart from the saved pity counter.
static func roll(planet: String, hub: int, r: float, pick: float) -> String:
	if not Tunes.first_cd_found() or float(GameState.stats.get("hexes_cleaned", 0.0)) < float(tuning().get("min_hexes", 4)):
		return ""
	var cand: Array[String] = candidates(planet, hub)
	if cand.is_empty():
		return ""
	var since: int = pity()
	if r >= chance(since):
		Tunes.st()["pity"] = since + 1
		return ""
	Tunes.st()["pity"] = 0
	return cand[clampi(int(pick * cand.size()), 0, cand.size() - 1)]


static func take(id: String) -> bool:
	if not Tunes.first_cd_found():
		return false
	pending().erase(id)
	if Tunes.is_secret(id):
		return false
	return Tunes.grant(id)


## Scratched CDs left to find on a planet (5-10, rolled the first time it is asked).
static func scratch_left(planet: String, r: float = 0.5) -> int:
	var st: Dictionary = Tunes.st()
	if not (st.get("scratch_left") is Dictionary):
		st["scratch_left"] = {}
	var d: Dictionary = st["scratch_left"]
	if not d.has(planet):
		var span: Array = Tunes.scratch_cfg().get("per_planet", [5, 10])
		d[planet] = int(roundf(lerpf(float(span[0]), float(span[1]), clampf(r, 0.0, 1.0))))
	return int(d[planet])


## One cleaned hex: maybe a scratched CD (its song id, or ""). Rare, with a few hexes' cooldown.
static func roll_scratched(planet: String, hub: int, r: float, pick: float) -> String:
	var c: Dictionary = Tunes.scratch_cfg()
	var st: Dictionary = Tunes.st()
	if not Tunes.first_cd_found() or float(GameState.stats.get("hexes_cleaned", 0.0)) < float(c.get("min_hexes", 12)):
		return ""
	var cool: int = int(st.get("scratch_cool", 0))
	if cool > 0:
		st["scratch_cool"] = cool - 1
		return ""
	if scratch_left(planet, pick) <= 0 or r >= float(c.get("chance", 0.025)):
		return ""
	var cand: Array[String] = []
	for id: String in Tunes.scratch_candidates(planet):
		if not pending().has("s:" + id):
			cand.append(id)
	if cand.is_empty():
		return ""  # nothing you don't own yet: skip, and keep the quota
	(st["scratch_left"] as Dictionary)[planet] = scratch_left(planet) - 1
	st["scratch_cool"] = int(c.get("cooldown_hexes", 6))
	return cand[clampi(int(pick * cand.size()), 0, cand.size() - 1)]


# --- Live --------------------------------------------------------------------------------

func on_hex_cleaned(hid: int) -> void:
	if world == null or world.get("field") == null:
		return
	# [v10snd] The first CD can't be missed: its hex coming clean (a robot, the 95% sweep) gives it too.
	for id: String in _discs.keys():
		var fp: Variant = pending().get(id)
		if id.begins_with(FIRST_KEY) and fp is Dictionary and int((fp as Dictionary).get("hex", -1)) == hid:
			_take_first(id)
	var planet: String = SolarSystem.current_id()
	var id: String = roll(planet, GameState.current_hub, rng.randf(), rng.randf())
	if id != "":
		pending()[id] = {"hub": GameState.current_hub, "hex": hid, "planet": planet}
		_show(id, hid, true)
		return
	id = roll_scratched(planet, GameState.current_hub, rng.randf(), rng.randf())
	if id != "":
		pending()["s:" + id] = {"hub": GameState.current_hub, "hex": hid, "planet": planet, "scratched": true}
		_show("s:" + id, hid, true)


## Crews can finish a planet while Lumi is elsewhere, and no hex he cleans is left to turn up its last
## CDs. With no more hexes than one CD may need, those still in the ground come up near him.
func _bring_up_last() -> void:
	var so: SliceOrbit = world.get("orbit") as SliceOrbit
	var sm: SiteManager = so.globe.site_manager if so and so.globe else null
	if sm == null or not Tunes.first_cd_found() or (so.sites and so.sites.hop and so.sites.hop.flying):
		return
	var n: Vector2i = sm.live_counts()
	if n.y == 0 or n.y - n.x > int(tuning().get("guarantee_hexes", 18)):
		return
	var planet: String = SolarSystem.current_id()
	var taken: Array[int] = []
	for id: String in Tunes.cds_left(planet):
		if _discs.has(id) or Treasures.cd_hidden(planet, id):
			continue  # one that turned up before but whose disc is gone from the ground comes up again
		var hid: int = _clean_hex_near((world.get("patch") as Node3D).global_position, taken)
		if hid < 0:
			return
		taken.append(hid)
		pending()[id] = {"hub": GameState.current_hub, "hex": hid, "planet": planet}
		_show(id, hid, true)


func _clean_hex_near(at: Vector3, taken: Array[int]) -> int:
	var f: SphereField = world.field
	var best: int = -1
	var best_d: float = INF
	for rings: int in [FIRST_RINGS, FIRST_RINGS * 3]:  # farther only when he stands in a town or by the sea
		for c: int in f.grid.cells_around(f.grid.cell_at(at), rings):
			var d: float = f.hex_center(c).distance_to(at)
			if d > FIRST_MIN_M and d < best_d and f.is_clean(c) and f.hex_hub[c] == 0 and not f.is_water(c) \
					and not c in taken and spot(c).distance_to(f.hex_center(c)) < 6.0:
				best = c
				best_d = d
		if best >= 0:
			break
	return best


func _restore() -> void:
	if not Tunes.first_cd_found() or world == null or world.get("field") == null:
		return
	var planet: String = SolarSystem.current_id()
	for id: Variant in pending().keys():
		var p: Dictionary = pending()[id]
		var song := str(id).trim_prefix("s:")
		if Tunes.is_found(song) or Tunes.is_secret(song):
			pending().erase(id)
			continue
		if int(p.get("hub", -1)) == GameState.current_hub and str(p.get("planet", "")) == planet:
			var hid: int = int(p.get("hex", -1))
			if hid >= 0 and hid < world.field.hex_count() and world.field.is_clean(hid) and not str(id).begins_with(FIRST_KEY):
				_show(str(id), hid, false)


## [v10snd] Puts the first CD out (a new game, or a save that has not found it yet) on the start
## planet's first base.
func _place_first() -> void:
	var song: String = Tunes.first_cd_id()
	if song != "" and Tunes.first_cd_found() and bool(Tunes.st().get("card_due", false)):
		_show_card(Tunes.first_cd_text(song))  # found, then saved before its card could show
		return
	if song == "" or Tunes.first_cd_found() or GameState.current_hub != 0 \
			or SolarSystem.current_id() != str(Tunes.first_cd_cfg().get("planet", "verdance")):
		return
	var key: String = FIRST_KEY + song
	var hid: int = -1
	for old: Variant in pending().keys():  # a save whose first CD lay out with another song
		if str(old).begins_with(FIRST_KEY) and str(old) != key:
			pending()[key] = pending()[old]
			pending().erase(old)
	var p: Variant = pending().get(key)
	if p is Dictionary and int((p as Dictionary).get("hub", -1)) == 0:
		hid = int((p as Dictionary).get("hex", -1))
	if hid < 0 or hid >= world.field.hex_count():
		_first_wait = true
		return
	if world.field.is_clean(hid):  # its hex came clean: given, never lost
		_give_first()
		return
	_show(key, hid, false)


func _give_first() -> void:
	_first_wait = false
	pending().erase(FIRST_KEY + Tunes.first_cd_id())
	Tunes.st().erase("first_s")
	if Tunes.find_first_cd():
		Audio.play("find_rare", 1.0, -6.0)  # [finds]
		_show_card(Tunes.first_cd_text(Tunes.first_cd_id()))


## Lumi scooped a piece of trash: once its time has come, the first CD lay under it.
func _on_scooped(_type_id: String, at: Vector3) -> void:
	if not _first_wait or not first_due() or Tunes.first_cd_found() or not (world.field is SphereField) \
			or GameState.current_hub != 0 or SolarSystem.current_id() != str(Tunes.first_cd_cfg().get("planet", "verdance")):
		return
	_first_wait = false
	_first_look = FIRST_LOOK_S
	var key: String = FIRST_KEY + Tunes.first_cd_id()
	var hid: int = world.field.grid.cell_at(at)
	pending()[key] = {"hub": 0, "hex": hid, "planet": SolarSystem.current_id(), "first": true}
	Tunes.st().erase("first_s")
	print("[tunes] the first CD turns up at %.1f min" % (float(GameState.stats.get("time_played", 0.0)) / 60.0))
	_show(key, hid, true, _ahead(at))


## On the ground just in front of Lumi, where he scoops; his own spot when something solid is there.
func _ahead(at: Vector3) -> Vector3:
	var patch: Patch = world.get("patch") as Patch
	if patch == null:
		return at
	var g: Vector3 = TargetReach.for_world(world, true).open_spot((at + patch.forward() * 2.0).normalized())
	return g if g.distance_to(at) < 4.0 else at


## Seconds played while the first CD had not turned up yet (saved).
static func first_s() -> float:
	return float(Tunes.st().get("first_s", 0.0))


static func first_due() -> bool:
	return first_s() >= float(Tunes.first_cd_cfg().get("after_s", 0.0))


## [v10snd] The first CD is taken: it flies to Lumi in plain sight, then its song starts and a card
## with a CD picture says how to play it again (ui: _show_card). Given at once if Lumi is gone.
func _take_first(id: String) -> void:
	if not _discs.has(id):
		return
	var n: Node3D = _discs[id]
	_discs.erase(id)
	pending().erase(id)
	var song: String = Tunes.first_cd_id()
	var patch: Node3D = world.get("patch") as Node3D
	var land: Callable = func() -> void:
		if is_instance_valid(n):
			Vfx.burst("sparkle", n.global_position, Color(0.8, 0.95, 1.0), 1.0)
			n.queue_free()
		if Tunes.find_first_cd():
			Audio.play("find_rare", 1.0, -6.0)  # [finds] the motif's first notes (find_first_cd plays no sound of its own)
			_show_card(Tunes.first_cd_text(song))
	if patch == null or not is_inside_tree():
		land.call()
		return
	var from: Vector3 = n.global_position
	var up: Vector3 = from.normalized() if world.field is SphereField else Vector3.UP
	var tw: Tween = create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(n) and is_instance_valid(patch):
			var to: Vector3 = patch.global_position + up * 0.9
			n.global_position = from.lerp(to, k) + up * sin(PI * k) * 1.6  # an arc up and into his chest
			n.scale = Vector3.ONE * lerpf(1.0, 0.3, k)
			_face_first(n), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(land)


## The first CD's card: a sleeve, song credit and replay controls.
const AlbumArt := preload("res://ui/album_art.gd")
var first_card_text: String = ""
var _waiting_card: CanvasLayer
var _card_label: Label
var _card_playing := false
var _card_layer: CanvasLayer  # the card on screen, and its fade in, wait and fade out
var _card_tween: Tween
var _card_bubble: ThoughtBubble


## This card has its own layer. The subtitle bar can look empty while the
## player is reading it, so defer new speech without interrupting a live line.
static func reading_first_card(slice: Node) -> bool:
	var music := slice.get("music") as Node if slice else null
	var card := music.get_node_or_null("CdFinds/FirstCdCard") as CanvasLayer if is_instance_valid(music) else null
	return card != null and card.visible


func _show_card(text: String) -> void:
	if is_instance_valid(_waiting_card) or is_instance_valid(_card_layer):
		return
	_restore()  # CDs lying in old saves wait until the first one has joined the collection.
	first_card_text = text
	Tunes.st()["card_due"] = true  # Continue can still owe it until the fade-in finishes.
	var layer := CanvasLayer.new()
	layer.name = "FirstCdCard"
	layer.layer = 24
	layer.hide()
	add_child(layer)
	_waiting_card = layer
	# The CD can arrive first in the very same frame. Stop its tween
	# as soon as a bubble opens, before either layer can be drawn.
	var talk := world.get_node_or_null("Banter") as Banter if world else null
	if talk and is_instance_valid(talk.bubble):
		_card_bubble = talk.bubble
		_card_bubble.visibility_changed.connect(_yield_card)
		layer.tree_exiting.connect(_unwatch_bubble)
	_reveal_card()


func _unwatch_bubble() -> void:
	if is_instance_valid(_card_bubble):
		_card_bubble.visibility_changed.disconnect(_yield_card)
	_card_bubble = null


func _card_blocked() -> bool:
	# Banter.at_once leaves chat_up false. The layer itself stays
	# visible until the very end of the last line's fade.
	if is_instance_valid(_card_bubble) and _card_bubble.visible:
		return true
	var bar := Subtitles.current
	if Subtitles.scene_up() or (is_instance_valid(bar) and bar.is_busy()):
		return true
	# Finds and goal notices use this same corner on small screens.
	return is_instance_valid(bar) and is_instance_valid(bar.pill()) and bar.pill().is_visible_in_tree()


## A scene can start while the card is up: it would lie over the faces in the shot. The card steps
## out of the way and its reading time stops until the scene is over.
func _yield_card() -> void:
	if not is_instance_valid(_card_layer) or _card_tween == null or not _card_tween.is_valid():
		return
	var away := _card_blocked()
	if _card_layer.visible == not away:
		return
	_card_layer.visible = not away
	if away:
		_card_tween.pause()
	else:
		_card_tween.play()


func _reveal_card() -> void:
	# The visible card holds new speech. Never wait on WREN's own queue.
	if _card_blocked():
		return
	var layer := _waiting_card
	_waiting_card = null
	var songs := Tunes.st()
	layer.show()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme()
	layer.add_child(root)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.055, 0.065, 0.92), Color(1, 1, 1, 0.14), 1, 12, 14))
	# [h4] Under the money in the left corner, never in the middle: it lay over Lumi and over the
	# first robot as it rolled out.
	pc.set_anchors_preset(Control.PRESET_TOP_LEFT)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE  # the card never takes a click meant for the world or a panel
	pc.add_child(hb)
	var pic := AlbumArt.photo()
	pic.texture = AlbumArt.sleeve(Tunes.first_cd_id())
	pic.custom_minimum_size = Vector2(68,68)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pic.visible = pic.texture != null
	hb.add_child(pic)
	var lab: Label = UITheme.label(first_card_text, 18, UITheme.CREAM)
	_card_label = lab
	Settings.bind_text(lab, func() -> String:
		_card_playing = Tunes.first_cd_playing(Tunes.first_cd_id())
		first_card_text = Tunes.first_cd_text(Tunes.first_cd_id())
		return first_card_text)
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var room := get_viewport().get_visible_rect().size.x
	lab.custom_minimum_size = Vector2(clampf(room * 0.3 - 110.0, 190.0, 270.0), 0)
	pc.position = _card_corner()
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(lab)
	root.modulate.a = 0.0
	var tw: Tween = layer.create_tween()
	_card_layer = layer
	_card_tween = tw
	tw.tween_property(root, "modulate:a", 1.0, 0.3)
	tw.tween_callback(func() -> void: songs.erase("card_due"))
	tw.tween_interval(8.0)
	tw.tween_property(root, "modulate:a", 0.0, 0.8)
	tw.tween_callback(layer.queue_free)


## [h4] The card's place: just below the HUD's money corner, inside its frame.
func _card_corner() -> Vector2:
	var corner: Control = world.hud.get("_top_left") as Control if world and world.get("hud") else null
	if corner == null or not corner.is_inside_tree():
		return Vector2(HudReadable.SAFE, 130.0)
	return corner.get_global_rect().position + Vector2(HudReadable.SAFE, maxf(130.0, corner.get_combined_minimum_size().y))


## Where the first CD lies now (target audit); Vector3.INF when it is not out.
func first_spot() -> Vector3:
	for id: String in _discs:
		if id.begins_with(FIRST_KEY):
			return (_discs[id] as Node3D).global_position
	return Vector3.INF


## Where a CD turns up in hex hid.
## [v4world] Owner playtest 3 #55: on the globe the offset lies in the hex's own ground frame and
## the disc goes to the nearest reachable open ground (TargetReach): never inside a building, a
## lake, a collider or on steep ground.
func spot(hid: int, scratched: bool = false) -> Vector3:
	var off: Vector3 = OFFSET if not scratched else Vector3(1.0, 0.04, -0.8)
	if not (world.field is SphereField):
		return world.field.hex_center(hid) + off
	var t: TargetReach = TargetReach.for_world(world, true)
	var c: Vector3 = world.field.hex_center(hid)
	var fr: Basis = SphereGrid.frame(c.normalized())
	var g: Vector3 = t.open_spot((c + fr.x * off.x + fr.z * off.z).normalized())
	return g + g.normalized() * off.y


func _show(id: String, hid: int, fresh: bool, at: Vector3 = Vector3.INF) -> void:
	if _discs.has(id):
		return
	var scratched: bool = id.begins_with("s:")
	var node: Node3D = build_first_cd() if id.begins_with(FIRST_KEY) else build_cd(scratched)
	node.add_to_group("film_hide")  # [v11film] not in the opening film (Intro hides the group)
	add_child(node)
	var pos: Vector3 = at if at.is_finite() else spot(hid, scratched)
	if id.begins_with(FIRST_KEY):  # on top of the junk of its hex, not under it
		pos += (pos.normalized() if world.field is SphereField else Vector3.UP) * 0.3
	node.global_position = pos
	node.rotation.y = rng.randf() * TAU
	if world.field is SphereField:  # [v4world] upright on the round ground
		var up: Vector3 = pos.normalized()
		node.global_transform = Transform3D(Basis(up, node.rotation.y) * SphereGrid.frame(up), pos)
		var dep: Node3D = world.get("depot") as Node3D
		if id.begins_with(FIRST_KEY) and dep != null:  # its face tips toward the yard
			var to: Vector3 = dep.global_position - pos
			to -= up * to.dot(up)
			if to.length() > 0.5:
				to = to.normalized()
				node.global_transform = Transform3D(Basis(up.cross(to), up, to), pos)
	_discs[id] = node
	print("[tunes] CD in the rubble: %s at hex %d%s" % [id, hid, "" if fresh else " (still there)"])
	if fresh:
		Vfx.burst("sparkle", pos + Vector3(0, 0.3, 0), Color(0.75, 0.9, 1.0), 0.6)
		Audio.play("detector", 1.25, -18.0)  # [v4calm] softer
		if id.begins_with(FIRST_KEY):
			return  # its card says it all in a moment
		var line := tr("A scratched CD lay under the trash.") if scratched else tr("An old CD lay under the trash.")
		if not Subtitles.cut(line, "hint") and Once.take("toast_cd_rubble"):  # [v4calm] the first one the bar can show
			EventBus.toast.emit(line, "hint")


func _process(delta: float) -> void:
	_spin += delta
	_yield_card()
	# [v11film] Hidden while the opening film plays: the first CD's ray of gold light stood over
	# the yard in the crash shots, like part of the crash. (A rewatch stops this node: Intro hides
	# the "film_hide" group itself then.)
	var it: Variant = world.get("intro") if world else null
	var film: bool = it is Intro and (it as Intro).busy()
	for id: String in _discs:
		var n: Node3D = _discs[id]
		n.visible = not film
		var glint: OmniLight3D = n.get_node_or_null("Glint") as OmniLight3D
		var quiet: bool = false
		if id.begins_with(FIRST_KEY):
			_face_first(n)
			quiet = not _first_guide_free()
			_first_show = move_toward(_first_show, 0.0 if quiet else 1.0, delta / 1.5)
			var ray: MeshInstance3D = n.get_node_or_null("Face/Ray") as MeshInstance3D
			if ray:
				ray.visible = _first_show > 0.001
				(ray.material_override as ShaderMaterial).set_shader_parameter("show", _first_show)
		if glint:
			glint.light_energy = (0.5 + 0.35 * maxf(0.0, sin(_spin * 2.4 + float(id.length())))) * (0.35 if quiet else 1.0)
	_t += delta
	if _t < 0.12 or world == null:
		return
	var step: float = _t
	_t = 0.0
	# The song can start after WREN finishes or pause while the card is up.
	if is_instance_valid(_card_label) and _card_playing != Tunes.first_cd_playing(Tunes.first_cd_id()):
		_card_playing = not _card_playing
		first_card_text = Tunes.first_cd_text(Tunes.first_cd_id())
		_card_label.text = first_card_text
	var patch: Node3D = world.get("patch") as Node3D
	if patch == null:
		return
	if not _first_done:  # [v10snd] once the world is up (the bin stands, nothing is still building)
		var ld: Node = get_node_or_null("/root/Loader")
		if world.get("depot") is Node3D and not (ld != null and ld.has_method("busy") and bool(ld.call("busy"))):
			_first_done = true
			_place_first()
	if not _looked and DevHooks.has("cd-look") and first_spot() != Vector3.INF:
		_looked = true
		_dev_look(DevHooks.get_f("cd-look", 9.0))
	var d: Node = Tunes.director()
	if d and d.get("listener") == null:
		d.set("listener", patch)
	if film or (world.has_method("any_modal_open") and world.any_modal_open()) \
			or (world.has_method("any_screen_open") and world.any_screen_open()):
		return  # A scratched-disc decision must not open over Juno's settings, the map or the rocket's list.
	if _waiting_card:
		_reveal_card()
	if _first_wait and not Tunes.first_cd_found():
		Tunes.st()["first_s"] = first_s() + step
		if first_s() >= 2.0 * float(Tunes.first_cd_cfg().get("after_s", 0.0)):  # no scoop here for as long again
			_give_first()  # (an old save with the base all clean): given, never lost
	_last_t -= 0.12
	if _first_done and _last_t <= 0.0:
		_last_t = 5.0
		_bring_up_last()
	for id: String in _discs.keys():
		var n: Node3D = _discs[id]
		var distance := n.global_position.distance_to(patch.global_position)
		if id.begins_with("s:"):
			var song_id := id.trim_prefix("s:")
			# The saved spot belongs to the disc until it enters the case or
			# actually starts. "Leave it" just waits for another approach.
			if not pending().has(id) or Tunes.is_found(song_id):
				pending().erase(id)
				_offered.erase(id)
				_discs.erase(id)
				n.queue_free()
			elif distance >= PICK_R + 0.3:
				_offered.erase(id)
			elif distance < PICK_R and not _offered.has(id):
				_offered[id] = true
				_take_scratched(song_id)
				return  # never replace the open choice with a neighbouring find
			continue
		var first: bool = id.begins_with(FIRST_KEY)
		if first:  # a sparkle now and then
			_first_t += 0.12
			if _first_t > 2.5 and _first_guide_free():
				_first_t = 0.0
				Vfx.burst("sparkle", n.to_global(Vector3(0, FIRST_DISC_UP, 0)), Color(0.86, 0.93, 1.0), 0.5)
		if first and _first_look > 0.0:
			_first_look -= step
			if _first_look <= 0.0:
				_take_first(id)
			continue
		if distance < (FIRST_PICK_R if first else PICK_R):
			_discs.erase(id)
			Vfx.burst("sparkle", n.global_position + Vector3(0, 0.4, 0), Color(0.8, 0.95, 1.0), 0.8)
			if first:
				_discs[id] = n  # still his until it has flown in
				_take_first(id)
				continue
			n.queue_free()
			take(id)


func _take_scratched(song_id: String) -> void:
	var ui: Node = world.get_node_or_null("ScratchedCdUI") if world else null
	if ui and ui.has_method("ask"):
		ui.call("ask", song_id)
	elif not Tunes.hold(song_id):
		EventBus.toast.emit(tr("Your CD case is full."), "info")


## [v10snd] The first CD as the player sees it (the jewel case, even at 2.2x, was lost among the
## junk from the game camera): a big CD at head height, its flat side always to the camera, self-lit,
## dark-rimmed so it stands out against pale litter, bobbing, in a ray of gold light. Gold, not the
## guide's purple: it is a find, not the next step. No collider.
static func build_first_cd() -> Node3D:
	var root := Node3D.new()
	root.name = "CD"
	# The find itself: a real CD in its cracked case, propped on the trash with its face tipped
	# toward the yard (local +Z; _show turns that to the bin), so it catches the light. Settler
	# hardware colours: a cream label, a graphite tray, one small orange mark. (It was a 1.2 m
	# bullseye of blue, pink and orange rings hovering at head height and turning to the camera.)
	var prop: Node3D = build_cd(false, true)
	prop.name = "Prop"
	prop.rotation_degrees = Vector3(52, 0, 0)
	prop.position = Vector3(0, 0.16, 0)
	var own: Node = prop.get_node_or_null("Glint")
	if own:
		prop.remove_child(own)
		own.free()
	root.add_child(prop)
	var face := Node3D.new()  # turned to the camera every frame (_face_first): the shaft only
	face.name = "Face"
	root.add_child(face)
	var q := QuadMesh.new()  # the shaft: a short strip of pale light over the CD, strongest at the foot
	q.size = Vector2(0.9, FIRST_RAY_H)
	q.center_offset = Vector3(0, FIRST_RAY_H * 0.5, -0.1)
	var mi := MeshInstance3D.new()
	mi.name = "Ray"
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = _ray_shader()
	mi.material_override = sm
	face.add_child(mi)
	var glint := OmniLight3D.new()  # the light it catches: cool, small, breathing (_process)
	glint.name = "Glint"
	glint.light_color = Color(0.86, 0.93, 1.0)
	glint.light_energy = 0.6
	glint.omni_range = 2.2
	glint.position = Vector3(0, FIRST_DISC_UP, 0.15)
	root.add_child(glint)
	return root


## Dev: --cd-look[=M] (a rendered orbit run): once the first CD is out, stands Lumi M metres from
## it on the bin's side, facing it, for frames of how it reads from the yard.
func _dev_look(m: float) -> void:
	var so: Object = world.get("orbit") as Object
	var p: Patch = world.get("patch") as Patch
	var dep: Node3D = world.get("depot") as Node3D
	if so == null or p == null or dep == null:
		return
	var at: Vector3 = first_spot()
	var up: Vector3 = at.normalized()
	var away: Vector3 = dep.global_position - at
	away = (away - up * away.dot(up)).normalized()
	var stand: Vector3 = so.globe.terrain.ground((at + away * m).normalized())
	var fwd: Vector3 = at - stand
	fwd = (fwd - up * fwd.dot(up)).normalized()
	p.place_on_sphere(stand, fwd)
	if so.get("cam") != null and so.cam.has_method("reset_frame"):
		so.cam.call("reset_frame", fwd)
	print("[tunes] --cd-look: Lumi %.1f m from the first CD" % stand.distance_to(at))


## One guide at a time. During the opening checklist ("Fix the workbench", scoop, the bin...) the
## amber beam is the only thing that says "go here": the first CD stands a few metres from the
## workbench, and its 9 m gold ray was brighter than the beam by day and read as the next step.
## Until the checklist is done the CD is a disc with a low glint: no shaft, no sparkles. After it
## the shaft comes up, short and pale.
func _first_guide_free() -> bool:
	var tut: Variant = world.get("tutorial") if world else null
	return not (tut is Tutorial) or (tut as Tutorial).done()


## Turns the first CD's face to the camera (about the ground's up) and bobs the disc.
func _face_first(n: Node3D) -> void:
	var face: Node3D = n.get_node_or_null("Face") as Node3D
	var cam: Camera3D = get_viewport().get_camera_3d()
	if face == null or cam == null:
		return
	var up: Vector3 = n.global_basis.y.normalized()
	var to: Vector3 = cam.global_position - n.global_position
	to -= up * to.dot(up)
	if to.length() > 0.05:
		to = to.normalized()
		face.global_basis = Basis(up.cross(to), up, to).scaled(n.scale)



static var _ray: Shader
static func _ray_shader() -> Shader:
	if _ray == null:
		_ray = Shader.new()
		_ray.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float show = 0.0;  // 0 while the opening checklist runs, then fades in
void fragment() {
	float side = 1.0 - abs(UV.x - 0.5) * 2.0;
	float up = UV.y;  // 1 at the foot
	// Pale, cool light, as off a disc: amber is the guide beam's colour (the one next step) and
	// nothing else in the world wears it.
	ALBEDO = vec3(0.8, 0.93, 1.0);
	float core = smoothstep(0.0, 0.7, side) * 0.55 + smoothstep(0.55, 1.0, side) * 0.45;  // a brighter middle
	ALPHA = 0.62 * show * core * up * smoothstep(2.0, 6.0, length(VERTEX));  // fades out near the camera: never a white screen
}
"""
	return _ray


## A bonus disc slips out of the curiosity and arcs into Lumi's chest.
## Visual only. Its saved source flag survives even without the audio file.
static func reveal_bonus(prop: Node3D, patch: Node3D, height: float) -> void:
	var up := OrbitUp.up(prop.global_position)
	var origin := prop.global_position + up * height
	Audio.play("cd_case" if Audio.has_sound("cd_case") else "find_rare", 1.0, -6.0)
	Vfx.burst("sparkle", origin, Color(0.8, 0.95, 1.0), 0.7)
	if Settings.reduced_motion:
		return
	var cd := build_cd()
	prop.add_child(cd)
	cd.global_position = origin
	var tw := cd.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(patch):
			return
		cd.global_position = origin.lerp(patch.global_position + up * 0.9, t) + up * sin(PI * t) * 1.2
		cd.rotation = Vector3(0.7, TAU * t, 0.25)
		cd.scale = Vector3.ONE * (1.0 - 0.85 * smoothstep(0.65, 1.0, t)), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(cd.queue_free)


## A CD in a cracked jewel case, lying half out of it in the dirt. Scratched: a duller, greyer
## disc with a pale, worn label.
static func build_cd(scratched: bool = false, first: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "CD"
	var case_mat := StandardMaterial3D.new()
	case_mat.albedo_color = Color(0.82, 0.86, 0.9, 0.35)
	case_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	case_mat.roughness = 0.15
	case_mat.metallic_specular = 0.8
	var tray := DecorProps.paint(Color(0.08, 0.08, 0.09) if not first else Color("2b2d30"), 0.6 if not first else 0.45)
	var disc := DecorProps.paint(Color(0.86, 0.88, 0.92) if not scratched else Color(0.6, 0.6, 0.62), 0.12 if not scratched else 0.55, 0.95 if not scratched else 0.5)
	var label := DecorProps.paint((Color(0.95, 0.62, 0.22) if not first else Color("d9d2c4")) if not scratched else Color(0.62, 0.58, 0.52), 0.5 if not scratched else 0.85)
	var hub := DecorProps.paint(Color(0.92, 0.94, 0.97, 0.6), 0.2)
	var s: float = 1.9 if not first else 2.7  # a real CD is tiny next to Lumi; a little larger so it reads (the first one from the yard)
	var case_ := Node3D.new()
	case_.rotation_degrees = Vector3(0, 0, 4)
	root.add_child(case_)
	case_.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.142, 0.006, 0.125) * s), tray, Vector3(0, 0.003 * s, 0)))
	# The lid, cracked: two panes at a slight angle.
	case_.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.142, 0.004, 0.07) * s), case_mat, Vector3(0, 0.009 * s, -0.03 * s), Vector3(3, 0, 0)))
	case_.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.142, 0.004, 0.052) * s), case_mat, Vector3(0.004 * s, 0.013 * s, 0.037 * s), Vector3(-9, 4, 0)))
	# The disc slid half out, tipped onto the dirt.
	var d := Node3D.new()
	d.position = Vector3(0.07 * s, 0.012 * s, 0.01 * s)
	d.rotation_degrees = Vector3(0, 0, -7)
	root.add_child(d)
	d.add_child(EggProps.mesh(ProcMesh.cyl(0.06 * s, 0.06 * s, 0.0024 * s, 32), disc))
	d.add_child(EggProps.mesh(ProcMesh.cyl(0.052 * s, 0.052 * s, 0.0026 * s, 28), label, Vector3(0, 0.0003 * s, 0), Vector3.ZERO, Vector3(1, 1, 1)))
	d.add_child(EggProps.mesh(ProcMesh.cyl(0.019 * s, 0.019 * s, 0.003 * s, 16), hub))
	if first:  # the one colour on it: a small service-orange mark on the cream label
		d.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.03, 0.0008, 0.008) * s), DecorProps.paint(Color("d9772b"), 0.5), Vector3(0, 0.0018 * s, 0.035 * s)))
	var glint := OmniLight3D.new()
	glint.name = "Glint"
	glint.light_color = Color(0.8, 0.92, 1.0)
	glint.light_energy = 0.6 if not scratched else 0.3
	glint.omni_range = 1.4
	glint.position = Vector3(0, 0.35, 0)
	root.add_child(glint)
	return root
