extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 15%, Kiln Street: the crew wipes the soot off a wall, and there is a picture of glazed tiles on it: a ship, a fire,
## and the gate in the middle. In its corner, very small, two baskets of apples (they are the pay on the plate of
## first_job, 50%).

const TILE: float = 0.2
const FOOT: float = 0.55         # the picture's lower edge over the ground
## The picture, a letter a tile.
const ROWS: Array[String] = [
	"ddddddddddddddd",
	"ddwddddddddddod",
	"dwwwddddddddood",
	"dwbwdkgggkddood",
	"dwwwdkiiikdoyyo",
	"dwwwdkgigkdoyyo",
	"drwrdkgigkddyyd",
	"drdrdkiiikdnnnd",
	"cccccccccccccaa",
]
const COLOURS: Dictionary = {"d": "paint:#2f5a6b", "w": "paint:#efe6d2", "b": "paint:#6fb0c9", "r": "paint:#c24a34", "k": "paint:#a8553a",
	"g": "paint:#6f9a5c", "i": "paint:#2b2a2c", "o": "paint:#e08a35", "y": "paint:#f3cf62", "n": "paint:#4a3a33", "c": "paint:#8a7a6e", "a": "paint:#d0392b"}
const STRIPS: int = 5

var _soot: Array[Node3D] = []


func plan() -> void:
	round_base(-22.0, Vector2(2.3, 1.5))


func make() -> void:
	_soot.clear()
	var wide: float = ROWS[0].length() * TILE
	var high: float = ROWS.size() * TILE
	part(50, func(b: KitMesh.Builder) -> void:
		b.box_on("concrete", Vector3(wide + 0.8, 0.75, 0.75), Vector3(0, -0.5, -0.05))
		b.box("brick", Vector3(wide + 0.5, high + 0.6, 0.44), KitMesh.xf(Vector3(0, 0.25 + (high + 0.6) * 0.5, -0.05)), 0.02)
		b.box_on("concrete", Vector3(wide + 0.7, 0.12, 0.62), Vector3(0, high + 0.85, -0.05), Vector3(0, 0, 0.6)))
	part(51, _tiles)
	for k: int in STRIPS:
		var n: Node3D = joint(Vector3((k - (STRIPS - 1) * 0.5) * wide / STRIPS, FOOT + high * 0.5, 0.215))
		part(52, func(b: KitMesh.Builder) -> void:
			b.add("paint:#2b2624", AnvilOutskirts.plain_box(Vector3(wide / STRIPS + 0.02, high + 0.06, 0.02))), n, false)
		_soot.append(n)
	wall(Vector3(0, 0, -0.05), Vector3(wide + 0.6, high + 0.9, 0.6))
	press(Vector3(0.9, 0.0, 1.2), tr("%s   look closer"), _look, 2.3)
	after()


static func _tiles(b: KitMesh.Builder) -> void:
	var tile: Array = AnvilOutskirts.plain_box(Vector3(TILE - 0.014, TILE - 0.014, 0.03))
	if Parts.low():  # Only the front faces are visible in the frame.
		var front: Array = []
		for i: int in 4:
			front.append(tile[i].slice(16, 20))
		front.append(PackedInt32Array([0, 2, 1, 0, 3, 2]))
		tile = front
	for j: int in ROWS.size():
		for i: int in ROWS[j].length():
			var at_tile := Vector3((i - (ROWS[j].length() - 1) * 0.5) * TILE, FOOT + (ROWS.size() - 0.5 - j) * TILE, 0.18)
			b.add(COLOURS[ROWS[j][i]], tile, KitMesh.xf(at_tile, Vector3(0, 0, 0.8 * sin(i * 2.3 + j * 1.7))))


func before() -> void:
	for n: Node3D in _soot:
		n.visible = true
		n.scale = Vector3.ONE


## Wiped off, a stroke at a time, up and down.
func come() -> void:
	for k: int in STRIPS:
		var n: Node3D = _soot[k]
		knock("sweep", 0.9 + 0.08 * k, -5.0, n.position)
		dust(n.position + Vector3(0, 0, 0.3), 0.6)
		var tw: Tween = create_tween().set_parallel()
		tw.tween_property(n, "scale:y", 0.02, 0.6).set_trans(Tween.TRANS_SINE)
		tw.tween_property(n, "position:y", n.position.y + ROWS.size() * TILE * (0.5 if k % 2 == 0 else -0.5), 0.6).set_trans(Tween.TRANS_SINE)
		await rest(0.65)
		n.visible = false
	knock("ding", 1.2, -9.0, Vector3(0, 1.4, 0))
	await rest(0.5)


func after() -> void:
	for n: Node3D in _soot:
		n.visible = false


func _look() -> void:
	used()
	tell(tr("Those red dots are baskets of apples."))
	knock("ding", 1.5, -10.0, Vector3(1.3, 0.7, 0.2))
