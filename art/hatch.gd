class_name Hatch
extends RefCounted
## The ground covers most of the picture, and even a pattern that is switched off cost a little on every
## pixel (docs/ACCESS.md, shapes beside colours). So the ground's shaders carry it between
## `#ifdef CB_PATTERN` lines, and a material that follows here gets the version with it only while the
## setting is on.

const DEFINE := "#define CB_PATTERN\n"

static var _with: Dictionary[Shader, Shader] = {}
static var _mats: Array[WeakRef] = []


## Call once, after `mat.shader` is set.
static func follow(mat: ShaderMaterial) -> void:
	mat.set_meta("plain_shader", mat.shader)
	_mats = _mats.filter(func(r: WeakRef) -> bool: return r.get_ref() != null)
	_mats.append(weakref(mat))
	_fit(mat)
	if not Settings.changed.is_connected(Hatch._fit_all):
		Settings.changed.connect(Hatch._fit_all)


static func _fit_all() -> void:
	for r: WeakRef in _mats:
		var mat: ShaderMaterial = r.get_ref()
		if mat:
			_fit(mat)


static func _fit(mat: ShaderMaterial) -> void:
	var plain: Shader = mat.get_meta("plain_shader")
	var want: Shader = with_pattern(plain) if Settings.show_shapes() else plain
	if mat.shader != want:
		mat.shader = want


static func with_pattern(plain: Shader) -> Shader:
	if not _with.has(plain):
		var s := Shader.new()
		var line: int = plain.code.find("\n", plain.code.find("shader_type")) + 1
		s.code = plain.code.insert(line, DEFINE)
		_with[plain] = s
	return _with[plain]
