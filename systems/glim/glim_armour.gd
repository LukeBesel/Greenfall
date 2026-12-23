extends RefCounted
## Panel tooling for Juno. Angles run clockwise from the crown, looking
## through the visor towards +Z. Every raised plate follows the glass underneath.
const Parts := preload("res://systems/glim/glim_parts.gd")
const INK := Color("141824")
const SEAL := Color("343442")
const RIM := Color("b6b8be")
const TANGERINE := Color("ff811e")
const TITANIUM := Color("65697a")
const WHITE := Color.WHITE
const NAMES := ["Enamel", "Inlay", "Lip", "Light", "Frame"]

static var _sets := {}

var enamel := Parts.new()
var insert := Parts.new()
var lip := Parts.new()
var light := Parts.new()
var frame := Parts.new()
var model := ""


func geometry(style: String) -> Array:
	if _sets.has(style):
		return _sets[style]
	model = style
	# The back is also seen in ordinary play. A swept double row of plates
	# ends in an inset service hatch with three luminous vents.
	for k in 6:
		var a := k*60.0+30
		_panel(enamel if k%3 else insert, a+0.85, a+59.15, 1.85, 2.73, 0.0, 1.039)
	var end := Vector3.BACK
	frame.disc(INK, end*0.953,0.43,0.43,0.080,Vector3(90,0,0),48)
	lip.ring(WHITE,end*0.973,0.393,0.021,Vector3(90,0,0),48)
	# Fine status lights set in a recessed metal end cap.
	frame.disc(SEAL,end*1.014,0.358,0.35,0.069,Vector3(90,0,0),48)
	for k in [-1,0,1]:
		_lamp(Vector3(0,k*0.106,1.05), Vector3.ZERO, 0.14 if k else 0.20, 0.016)
	match model:
		"marigold": _industrial()
		"amethyst": _faceted()
		"seafoam": _petals()
		"cherry": _racer()
		"clover": _seedling()
		"rescue": _lifeboat()
		_: _porcelain()
	_gasket()
	_lamp(Vector3(0,-0.663,-0.826),Vector3(-39,0,0),0.128,0.021)
	# Plenum light, visible as a hint of colour across the bottom edge.
	light.oval(WHITE,Vector3.DOWN*1.051,Vector3(0.175,0.025,0.116),Vector3.ZERO,28)
	var built: Array[ArrayMesh] = []
	for group: Parts in [enamel,insert,lip,light,frame]:
		built.append(group.bake())
	_sets[style] = built
	return built


func _porcelain() -> void:
	# Continuous windscreen, swept-back temple inserts and a porcelain jaw.
	_plate(enamel,-43,43,0.24)
	_plate(enamel,149,211,-0.14)
	for side: int in [-1,1]:
		_plate(enamel,57.5*side-14.5,57.5*side+14.5,-0.08*side)
		_plate(insert,87*side-15,87*side+15,0.08*side)
		_plate(enamel,125.5*side-23.5,125.5*side+23.5,0.03*side)
		_channel(28*side,62*side,0.37,0.052,true,0.026)
		_channel(115*side,143*side,0.095,0.35,true,0.019)
		_rivet(47*side,0.128,0.027)
		_rivet(144*side,0.165,0.023)
		_rivet(11*side,0.192,0.021)
		# Recessed, stepped sockets and three little cooling slots.
		_hinge(90*side,1.37,0.166)
		_vent(127*side,1.255,0.49*side)
		_ribbon(67*side,70*side,0.13,0.61,TANGERINE)
		_ribbon(63*side,65*side,0.17,0.55,INK)
		_ribbon(114*side,119*side,0.152,0.25,TITANIUM)
	# Raised radio service spine on the crown. It tucks under a cap.
	var n := _point(0.0,1.066)
	_stamp(frame,n,Vector2(0.36,0.287),INK)
	_stamp(frame,n,Vector2(0.30,0.23),TITANIUM,0,1.086)
	_stamp(frame,n,Vector2(0.19,0.079),TANGERINE,0,1.103)


func _racer() -> void:
	# Pixel. Ivory cheeks curve up into the ruby helmet on either side.
	_plate(enamel,-47,47,-0.05)
	_plate(enamel,146,214,0.16)
	for side: int in [-1,1]:
		_plate(enamel,76*side-29,76*side+29,0.07*side)
		_plate(insert,125.5*side-20.5,125.5*side+20.5,-0.29*side)
		_channel(34*side,75*side,0.36,0.21)
		_hinge(93*side,1.31,0.183)
		_ribbon(47*side,56*side,0.04,0.84,Color("ffede0"))
		_rivet(135*side,0.19,0.026)
		_rivet(117*side,0.49,0.022)
		_ribbon(49*side,51*side,0.55,0.74,Color("de3443"))
		for k in 3:
			var p := _point(deg_to_rad((110+k*5)*side),1.095)
			_stamp(frame,p,Vector2(0.067,0.047),Color("cf263b"),0.46*side)


func _seedling() -> void:
	# Sprout. Overlapping leaves close around a dark forest-green frame.
	_plate(enamel,-23,23,0.0)
	_plate(insert,152,208,0.0)
	for side: int in [-1,1]:
		_plate(enamel,46*side-23,46*side+23,0.50*side)
		_plate(insert,89*side-20,89*side+20,-0.52*side)
		_plate(enamel,130.5*side-21.5,130.5*side+21.5,-0.24*side)
		_channel(13*side,60*side,0.54,0.102,true,0.019)
		_channel(103*side,142*side,0.22,0.27,true,0.021)
		_rivet(62*side,0.43,0.033)
		_hinge(87*side,1.48,0.149)
		_ribbon(128*side,136*side,0.425,0.76,Color("bdd862"))
		_ribbon(142*side,146*side,0.45,0.64,Color("d8e592"))
	# Bronze petiole with two raised green leaves on the forehead.
	for side: int in [-1,1]:
		var tip := _point(0.136*side,0.866)
		var base := _point(0.0,0.745)
		_leaf(base,tip,0.062,Color("dbfca5"))


func _lifeboat() -> void:
	# Patch. Rescue orange chin guard, exposed metal hubs and white crosses.
	_plate(insert,-14,14,0.0)
	_plate(insert,151,209,0.0)
	for side: int in [-1,1]:
		_plate(enamel,41*side-27,41*side+27,0.17*side)
		_plate(insert,93*side-25,93*side+25,-0.17*side)
		_plate(enamel,134.5*side-16.5,134.5*side+16.5,0.23*side)
		_channel(28*side,57*side,0.29,0.33)
		_channel(124*side,146*side,0.134,0.20,false)
		_hinge(95*side,1.41,0.184,false)
		_ribbon(35*side,41*side,0.36,0.91,TANGERINE)
		_rivet(58*side,0.497,0.026)
		_rivet(130*side,0.333,0.03)
	var n := _point(0.0,0.84)
	_stamp(frame,n,Vector2(0.177,0.062),WHITE)
	_stamp(frame,n,Vector2(0.062,0.177),WHITE,0,1.077)


func _industrial() -> void:
	# Protective brow, open ratchet fittings and opposing drive plates.
	_plate(enamel,-22,22,0.0)
	_plate(enamel,151,209,0.0)
	for side in [-1,1]:
		_plate(enamel,45.5*side-23.5,45.5*side+23.5,-0.18*side)
		_plate(insert,92.0*side-23,92.0*side+23,0.14*side)
		_plate(enamel,133.0*side-18,133.0*side+18,-0.06*side)
		_channel(27*side,54*side,0.24,0.32)
		_channel(75*side,101*side,0.32,0.52,false)
		var n := _point(deg_to_rad(117.5*side),1.12)
		var align := Quaternion(Vector3.UP,n)
		for section in [[INK,0.182,1.047,0.074],[RIM,0.154,1.085,0.032],[INK,0.127,1.104,0.016],[Color("747783"),0.103,1.118,0.025]]:
			var xf := Transform3D(Basis(align), n*float(section[2]))
			frame.parts.append(ProcMesh.part(ProcMesh.cyl(section[1],section[1],section[3],32),xf,section[0]))
		_rivet(51*side,0.83,0.026)


func _faceted() -> void:
	# Diagonal crown split, dark violet overlapping vanes, light in the cuts.
	_plate(enamel,-58,13,-0.44)
	_plate(insert,13,63,0.04)
	_plate(enamel,156,218,0.18)
	for side in [-1,1]:
		var corner := 63.0 if side>0 else 58.0
		var stop := 156.0 if side>0 else 142.0
		_plate(enamel,corner*side if side>0 else -98.0,98.0 if side>0 else -corner,0.26*side)
		_plate(insert,98.0 if side>0 else -stop,stop if side>0 else -98.0,-0.16*side)
		_channel(27*side,53*side,0.20,0.26)
		_channel(99*side,137*side,0.24,0.036)
		_channel(67*side,80*side,0.57,0.39,false)
		_rivet(80*side,0.75,0.021)


func _petals() -> void:
	# A pointed central leaf with alternating ivory and mint outer scales.
	_plate(enamel,-34,34,0.0)
	_plate(enamel,150,210,0.0)
	for side in [-1,1]:
		_plate(insert,51*side-17,51*side+17,0.06*side)
		_plate(enamel,92*side-24,92*side+24,0.0)
		_plate(insert,133*side-17,133*side+17,-0.13*side)
		_channel(76*side,104*side,0.62,0.62)
		_channel(39*side,59*side,0.29,0.35,false)
		_rivet(126*side,0.77,0.019)


## Smooth per-angle radius of the opening, in radians from the centre of the face.
func _cut(a: float) -> float:
	var y := cos(a)
	var x := absf(sin(a))
	var height := 0.575 if y>0 else 0.407
	var width := 0.9
	var exponent := 3.3
	match model:
		"marigold":
			height = 0.548 if y>0 else 0.38
			exponent = 3.65
			width = 0.886
		"amethyst":
			height = 0.598 if y>0 else 0.393
			exponent = 3.5
			width = 0.937
		"clover":
			height = 0.549 if y>0 else 0.415
			width = 0.87
			exponent = 2.8
		"cherry":
			height = 0.578 if y>0 else 0.413
			width = 0.851
			exponent = 3.48
		"rescue":
			height = 0.542 if y>0 else 0.379
			width = 0.854
			exponent = 4.0
		"seafoam":
			height = 0.628 if y>0 else 0.402
			width = 0.845
			exponent = 3.0
	var distance := pow(pow(x/width,exponent)+pow(absf(y)/height,exponent),-1.0/exponent)
	var cut := asin(clampf(distance,0.0,0.973))
	if model=="seafoam":
		cut -= 0.157*exp(-x*5.2) if y>0 else 0.064*exp(-x*5.8)
		cut -= 0.115*exp(-absf(y)*6.4)
	elif model=="clover":
		cut -= 0.106*exp(-x*5.5) if y>0.0 else -0.041*exp(-x*4.0)
		cut += 0.035*sin(a*3.0)
	elif model=="amethyst":
		cut += 0.072*sin(a*2.0+0.31)
	elif model=="pearl":
		cut += 0.024*sin(a*3.0)
	return cut


func _point(a: float, r: float) -> Vector3:
	return Vector3(sin(a)*sin(r),cos(a)*sin(r),-cos(r))


## Disjoint bevels have a lip facing the glass, a polished edge, and a gently
## convex upper surface. Shift by the same amount at both sides of each join.
func _plate(group: Parts, first: float, last: float, swing: float) -> void:
	_panel(group,first+0.89,last-0.89,-1.0,1.819,swing,1.066)


func _panel(group: Parts, first: float, last: float, inner: float, outer: float, swing: float, radius: float) -> void:
	var pos := PackedVector3Array()
	var ns := PackedVector3Array()
	var cols := PackedColorArray()
	var ids := PackedInt32Array()
	var nx := maxi(10,ceili((last-first)/3.1))
	var ny := 21 if inner<0 else 14
	for row in ny+1:
		var v := _bevel(row,ny)
		for col in nx+1:
			var u := _bevel(col,nx)
			var base := deg_to_rad(lerpf(first,last,u))
			var a := base
			if inner<0.0:
				var twist := 0.19 if model=="amethyst" else 0.065
				a += twist * sin(v*PI) + swing*sin(PI*u)*sin(v*PI)*0.24
				if model=="seafoam":
					a += 0.1 * sin(base*4.0) * sin(v*PI)
			var r := lerpf(_cut(a) if inner<0 else inner,outer,v)
			var normal := _point(a,r)
			var edge := minf(minf(u,1-u),minf(v,1-v))
			var h := radius - (0.061 if edge<0.001 else (0.01 if edge<0.019 else 0.0))
			var su := Vector3(cos(a),-sin(a),0.0)
			var sv := _point(a,r+PI*0.5)
			var tilt := 1.35 if edge<0.001 else (0.44 if edge<0.019 else 0.0)
			var du := -1.0 if col<=1 else (1.0 if col>=nx-1 else 0.0)
			var dv := -1.0 if row<=1 else (1.0 if row>=ny-1 else 0.0)
			pos.append(normal*h)
			# Occlusion and edge exposure attributes for the clear coat.
			var ao := 0.23 if edge<0.001 else (0.74 if edge<0.019 else 1.0)
			cols.append(Color(ao,smoothstep(0.0,0.15,edge),1.0))
			ns.append((normal + (su*du+sv*dv)*tilt).normalized())
			if not row or not col:
				continue
			var stride := nx+1
			var k := pos.size()-stride-2
			ids.append_array(PackedInt32Array([k,k+1,k+stride,k+1,k+stride+1,k+stride]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = ns
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = ids
	var sheet := ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	group.parts.append({"mesh":sheet,"keep_colors":true})


func _bevel(i: int, n: int) -> float:
	match i:
		0: return 0.0
		1: return 0.014
		2: return 0.034
	if i>=n-2:
		return 1.0-_bevel(n-i,n)
	return lerpf(0.034,0.966,float(i-2)/(n-4))


## Two concentric layers, dark gasket and light pipe.
func _channel(first: float,last: float,x: float,y: float,lit := true, width := 0.023) -> void:
	var last_p := Vector3.ZERO
	for i in 17:
		var u := i / 16.0
		var a := deg_to_rad(lerpf(first,last,u))
		var r := lerpf(_cut(a),1.819,lerpf(x,y,u))
		var p := _point(a,r)
		if i:
			var half := width if lit else 0.014
			frame.thread(INK,last_p*1.052,p*1.052,half*1.66,10)
			if lit and i>1 and i<16:
				light.thread(WHITE,last_p*1.081,p*1.081,half*0.68,8)
		last_p=p


func _rivet(angle: float,depth: float,scale: float) -> void:
	var a := deg_to_rad(angle)
	var p := _point(a,lerpf(_cut(a),1.819,depth))
	frame.oval(INK,p*1.052,Vector3.ONE*scale*1.2)
	frame.oval(RIM,p*1.061,Vector3.ONE*scale*0.68)


func _lamp(at: Vector3,tilt: Vector3,width: float,depth: float) -> void:
	var n := at.normalized()
	frame.add(ProcMesh.rounded_box(Vector3(width*2.0+0.096,depth*2.0+0.066,0.054),0.025,5),INK,at,tilt)
	lip.add(ProcMesh.rounded_box(Vector3(width*2.0+0.057,depth*2.0+0.033,0.032),0.015,4),WHITE,at+n*0.024,tilt)
	light.add(ProcMesh.rounded_box(Vector3(width*2.0,depth*2.0,0.033),0.016,4),WHITE,at+n*0.036,tilt)


## A continuous dark gasket around the glass. Two separate arcs trace
## the line even where neighbouring shell plates change direction.
func _gasket() -> void:
	var prev := Vector3.ZERO
	for i in 93:
		var a := TAU*i/92.0
		var p := _point(a,_cut(a)-0.008) * 1.002
		if i:
			frame.thread(INK,prev,p,0.024,6)
		prev = p


## Small factory paint marks conform to the curved casing.
func _ribbon(begin: float, finish: float, near: float, far: float, color: Color) -> void:
	var a := deg_to_rad(begin)
	var b := deg_to_rad(finish)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var ids := PackedInt32Array()
	for i in 13:
		var v := lerpf(near,far,i/12.0)
		for k in 5:
			var at := lerpf(minf(a,b),maxf(a,b),k/4.0)
			var d := _point(at,lerpf(_cut(at),1.819,v))
			verts.append(d * 1.07)
			normals.append(d)
			if i and k:
				var j := verts.size()-7
				ids.append_array(PackedInt32Array([j,j+1,j+5,j+1,j+6,j+5]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = ids
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	AutoLod.later(mesh, [arrays])
	frame.add(mesh,color,Vector3.ZERO)


func _stamp(group: Parts, n: Vector3, size: Vector2, color: Color, roll := 0.0, distance := 1.07) -> void:
	var facing := Basis.looking_at(n,Vector3.UP).rotated(n,roll)
	var box := ProcMesh.rounded_box(Vector3(size.x,size.y,0.026),0.012,2)
	group.parts.append(ProcMesh.part(box,Transform3D(facing,n*distance),color))


func _vent(angle: float, r: float, roll: float) -> void:
	for k in 3:
		var n := _point(deg_to_rad(angle-3.75+k*3.75),r)
		_stamp(frame,n,Vector2(0.171-k*0.019,0.033),SEAL,roll)


func _hinge(angle: float, r: float, radius: float, lit := true) -> void:
	var n := _point(deg_to_rad(angle),r)
	var axis := Basis(Quaternion(Vector3.UP,n))
	for step in [[frame,INK,1.12,1.035,0.071], [frame,TITANIUM,1.0,1.075,0.032], [lip,WHITE,0.91,1.097,0.02],
		[light if lit else frame,WHITE if lit else TANGERINE,0.78,1.11,0.016], [frame,SEAL,0.657,1.122,0.023]]:
		var w := radius*float(step[2])
		var xf := Transform3D(axis,n*float(step[3]))
		(step[0] as Parts).parts.append(ProcMesh.part(ProcMesh.cyl(w,w,float(step[4]),28),xf,step[1]))
	if lit:
		_stamp(frame,n,Vector2(0.078,0.029),RIM,0.0,1.13)
	else:
		_stamp(frame,n,Vector2(0.151,0.048),WHITE,0.0,1.13)
		_stamp(frame,n,Vector2(0.048,0.151),WHITE,0.0,1.134)


func _leaf(base: Vector3, tip: Vector3, w: float, color: Color) -> void:
	var mid := (tip+base).normalized()
	var vein := (tip-base).normalized()
	var across := mid.cross(vein).normalized()
	var xf := Transform3D(Basis(across,mid,vein).scaled_local(Vector3(w,0.028,base.distance_to(tip)*0.61)),mid*1.073)
	frame.parts.append(ProcMesh.part(ProcMesh.sphere(1.0,14,8),xf,color))
