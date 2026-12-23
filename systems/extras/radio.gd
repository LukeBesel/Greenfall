class_name Radio
extends Node3D
## [extras] The base radio, now a CD player ([tunes]), that plays the score's composed
## planet tracks (audio/music_tracks.gd via Audio.play_track; a restored planet plays the track's
## restored variant). Songs unlock as districts and planets are restored (data/radio.json), with a
## small toast. Picking a song loops it with no gaps until "Back to mood music" (Audio.stop_track).
## State: GameState.flags.radio = {unlocked: [track ids], song: "" (playing), planets: {theme id:
## best base level seen there}}. Pure rules are
## static (tests, the save round trip); the live node is the prop, its interactable and the
## unlock check.

const PATH: String = "res://data/radio.json"
## [camp] Built from the Hub tab (systems/camp/yard_builds.gd) and placed by the fence, well away
## from the workbench (they used to share the E prompt). Position: data/camp.json builds.radio.
const POS := Vector3(6.6, 0.0, 3.4)
const REACH: float = 1.6
## Verdance's landing deck starts with a radio on the floor and one CD in it (Tunes.radio_disc). The
## first base upgrade stands it beside the workbench, at the yard's "radio" anchor.
const FLOOR := Vector3(-4.56, 0.087, 5.96)
const FLOOR_YAW: float = 2.0
const LENGTH: float = 1.06
const EARSHOT_M: float = 20.0
const BENCH_OWN_M: float = 2.2  # this near the workbench, E is always the bench's

static var _cfg: Dictionary = {}

var world: Node
var _cone: Node3D
var _set: Node3D  # [camp] the radio itself, on its crate
var _cone2: Node3D  # [camp] the CD player's right speaker
var _anchor: Node3D  # [camp]
var starter: bool = false  # this yard's radio was already here
var _stand: Node3D
var _left: MeshInstance3D  # the radio that was left here
var _body: StaticBody3D
var _dial: MeshInstance3D
var _dial_mat: StandardMaterial3D
var _t: float = 0.0
var _check_t: float = 0.0
var _note_t: float = 0.0


# --- Rules (static) ---------------------------------------------------------------------

static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


static func songs() -> Array:
	return cfg().get("songs", [])


static func song(id: String) -> Dictionary:
	for s: Dictionary in songs():
		if str(s["id"]) == id:
			return s
	return {}


## True in the yard whose radio was there before Lumi (Verdance's landing deck).
static func left_here() -> bool:
	return GameState.current_hub == 0 and SolarSystem.current_id() == "verdance" and Tunes.radio_disc() != ""


static func beside_bench() -> bool:
	return int(GameState.world.get("hub_level", 1)) >= 2 and left_here()


static func st() -> Dictionary:
	var v: Variant = GameState.flags.get("radio")
	if not (v is Dictionary):
		v = {"unlocked": [], "song": ""}
		GameState.flags["radio"] = v
	var d: Dictionary = v
	if not (d.get("unlocked") is Array):
		d["unlocked"] = []
	return d


static func districts_l5() -> int:
	var n: int = 0
	for k: Variant in GameState.districts:
		var d: Variant = GameState.world if int(k) == GameState.current_hub else GameState.districts[k]
		if d is Dictionary and int((d as Dictionary).get("hub_level", 1)) >= 5:
			n += 1
	return n


## Display title of a song (English; tr() it where shown).
static func title(id: String) -> String:
	var t: String = Audio.music_track_title(id) if Audio.has_method("music_track_title") else ""
	return t if t != "" else id


static func planets() -> Dictionary:
	if not (st().get("planets") is Dictionary):
		st()["planets"] = {}
	var p: Dictionary = st()["planets"]
	for k: Variant in p:  # JSON loads ints back as floats
		p[k] = int(p[k])
	return p


## Notes the planet whose music is playing and the best base level reached there.
static func note_planet(theme: String, hub_level: int) -> void:
	if theme == "":
		return
	planets()[theme] = maxi(int(planets().get(theme, 0)), hub_level)


static func cond_value(c: Dictionary) -> float:
	match str(c.get("type", "")):
		"planet_seen":
			return 1.0 if planets().has(str(c.get("key", ""))) else 0.0
		"planet_level":
			return float(planets().get(str(c.get("key", "")), 0))
		"districts_l5":
			return float(districts_l5())
		"districts":
			return float(GameState.districts.size())
	return Achievements.value_of(c)


static func is_unlocked(id: String) -> bool:
	var s: Dictionary = song(id)
	if s.is_empty():
		return false
	return not s.has("cond") or id in (st()["unlocked"] as Array)


static func unlocked_count() -> int:
	var n: int = 0
	for s: Dictionary in songs():
		if is_unlocked(str(s["id"])):
			n += 1
	return n


## Unlocks every song whose condition now holds. Returns the new ids (in data order).
static func check_unlocks() -> Array[String]:
	var out: Array[String] = []
	var ul: Array = st()["unlocked"]
	for s: Dictionary in songs():
		var id: String = str(s["id"])
		if not s.has("cond") or id in ul:
			continue
		var c: Dictionary = s["cond"]
		if cond_value(c) >= float(c.get("target", 1.0)) - 0.000001:
			ul.append(id)
			out.append(id)
	GameState.stats["radio_songs"] = float(unlocked_count())
	return out


static func playing() -> String:
	return str(st().get("song", ""))


## Plays a song ("" = back to the mood music). False if it is still locked.
## [tunes] "shuffle" and the owner's songs (systems/tunes.gd ids) go to the CD player's songs.
static func play(id: String) -> bool:
	if id == Tunes.OFF and not Tunes.radio_open():
		id = ""  # stopping the landing radio must not keep the first CD's music away
	if id == Tunes.SHUFFLE or id == Tunes.OFF or not Tunes.song(id).is_empty() or (id == "" and Tunes.radio_mode() != ""):  # [tunes]
		if id != "" and id != Tunes.SHUFFLE and id != Tunes.OFF and not Tunes.play(id):
			return false
		if id == Tunes.SHUFFLE:
			if not Tunes.shuffle():
				return false
		elif id == Tunes.OFF:  # [v10snd] the radio's Stop
			Tunes.off()
		elif id == "":
			Tunes.stop()
		Audio.stop_track()
		st()["song"] = id
		if id != "" and id != Tunes.OFF:
			GameState.inc_stat("radio_plays")
		return true
	if id != "" and not is_unlocked(id):
		return false
	if Tunes.radio_mode() != "":
		Tunes.stop()  # [tunes]
	st()["song"] = id
	if id != "":
		Audio.play_track(id)
	else:
		Audio.stop_track()
	if id != "":
		GameState.inc_stat("radio_plays")
	return true


# --- Live node --------------------------------------------------------------------------

## Use the same player and reach point as the live E prompt. Opening the
## collection in another menu never grants access to a distant CD player.
func in_reach() -> bool:
	if not is_visible_in_tree() or not (starter or YardBuilds.built("radio")) or not is_instance_valid(world):
		return false
	if not is_instance_valid(_anchor) or not _anchor.is_visible_in_tree():
		return false
	var patch := world.get("patch") as Node3D
	return is_instance_valid(patch) and patch.is_inside_tree() and OrbitUp.ground_dist(_anchor.global_position, patch.global_position) < REACH


func in_earshot() -> bool:
	var patch := world.get("patch") as Node3D if is_instance_valid(world) else null
	return is_visible_in_tree() and is_instance_valid(patch) and patch.is_inside_tree() \
		and global_position.distance_to(patch.global_position) < EARSHOT_M


## Still lying on the deck, where Lumi found it.
func on_floor() -> bool:
	return starter and not YardBuilds.built("radio")


## Its model already stands on the console.
func is_tidy() -> bool:
	return _stand != null and _stand.visible


func setup(p_world: Node) -> void:
	world = p_world
	name = "Radio"
	starter = Radio.left_here()
	_build()
	position = YardBuilds.pos("radio", POS)
	rotation.y = deg_to_rad(float(YardBuilds.def("radio").get("yaw_deg", 180.0)))
	var anchor := Node3D.new()
	anchor.name = "RadioReach"
	world.add_child(anchor)
	anchor.global_position = position + Basis(Vector3.UP, rotation.y) * Vector3(1.0, 0, 0)  # in front of it
	_anchor = anchor
	if world.get("interactables") != null:
		(world.interactables as Interactables).register(anchor, REACH,
			func() -> String: return tr("E   Play the CD in the radio") if _untouched() else tr("E   CD player: %s") % (tr("stopped") if playing() == Tunes.OFF else (tr(title(playing())) if playing() != "" else tr("mood music"))),  # [camp] owner: it is a CD player
			_open_player,
			func() -> bool: return visible and not _bench_first())  # [camp] only once it's built
	set_built(YardBuilds.built("radio"), false)  # [camp]
	# Quietly catch up on songs earned before this build (no toast burst on load).
	_note_here()
	check_unlocks()
	var td: Node = Tunes.director()  # [tunes] the CD player's songs come from here
	if td:
		td.set("radio_source", self)
		td.set("listener", world.get("patch") as Node3D)
	_restore_selection()


## Restore the deck's own saved selection even while Lumi is elsewhere.
## This isn't a new button press and mustn't increment radio_plays.
func _open_player() -> void:
	if _untouched():
		play(Tunes.radio_disc())
	if (Tunes.radio_open() or Tunes.radio_disc_ready()) and world.has_node("TunesPicker"):
		Tunes.open_picker(world)
	else:
		ExtrasPanel.open_for(world, "radio")


## The workbench is close by, and E there belongs to it (its repair, then its upgrades). On the deck the
## radio lies on the way to it, so the bench has its whole reach; once the radio stands beside it, the
## bench has the ground near it and the radio answers in front of itself.
func _bench_first() -> bool:
	if not starter or not world.has_method("near_bench") or not bool(world.call("near_bench")):
		return false
	if on_floor():
		return true
	var at: Vector3 = (world.get("patch") as Node3D).global_position
	var to_bench := OrbitUp.ground_dist(world.call("bench_pos"), at)
	return to_bench < BENCH_OWN_M or to_bench < OrbitUp.ground_dist(_anchor.global_position, at)


## The one CD is still waiting to be played: no song on, and no CD of Lumi's own yet.
func _untouched() -> bool:
	return starter and playing() == "" and not Tunes.first_cd_found()


func _restore_selection() -> void:
	var saved := playing()
	var td := Tunes.director()
	var mode := ""
	if saved == Tunes.OFF or Tunes.can_play_anywhere(saved):
		mode = saved
	elif starter and saved == Tunes.radio_disc():
		mode = saved
	elif visible and Tunes.first_cd_found():
		if saved == Tunes.SHUFFLE or (Tunes.is_found(saved) and Tunes.has_file(saved)):
			mode = saved
		elif is_unlocked(saved):  # legacy synth radio saves
			Audio.play_track(saved)
	if td:
		td.call("set_radio", mode, true)


## [camp] Shows the radio once it's built (live: it drops onto its crate with a puff).
func set_built(on: bool, animate: bool) -> void:
	visible = on or starter
	if _anchor:
		_anchor.visible = visible
	_pose()
	if not on or not animate:
		return
	_restore_selection()
	# It drops along its own up onto the spot it stands on. (On the round world "y = 0" is not the
	# ground: the bought CD Player left its spot until the next load.)
	var rest: Vector3 = position
	position = rest + basis.y.normalized() * 1.4
	create_tween().tween_property(self, "position", rest, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	Vfx.burst("dust", rest, Color(0.7, 0.65, 0.6, 0.6), 1.0)
	Audio.play("clunk", 1.1, -6.0)


func _exit_tree() -> void:
	# The director outlives the scene. Release only this yard's references.
	var td := Tunes.director()
	if td and td.get("radio_source") != self:
		return
	Audio.stop_track()
	if td:
		td.set("radio_source", null)
		td.set("listener", null)
		if not Tunes.glim_music():
			td.call("set_radio", "", true)


func _process(delta: float) -> void:
	_t += delta
	var on: bool = playing() != ""
	if _cone:
		var beat: float = 0.5 + 0.5 * sin(_t * 9.0) if on else 0.0
		_cone.scale = Vector3.ONE * (1.0 + 0.06 * beat)
		if _cone2:  # [camp]
			_cone2.scale = _cone.scale
	if _dial_mat:
		_dial_mat.emission_energy_multiplier = (1.6 + 0.4 * sin(_t * 2.0)) if on else 0.7
	if starter and visible:
		_notes(delta)
	_check_t += delta
	if _check_t < 2.0:
		return
	_check_t = 0.0
	_note_here()
	for id: String in check_unlocks():
		EventBus.toast.emit(tr("New song on the radio: %s") % tr(title(id)), "reward")  # [v4calm] cut
		Audio.play("chime", 1.3, -8.0)


## A note drifts up now and then while this radio can be heard, like the jukebox's.
func _notes(delta: float) -> void:
	_note_t -= delta
	if _note_t > 0.0:
		return
	_note_t = 1.8
	var td := Tunes.director()
	if td and td.radio != "" and td.on_air() and not td.listening_paused and in_earshot():
		var up := global_basis.y.normalized()
		Vfx.float_text(global_position + up * (0.7 if on_floor() else 1.4), ["♪", "♫"][randi() % 2], Color(0.62, 0.86, 1.0), 0.8, 1.4)


func _note_here() -> void:
	var hb: Variant = world.get("hub") if world else null
	note_planet(Audio.get_planet_theme(), (hb as Hub).level if hb is Hub else int(GameState.world.get("hub_level", 1)))


## On the deck it is only the radio. Beside the workbench it stands on the CD console and is solid.
func _pose() -> void:
	if not starter:
		return
	var low := on_floor()
	_stand.visible = not low
	_left.position.y = 0.0 if low else 0.7
	for c: Node in _body.get_children():
		(c as CollisionShape3D).disabled = low


## The radio of the landing deck, the same model the opening film shows there. Its front is +Z.
func _build_left() -> void:
	_set.visible = false
	_left = MeshInstance3D.new()
	_left.name = "LeftRadio"
	_left.mesh = JunkLooks.kit_item("wave_radio", 0)
	_left.rotation.y = PI * 0.5
	_left.scale = Vector3.ONE * (LENGTH / _left.mesh.get_aabb().get_longest_axis_size())
	add_child(_left)
	_body = YardArt.solid(self, Vector3(0.8, 1.2, 1.0), Vector3(0, 0.6, 0), "RadioBody")
	_pose()


func _build() -> void:
	# [camp] Its own spot by the fence: a wooden crate with the radio on top (scaled up a little so
	# it reads from the camera), facing into the yard.
	var stand: MeshInstance3D = YardArt.radio_stand().mi(0.15, "Stand")  # [yard] kit console + speaker stacks
	add_child(stand)
	_stand = stand
	YardArt.set_powered(stand, true)  # only shows once built
	_set = Node3D.new()
	_set.position = Vector3(0, 0.7, 0)
	add_child(_set)
	if starter:
		_build_left()
		return
	# [camp] The CD player (owner): a chunky retro boombox. Front faces +X (the yard): two big
	# speakers, a CD tray in the middle with a disc behind smoked plastic, a lit display strip,
	# a row of chunky keys on top and a chrome carry handle.
	var shell: StandardMaterial3D = DecorProps.paint(Color(0.16, 0.17, 0.19), 0.45, 0.1)
	var face: StandardMaterial3D = DecorProps.paint(Color(0.68, 0.7, 0.72), 0.35, 0.6)
	var trim: StandardMaterial3D = DecorProps.paint(Color(0.86, 0.8, 0.66), 0.4, 0.2)
	var dark: StandardMaterial3D = DecorProps.paint(Color(0.05, 0.05, 0.06), 0.8)
	var chrome: StandardMaterial3D = Mats.metal("chrome")
	var w: float = 0.78
	var h: float = 0.38
	var d: float = 0.26
	_set.add_child(EggProps.mesh(ProcMesh.rounded_box(Vector3(d, h, w), 0.05, 3), shell, Vector3(0, h * 0.5, 0)))
	_set.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.012, h * 0.84, w * 0.94)), face, Vector3(d * 0.5 + 0.004, h * 0.5, 0)))
	# Speakers: dark cones in chrome rings, one each side; the left one pulses with the music.
	_cone = Node3D.new()
	_cone.position = Vector3(d * 0.5 + 0.012, h * 0.47, -w * 0.31)
	_set.add_child(_cone)
	_cone2 = Node3D.new()
	_cone2.position = Vector3(d * 0.5 + 0.012, h * 0.47, w * 0.31)
	_set.add_child(_cone2)
	for c: Node3D in [_cone, _cone2]:
		c.add_child(EggProps.mesh(ProcMesh.torus(0.118, 0.13, 24, 6), chrome, Vector3.ZERO, Vector3(0, 0, 90)))
		c.add_child(EggProps.mesh(ProcMesh.cyl(0.118, 0.118, 0.008, 24), dark, Vector3.ZERO, Vector3(0, 0, 90)))
		c.add_child(EggProps.mesh(ProcMesh.cyl(0.035, 0.035, 0.012, 14), trim, Vector3(0.004, 0, 0), Vector3(0, 0, 90)))
	# CD tray in the middle: a smoked window with a disc behind it, and an eject key.
	var smoke := StandardMaterial3D.new()
	smoke.albedo_color = Color(0.1, 0.12, 0.14, 0.55)
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.roughness = 0.1
	smoke.metallic = 0.3
	var disc: StandardMaterial3D = Mats.metal("chrome")
	_set.add_child(EggProps.mesh(ProcMesh.cyl(0.07, 0.07, 0.004, 28), disc, Vector3(d * 0.5 + 0.006, h * 0.55, 0), Vector3(0, 0, 90)))
	_set.add_child(EggProps.mesh(ProcMesh.cyl(0.012, 0.012, 0.006, 12), dark, Vector3(d * 0.5 + 0.008, h * 0.55, 0), Vector3(0, 0, 90)))
	_set.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.01, 0.17, 0.17)), smoke, Vector3(d * 0.5 + 0.014, h * 0.55, 0)))
	# Display strip under the tray (glows while a song plays) and the tape-deck-style keys on top.
	_dial_mat = Mats.lamp(Color(0.45, 0.95, 1.0), 0.8)
	_dial = EggProps.mesh(ProcMesh.box(Vector3(0.006, 0.035, 0.16)), _dial_mat, Vector3(d * 0.5 + 0.012, h * 0.2, 0))
	_set.add_child(_dial)
	for k: int in 5:
		_set.add_child(EggProps.mesh(ProcMesh.rounded_box(Vector3(0.06, 0.03, 0.06), 0.008, 2), trim if k != 2 else DecorProps.paint(Color(0.85, 0.25, 0.2), 0.4), Vector3(0.02, h + 0.012, -0.16 + k * 0.08)))
	# Carry handle: chrome bar on two posts.
	for z: float in [-w * 0.42, w * 0.42]:
		_set.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.04, 0.1, 0.04)), shell, Vector3(-0.04, h + 0.05, z)))
	_set.add_child(EggProps.strut(Vector3(-0.04, h + 0.1, -w * 0.42), Vector3(-0.04, h + 0.1, w * 0.42), 0.014, chrome))
