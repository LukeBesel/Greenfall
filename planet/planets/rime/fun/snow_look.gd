extends RefCounted
## What the crews' snow robots are made of: packed snow without seams (the shapes have no texture places
## of their own), its hollows darker by the shape's own vertex colours.

static var _snow: StandardMaterial3D


static func snow() -> StandardMaterial3D:
	if _snow == null:
		_snow = StandardMaterial3D.new()
		_snow.albedo_color = Color(0.9, 0.95, 1.0)
		_snow.albedo_texture = AssetLib.tex("snow_02", "diff")
		_snow.normal_enabled = true
		_snow.normal_texture = AssetLib.tex("snow_02", "nor_gl")
		_snow.roughness = 0.92
		_snow.vertex_color_use_as_albedo = true
		_snow.uv1_triplanar = true
		_snow.uv1_scale = Vector3.ONE * 0.9
	return _snow
