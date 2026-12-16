extends Node3D
## Locker, encounter and trail share one animated companion. Local forward is -Z.
const PALETTES := [
	["e18a43", "994c30", "61bd9f"], ["353347", "191b2b", "f4bd53"],
	["9daabc", "53607c", "62cbd0"], ["ad6446", "693938", "a9cb60"],
	["ffdfad", "dfa870", "6dbff6"], ["fff1d8", "443447", "8ac784"],
	["95a4bb","242539","7ef5cc"], ["ffc068","bb592c","853e28"],
	["ef883b","983721","53cad4"], ["fff3ec","e7b9bb","bc76b0"], ["fc762d","402331","ffbe36"]]
var head := Node3D.new()
var belly := Node3D.new()
var legs: Array[Node3D] = []
var eyes: Array[Node3D] = []
var tail := Node3D.new()
var clock := 0.0
var stride := 0.0
var sitting := 0.0
var motion := "Idle"
var sphere := SphereMesh.new()
var mats := {}


func current() -> String:
	return motion


func _oval(parent: Node3D, center: Vector3, radii: Vector3, color: String, shine := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = sphere
	var key := color + str(shine)
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(color) if shine else Color(color).darkened(0.12)
		m.roughness = 0.82
		if shine:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mats[key] = m
	part.material_override = mats[key]
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	part.position = center
	part.scale = radii
	return part


func _line(parent: Node3D, a: Vector3, b: Vector3, width: float, color: String) -> void:
	var part := _oval(parent, (a+b)/2, Vector3(width, width, a.distance_to(b)*0.6), color)
	part.rotation = Basis.looking_at(b-a).get_euler()


func _ear(parent: Node3D, center: Vector3, radii: Vector3, color: String) -> void:
	var part := _oval(parent, center, radii, color)
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in verts.size():
		var v := verts[i]
		var taper := 1.0 - 0.58*v.y
		verts[i] = Vector3(v.x*taper, v.y, v.z*taper)
		normals[i] = Vector3(v.x, taper*v.y + 0.58*(1-v.y*v.y), v.z).normalized()
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	part.mesh = mesh


# Attach the aid to the existing animation joint so it follows every stride.
func fit_aid(index: int) -> void:
	if index == 8:
		var paw := legs[0]
		if paw.has_node("SpringPaw"):
			return
		paw.get_child(1).hide()
		var boot := Node3D.new()
		boot.name = "SpringPaw"
		paw.add_child(boot)
		_oval(boot,Vector3(0,-6,0),Vector3(4.8,3,4.9),"193149")
		_oval(boot,Vector3(0,-7,0),Vector3(4.86,1,5),"56ffff",true)
		_oval(boot,Vector3(0,-9,-1),Vector3(4.6,3,5),"395877")
		_oval(boot,Vector3(0,-11.6,-1.5),Vector3(4.8,1.8,5.4),"112235")
		for x in [-2.8,0,2.8]:
			_oval(boot,Vector3(x,-10.4,-5),Vector3(1.47,2,2.3),"ffad42")
	elif index == 6:
		var socket := eyes[1]
		if socket.has_node("NightLens"):
			return
		for part in socket.get_children():
			part.hide()
		var lens := Node3D.new()
		lens.name = "NightLens"
		socket.add_child(lens)
		for layer in [[0,5.6,"102439"],[-0.7,5.1,"eb9942"],[-1.1,4.65,"24415b"],[-1.6,4.05,"49fcff"],[-2.0,3.42,"062638"],[-2.3,2.3,"008eaf"],[-2.6,1.52,"92ffff"]]:
			_oval(lens,Vector3(0,0,layer[0]),Vector3(layer[1],layer[1],1.6),layer[2],layer[0] < -1.5)
		_oval(lens,Vector3(1.35,1.7,-3.7),Vector3.ONE*0.72,"ffffff",true)


var animal: FaunaRig

# Sweep the whiskers back from the two pads. One mesh in skull space.
func _whiskers(anchor: BoneAttachment3D, rest: Transform3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		for row in range(-2,3):
			for step in 7:
				var t := step/6.0
				var x := 0.011+t*(0.062-0.004*absf(row))
				var y := 0.233+row*(0.0016+t*0.006)-0.011*t*t
				var z := -0.243-0.013*t+0.035*t*t
				for sign_y in [-1,1]:
					st.add_vertex(Vector3(side*x,y+sign_y*lerpf(0.00065,0.00008,t),z))
				if step:
					var k: int = ((0 if side==-1 else 5)+row+2)*14+2*step
					for i in [-2,-1,0,0,-1,1]:
						st.add_index(k+i)
	var hairs := MeshInstance3D.new()
	hairs.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("b6b2a6")
	hairs.material_override = mat
	hairs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hairs.visibility_range_end = 5.0
	hairs.transform = rest.affine_inverse()
	anchor.add_child(hairs)


func _sculpted(index: int) -> bool:
	if index >= 6 and index != 10:
		return false
	var cat := index < 6
	animal = FaunaRig.make("cat" if cat else "fox")
	if not animal:
		return false
	add_child(animal)
	animal.scale = Vector3.ONE * (1.22 if cat else 0.95)
	if cat:
		animal.set_coat(FaunaRig.CAT_COATS[index])
	# The hat inherits the animated skull, with the same centimetre units
	# as the procedural companions. Cancel the imported rest orientation.
	var anchor := BoneAttachment3D.new()
	animal.skel.add_child(anchor)
	anchor.bone_name = "head"
	var rest := animal.skel.get_bone_global_rest(animal.skel.find_bone("head"))
	anchor.add_child(head)
	if cat:
		_whiskers(anchor,rest)
	var crown := Vector3(0,0.279,-0.188) if cat else Vector3(0,0.436,-0.298)
	var unit := 0.0041 if cat else 0.0056
	head.transform = rest.affine_inverse() * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*unit),crown-Vector3(0,10.5,-2)*unit)
	animal.play("Idle",1.0,0.0)
	animal.advance(0.0)
	return true


func build(index: int, fitted := true) -> void:
	if _sculpted(index):
		belly.free()
		tail.free()
		return
	scale = Vector3.ONE * 0.01
	sphere.radius = 1
	sphere.height = 2
	sphere.radial_segments = 24
	sphere.rings = 12
	var fur: String = PALETTES[index][0]
	var dark: String = PALETTES[index][1]
	var iris: String = PALETTES[index][2]
	var pup := index in [7,8]
	var milk := "fff4dc"
	var ink := "231827"
	add_child(belly)
	add_child(head)
	add_child(tail)
	_oval(belly, Vector3.ZERO, Vector3(11, 12, 16), fur)
	_oval(belly, Vector3(0,-1,-8), Vector3(9,11,10), milk)
	_oval(belly, Vector3(0,5,-9), Vector3(11.4,3.3,10), "188b9c")
	_oval(belly, Vector3(0,0,-19), Vector3(3.3,3.3,1.4), "f9aa38")
	_oval(belly, Vector3(0,0,-20.4), Vector3(1.45,1.45,0.6), "7ffff5", true)
	_oval(head, Vector3.ZERO, Vector3(17.8,14.6,14.2), fur)
	for side: int in [-1,1]:
		var ear := Node3D.new()
		head.add_child(ear)
		ear.position = Vector3(side*11,10,0)
		ear.rotation.z = -side*0.36
		var tip := dark if index == 5 and side < 0 else ("ed9848" if index == 5 else fur)
		# Tapered, rounded ears with a recessed pink centre.
		match index:
			6:
				_oval(ear,Vector3(0,3,0),Vector3(6,6,4),milk)
				_oval(ear,Vector3(0,3,-1.7),Vector3(4.9,5,3.2),dark)
			7:
				ear.rotation.z = side*0.19
				_oval(ear,Vector3(5*side,-7,-2),Vector3(5.8,12,6),dark)
			9:
				ear.rotation.z = -side*0.17
				_oval(ear,Vector3(0,7,0),Vector3(5.1,13,3.6),fur)
				_oval(ear,Vector3(0,8,-2),Vector3(3,10,2),"ff9caa")
			_:
				var tall := 1.35 if index in [8,10] else 1.0
				_ear(ear, Vector3(0,4,0), Vector3(6.4*tall,8.5*tall,3.8), dark if index == 10 else tip)
				_ear(ear, Vector3(0,4.5,-2.2), Vector3(4.3*tall,6.2*tall,2.0),"ed8586")
		if index == 5:
			_oval(head, Vector3(side*9,5,-7), Vector3(7.4,8.3,5.5),tip)
		_oval(head, Vector3(side*9,-3,-6),Vector3(9,8.1,7.1),fur)
		if index == 6:
			_oval(head,Vector3(side*8,0,-10),Vector3(9.2,6.4,4.0),dark).rotation.z = -0.33*side
			_oval(head,Vector3(side*8,6,-9),Vector3(6,1.4,2.3),milk).rotation.z = -0.2*side
		if index in [8,10]:
			_oval(head,Vector3(side*9,-6,-8),Vector3(8.2,5,5.6),milk)
		var eye := Node3D.new()
		head.add_child(eye)
		eyes.append(eye)
		eye.position = Vector3(side*7.4,0,-13.1)
		eye.rotation.y = -side*0.27
		_oval(eye,Vector3.ZERO,Vector3(3.95,4.7,1.8),ink)
		_oval(eye,Vector3(0,-0.45,-0.65),Vector3(3.57,3.98,1.5),iris)
		_oval(eye,Vector3(0,0.3,-1.46),Vector3(3.24,3.63,1.05),"141124",true)
		_oval(eye,Vector3(1.18,1.95,-2.4),Vector3.ONE*1.06,"fffaff",true)
		_oval(eye,Vector3(-1.32,-0.95,-2.49),Vector3.ONE*0.47,"c6faff",true)
		_oval(head,Vector3(side*11.7,-4.55,-12.65),Vector3(2.85,1.12,0.6),"fb9390").rotation.y = -side*0.3
		_oval(head,Vector3(side*2.6,-4.95,-12.35),Vector3(5.4,4.1,2.85),milk)
		for k in (2 if index < 6 or index == 9 else 0):
			_line(head,Vector3(side*11,-6-k*1.4,-13),Vector3(side*21,-5-k*4,-14),0.21,"f8d9af")
		_line(head,Vector3(0,-4.55,-15.3),Vector3(side*1.7,-5.8,-15.36),0.34,ink)
		_line(head,Vector3(side*1.7,-5.8,-15.36),Vector3(side*3.2,-4.99,-15.36),0.34,ink)
		for front: int in [-1,1]:
			var leg := Node3D.new()
			add_child(leg)
			legs.append(leg)
			_oval(leg, Vector3(0,-4,0), Vector3(4.2,7,4.3),fur)
			_oval(leg, Vector3(0,-10,-1.2), Vector3(4.45,3.4,5.2),milk)
	_oval(head,Vector3(0,-3.94,-15.1),Vector3(2.2,1.55,1.5) if pup or index in [6,10] else Vector3(1.54,1.07,0.89),ink if pup or index in [6,10] else "b64e57")
	if pup:
		_oval(head,Vector3(0,-6.9,-15),Vector3(1.65,1.96,0.65),"f3768e")
	if index == 8:
		_oval(head,Vector3(0,2,-13.25),Vector3(2.7,8,1.8),milk)
	if index == 9:
		_oval(tail,Vector3(0,2,5),Vector3.ONE*6,milk)
	if index in [0,2,3,4]:
		for i in [-1,0,1]:
			_oval(head,Vector3(i*4,10,-10.0),Vector3(1.2,4.1-abs(i),1.2),dark).rotation.x = 0.65
	for i in (0 if index == 9 else 15):
		var t := i / 14.0
		_oval(tail, Vector3(20*sin(t*1.75), 22*t*t, 11*sin(t*2.4)), Vector3.ONE*(3.5 + (3.0*sin(PI*t) if index in [6,10] else 0.0)), milk if i>11 else (dark if index<7 and i%5<2 else fur))
	if fitted:
		fit_aid(index)
	pose(0,0,false)


func pose(speed: float, dt: float, rest: bool) -> void:
	clock += dt
	var reduced := Settings.reduced_motion
	var moving := speed > 0.06
	motion = ("Trot" if speed > 0.8 else "Walk") if moving else ("Sit" if rest else "Idle")
	if animal:
		var action := "Gallop" if animal.id == "fox" and motion == "Trot" else motion
		var gait := FaunaRig.gait_speed(animal.id,action) * animal.scale.x
		var rate := clampf(speed/gait,0.5,2.3) if gait > 0 else 1.0
		animal.play(action,rate,0.24)
		animal.advance(dt if moving or not reduced else 0.0)
		return
	stride += dt * clampf(speed*6,5,18) if moving else 0.0
	sitting = move_toward(sitting, float(rest), dt*3.5)
	var bob := absf(sin(stride))*1.6 if moving else sin(clock*2.6)*0.42
	if reduced:
		bob = 0
	belly.position = Vector3(0,16.5+bob,-1)
	belly.rotation.x = sitting*0.48
	head.position = Vector3(0,33+bob+sitting*2,-13+4*sitting)
	head.rotation.z = 0.0 if reduced else 0.17*sitting*pow(maxf(0,sin(clock*1.6)),3)
	tail.position = Vector3(0,15-5*sitting,10)
	tail.rotation.y = 0.3 if reduced else 0.32+sin(clock*2)*0.32
	for eye in eyes:
		eye.scale.y = 1.0 if eye.has_node("NightLens") else clampf(absf(fmod(clock,3.7)-3.4)*12,0.04,1)
	for i in legs.size():
		var back := i%2 == 1
		var wave := sin(stride + (PI if i in [1,2] else 0.0)) if moving else 0.0
		legs[i].position = Vector3((-1 if i<2 else 1)*(8 if back else 5),13.4+maxf(wave,0)*2, (8 if back else -10)+wave*3.2)
		legs[i].rotation.x = wave*0.3
