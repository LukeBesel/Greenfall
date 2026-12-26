extends Node3D
## The base of a yard game (yard_games.gd): it is made when Lumi presses E at its board and freed when it is
## over. A game overrides begin(), tick() and end(), counts `points` and sets `done`.

const Props := preload("res://planet/races/race_props.gd")
const Hud := preload("res://planet/games/yard_hud.gd")

var games: YardGames
var def: Dictionary
var line: Transform3D            # its line, -Z the way it looks
var points: int = 0
var done: bool = false
var _far: float = 0.0             # the view's own distance, given back at the end


func begin() -> void:
	pass


func tick(_delta: float) -> void:
	pass


## Gives back whatever it took: Lumi's hands, the view.
func end() -> void:
	if _far > 0.0:
		(games.so.cam as SphereCam).distance = _far


## How far from the line Lumi may go before the game counts as left.
func room_m() -> float:
	return 0.0


func lumi() -> Patch:
	return games.lumi


## A place on its ground (YardGames.spot).
func spot(side: float, ahead: float, high: float = 0.0) -> Vector3:
	return games.spot(line, side, ahead, high)


## Stands something there, turned `yaw` radians from the way the game looks.
func stand(n: Node3D, side: float, ahead: float, yaw: float = 0.0, high: float = 0.0) -> void:
	var at: Vector3 = spot(side, ahead, high)
	var up: Vector3 = at.normalized()
	n.global_transform = Transform3D(Basis(up, yaw) * SphereMath.basis_from_up_fwd(up, (-line.basis.z).slide(up).normalized()), at)


## Lumi at the line, the view behind him.
func to_line(back: float = 0.6, pitch: float = -0.3, far: float = 6.4) -> void:
	var p: Patch = lumi()
	p.place_on_sphere(spot(0.0, -back, 0.3), -line.basis.z)
	p.sphere_motor.hv = Vector3.ZERO
	var cam: SphereCam = games.so.cam as SphereCam
	_far = cam.distance
	cam.distance = far
	cam.reset_frame(-line.basis.z)
	cam.pitch = pitch


func say_points(at: Vector3, n: int) -> void:
	Vfx.float_text(at, "+%d" % n, Color(1.0, 0.95, 0.75), 0.75, 1.0)
	Audio.play("ding", 1.0 + 0.09 * n, -7.0)
