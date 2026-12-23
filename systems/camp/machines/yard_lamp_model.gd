class_name YardLampModel
extends RefCounted
## The yard's street lantern (the "lamps" build, the far yards' lamps, the bin bay's post):
## assets/yard/yard_lamp.glb, built by tools/yard_build/machines/yard_lamp.py, the cast-iron post
## and the lantern's frame and hood as one part, "YardLamp", mounted with YardModels.machine.
##
## The lantern's glass is not in the file. It stays a YardArt.Kit mesh on the yard's own node, so
## it keeps the lit-glass shader (art/shaders/street_glass.gdshader, YardArt._finish: "yard_lantern",
## the "trim" surface), its kit state and power, and the camera's sight rule for posts. The model
## hangs under that node: YardArt.set_powered and flicker_on reach both.

const GLB: String = "res://assets/yard/yard_lamp.glb"
## A tall thin landmark: its near mesh is drawn further out than a machine's.
const NEAR_M: float = 40.0
## The lantern's floor in the file (the glass drum stands on it).
const FLOOR_Y: float = 3.51


## The lantern's glass and its burner's foot as a Kit (a caller may hang picture signs on it before
## it makes the mesh). The glass is the drum the shader expects: 0.15 m round YardArt.LAMP_GLASS_Y.
static func kit() -> YardArt.Kit:
	var k := YardArt.Kit.new()
	k.lantern = true
	k.glow_cyl(0.15, 0.24, Vector3(0, YardArt.LAMP_GLASS_Y, 0), Color(1.0, 0.72, 0.35), Vector3.ZERO, 14)
	k.cyl(0.06, 0.012, Vector3(0, FLOOR_Y + 0.006, 0), YardArt.ENAMEL_D, Vector3.ZERO, 0.003, 8)
	return k


## The post and lantern frame under `post` (the node that holds the glass). They follow its power.
static func mount(post: MeshInstance3D) -> MeshInstance3D:
	var node := post.get_node_or_null("YardLamp") as MeshInstance3D
	if node:
		return node
	node = YardModels.machine(post, GLB, "YardLamp", NEAR_M)
	# The camera lets a post that crosses Lumi pass out of view (SphereCam._clear_sight): the model
	# goes with its glass.
	node.add_to_group(&"yard_sight_post")
	var far := node.get_node_or_null("YardLampFar") as MeshInstance3D
	if far:
		far.add_to_group(&"yard_sight_post")
	YardArt.set_powered(node, bool(post.get_meta("kit_powered", false)))
	return node


## The whole lantern into the yard's node `post` (it keeps its name, place and children), unlit.
static func dress(post: MeshInstance3D, wear: float = 0.15) -> MeshInstance3D:
	kit().into(post, wear)
	return mount(post)
