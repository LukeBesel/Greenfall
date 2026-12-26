class_name CleanMark
extends Node3D
## Something new in the world at one "Clean N%" step (systems/marks/clean_marks.gd). A planet writes a
## script per mark in planet/planets/<id>/marks/<mark id>.gd (extends CleanMark, no class_name) and lists
## it in data/planets/<id>/marks.json. From the day its share is reached it stands for good.
##
## The order of things: plan() once, before any trash is laid -> at the share, stand() when Lumi is near
## (again after every load and every return) -> play() once, the first time he is there to see it.

var id: String = ""
var pct: float = 0.0
var def: Dictionary = {}      # its row in marks.json
var marks: CleanMarks
var world: Node
var standing: bool = false


# --- What a mark says about itself -----------------------------------------------------------------

## The base it stands at. -1: round Lumi, wherever he is when it plays.
func site() -> int:
	return int(def.get("site", 0))


## Where it stands, in the world: Lumi within `see` metres of here (marks.json, 90 without it) sees it play. The
## base's middle; override it for a mark well away from that. null (site -1): wherever Lumi is.
func stand_point() -> Variant:
	return null if site() < 0 else site_xf().origin


## Before any trash is laid: keep its ground free with keep_free(). Called again before every stand(), when the
## base's own ground is there and places are exact (keep_free() does nothing then): places worked out here are
## good to use in stand().
func plan() -> void:
	pass


## Lumi is near and the share is reached: build it, finished. No sound, no words. Freed with everything in it
## when he leaves.
func stand() -> void:
	pass


## The first time Lumi is there: bring to life what stand() put up. The mark's line is said by the director.
## May await: when Lumi leaves meanwhile the mark is freed and the rest never runs. Next time it just stands.
## The player keeps control all the time.
func play() -> void:
	pass


## About three times a second while it stands.
func tend(_lumi: Vector3) -> void:
	pass


# --- Tools (the same names and meaning as in Ochre's OchreMoment) ----------------------------------

func sites() -> OrbitSites:
	return OrbitSites.of(world)


## A base's frame: x, z along the ground, y up, its middle at the origin.
func site_xf(at_site: int = -1) -> Transform3D:
	return sites().sm.sites[maxi(site(), 0) if at_site < 0 else at_site]["transform"]


## A place in the base's frame, on the ground, turned by `yaw` radians.
func on_ground(x: float, z: float, yaw: float = 0.0, at_site: int = -1) -> Transform3D:
	var s: Transform3D = site_xf(at_site)
	return ground_xf((s * Vector3(x, 0.0, z)).normalized(), s.basis.rotated(s.basis.y.normalized(), yaw).z)


## A frame on the ground in this direction from the planet's middle, +Z towards `front`.
func ground_xf(dir: Vector3, front: Vector3) -> Transform3D:
	var up: Vector3 = dir.normalized()
	var z: Vector3 = front.slide(up).normalized()
	var at: Vector3 = (world.field as SphereField).terrain.ground(up)
	var q := PhysicsRayQueryParameters3D.create(at + up * 14.0, at - up * 3.0, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and (hit["normal"] as Vector3).dot(up) > 0.8 and (hit["position"] as Vector3).length() > at.length():
		at = hit["position"]
	return Transform3D(Basis(up.cross(z).normalized(), up, z).orthonormalized(), at)


## No trash and no props are laid on this ground, nor does any float on this water. `half`: metres to each side of
## xf's middle. From plan() only. In water keep it small: a hex (10 m) that is kept free as a whole still gets its
## floating trash, because a lake has no other place for it.
func keep_free(key: String, xf: Transform3D, half: Vector2) -> void:
	marks.keep_free("mark_%s_%s" % [id, key], xf, half)


## This mark's own dictionary in the save. Whole numbers come back as 3.0: read them with int().
func state() -> Dictionary:
	return CleanMarks.state_of(id)


func put(n: Node3D, xf: Transform3D) -> Node3D:
	if n.get_parent() == null:
		add_child(n)
	n.global_transform = xf
	return n


## A solid box in xf's frame, its foot on the ground.
func solid(xf: Transform3D, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.PROP
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position.y = size.y * 0.5
	b.add_child(cs)
	put(b, xf)
	return b


## A place to press E at. `words`: a tr() text that begins with %s and three spaces, tr("%s   ring the post"): the
## player's own key or button comes there. Or a Callable that gives "E   ring the post" ("" = no prompt).
func use_at(xf: Transform3D, words: Variant, on_use: Callable, radius: float = 3.2) -> Node3D:
	return marks.use_at(self, xf, words, on_use, radius)


func drop_use(n: Node3D) -> void:
	marks.drop_use(n)


## A small notice in the message bar (the caller gives tr("...")).
func tell(text: String) -> void:
	EventBus.toast.emit(text, "story")


## WREN says it, if his tower stands.
func say(text: String) -> void:
	var w: Wren = world.get("wren") as Wren
	if w != null and w.awake():
		w.speak(text, w.stage())


## Lumi thinks it or Juno says it: [{"lumi": ".."}, {"juno": ".."}]. False: small talk is switched off, or not now.
func chat(beats: Array) -> bool:
	var b: Banter = world.get_node_or_null("Banter") as Banter
	return b != null and b.line_of(marks, {"id": "mark_" + id, "beats": beats})
