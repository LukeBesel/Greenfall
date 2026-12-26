extends CleanMark
## The Kettle Cup, the small story of Rime's marks: the crews slid kettles full of frozen tea over the ice at a
## target, base against base, and the last match was never finished. Each "Clean N%" step frees one more piece of it
## from the snow. This is what those pieces share; the pieces are kettle_*.gd, their lines data/planets/rime/marks.json.
##
## They stand beside the ploughed ways out of a base (RimeHubSite.LANES): level ground that no rock, drift or
## building of the base takes. The robots walk there too, so only what is as wide as a post is solid.

const Props := preload("res://planet/planets/rime/marks/kettle_props.gd")
const Road := preload("res://planet/planets/rime/jobs/roadmen_props.gd")

## The lane of the last match at Drill Camp: metres from the middle of the yard along the way in.
const LANE_FROM: float = 24.0
const LANE_TO: float = 39.0
const START: float = 24.6         # the first kettle stands here from 1% on
const TARGET: float = 36.0        # the middle of the rings
const LANE_HALF: float = 1.35
const ICE_LIFT: float = 0.05

var at: Transform3D               # its place: y up, +Z to whoever comes
var stage: Node3D                 # all of it, in at's frame
var body: Node3D                  # what comes up out of the snow, under stage


# --- Its place -------------------------------------------------------------------------------------------

## Beside one of the base's three ways: `out_m` metres from the middle of the yard, `side` metres from the middle of
## the way. It looks across the way and a little back to the yard; in the middle of the way (side 0) right back.
func lay(way: int, out_m: float, side: float, half: Vector2, back: float = 0.6) -> void:
	var a: float = RimeHubSite.LANES[way]
	var yaw: float = a + PI if side == 0.0 else a - signf(side) * (PI * 0.5 + back)
	at = beside(way, out_m, side, yaw)
	keep_free("place", at, half)


func beside(way: int, out_m: float, side: float, yaw: float) -> Transform3D:
	var a: float = RimeHubSite.LANES[way]
	return on_ground(sin(a) * out_m + cos(a) * side, cos(a) * out_m - sin(a) * side, yaw)


func stand_point() -> Variant:
	return at.origin


## Rows of a strip of ice along a way, a metre apart, over the snow: +Z outwards.
func strip(way: int, from: float, to: float, side: float) -> Array[Transform3D]:
	var rows: Array[Transform3D] = []
	var n: int = roundi(to - from)
	for k: int in n + 1:
		rows.append(beside(way, from + k, side, RimeHubSite.LANES[way]))
	# The snow has dents: the ice does not.
	var out: Array[Transform3D] = []
	for k: int in n + 1:
		var h: float = 0.0
		for j: int in [-1, 0, 1]:
			h = maxf(h, rows[clampi(k + j, 0, n)].origin.length())
		out.append(Transform3D(rows[k].basis, rows[k].origin.normalized() * (h + ICE_LIFT)))
	return out


## The same rows in this mark's own frame, for what is a child of its stage.
func on_stage(rows: Array[Transform3D]) -> Array[Transform3D]:
	var inv: Transform3D = at.affine_inverse()
	var out: Array[Transform3D] = []
	for r: Transform3D in rows:
		out.append(inv * r)
	return out


## `s` metres along the rows, `x` metres to the side.
static func on_strip(rows: Array[Transform3D], s: float, x: float = 0.0) -> Transform3D:
	var k: int = clampi(floori(s), 0, rows.size() - 2)
	return rows[k].interpolate_with(rows[k + 1], clampf(s - k, 0.0, 1.0)).translated_local(Vector3(x, 0, 0))


# --- Building it -----------------------------------------------------------------------------------------

## First in every stand().
func set_stage() -> void:
	stage = put(Node3D.new(), at)
	stage.name = "Stage"
	body = Node3D.new()
	body.name = "Body"
	stage.add_child(body)


func shown(b: KitMesh.Builder, under: Node3D = null, shadow: bool = true) -> MeshInstance3D:
	return Road.shown(b, under if under != null else body, shadow)


## A plank on a post with words on it, its foot at `p`.
func sign_post(b: KitMesh.Builder, p: Vector3, wide: float, high: float, up: float, color: String) -> void:
	b.rod(Road.m("timber2"), p + Vector3(0, -0.3, -0.05), p + Vector3(0, up + high * 0.5 + 0.12, -0.05), 0.05, 7)
	b.box(color, Vector3(wide, high, 0.05), KitMesh.xf(p + Vector3(0, up, 0.01)), 0.015)


func words(text: String, pos: Vector3, high: float, wide: float, ink: Color = Props.CHALK, under: Node3D = null) -> Label3D:
	var l: Label3D = Props.words(text, high, wide, ink)
	(under if under != null else body).add_child(l)
	l.position = pos
	return l


func knock(sound_name: String, pitch: float = 1.0, db: float = -6.0, from: Variant = null) -> void:
	Audio.play_at(sound_name, from if from is Vector3 else at.origin, pitch, db)


# --- Its moment ------------------------------------------------------------------------------------------

## Out of the snow: a mound swells, `body` comes up through it from `depth` metres below, the mound settles.
func rise(depth: float, r: float) -> void:
	body.position.y = -depth
	var mound := MeshInstance3D.new()
	mound.mesh = Road.lump(2, 0.3)
	mound.material_override = Road.snow_mat()
	mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(mound)
	mound.scale = Vector3(0.1, 0.02, 0.1)
	knock("crunch", 0.75, -7.0)
	var tw: Tween = create_tween()
	tw.tween_property(mound, "scale", Vector3(r, 0.4, r), 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(knock.bind("crunch", 0.95, -5.0))
	tw.tween_property(body, "position:y", 0.0, 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mound, "scale", Vector3(r * 1.15, 0.015, r * 1.15), 1.5).set_trans(Tween.TRANS_SINE)
	await tw.finished
	mound.queue_free()


var _wobble_tw: Tween


## Rocks a thing a little where it stands.
func wobble(n: Node3D, deg: float = 9.0, times: int = 3) -> void:
	if _wobble_tw != null and _wobble_tw.is_running():
		_wobble_tw.kill()
	if Settings.reduced_motion:
		n.rotation.x = 0.0
		return
	var tw: Tween = create_tween()
	_wobble_tw = tw
	for k: int in times:
		tw.tween_property(n, "rotation:x", deg_to_rad(deg * (1.0 - float(k) / times)) * (1.0 if k % 2 == 0 else -1.0), 0.09)
	tw.tween_property(n, "rotation:x", 0.0, 0.12)


# --- Its texts and what it remembers ---------------------------------------------------------------------

## The prompt at it. text: "%s   ...", already through tr().
static func prompt(text: String) -> String:
	return text % "E"


## Counts one more use; the first time it says `first` in the message bar. How often so far.
func used(key: String, first: String = "") -> int:
	var n: int = int(state().get(key, 0)) + 1
	state()[key] = n
	if n == 1 and first != "":
		tell(first)
	return n


## Another mark of the Cup, standing now, or null.
func other(mark_id: String) -> CleanMark:
	var m: CleanMark = marks.marks.get(mark_id) as CleanMark
	return m if m != null and m.standing else null


## Read only: other marks' state must not be made by looking.
static func has_state(mark_id: String, key: String) -> bool:
	var own: Variant = CleanMarks.st().get("own")
	var its: Variant = (own as Dictionary).get(mark_id) if own is Dictionary else null
	return its is Dictionary and int((its as Dictionary).get(key, 0)) > 0


## A page to read, as at the bases' jobs. All texts already through tr().
func read(header: String, title: String, text: String) -> void:
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if viewer == null:
		return
	var orbit: Node = world.get("orbit") as Node
	if orbit != null and orbit.has_method("set_input"):
		orbit.call("set_input", false)
	Audio.play("sweep", 1.3, -4.0)
	viewer.show_doc({"kind": "letter", "header": header, "title": title, "body": text})
