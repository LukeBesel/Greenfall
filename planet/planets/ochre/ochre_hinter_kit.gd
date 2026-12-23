class_name OchreHinterKit
extends KitMesh.Builder
## [ochre-land] The kit's builder with the land's own surfaces: "tin:<colour>" (corrugated sheet),
## "strata" (bedded rock), "sand" (a drift that thins out at its rim), "bone:<colour>" (bone, dead
## wood) and "scrub:<colour>" (leaves that move in the wind). Colours go into CUSTOM0 like the
## kit's paint, so each of them is one surface. OchreHinterFar flattens the same keys.

const DIR: String = "res://planet/planets/ochre/"
const OWN: Array[String] = ["tin", "strata", "sand", "bone", "scrub", "spoil"]
## The beds of the desert's rock, bottom to top (sRGB); each is OchreHinterRocks.BAND_M thick.
const BEDS: Array[Color] = [Color("7d503b"), Color("86573f"), Color("734938"), Color("8e6148"), Color("996e51"), Color("7e513d"), Color("8a5b42"), Color("986c50"),
	Color("946549"), Color("794d37"), Color("85543d"), Color("906046"), Color("9d7457"), Color("97694b"), Color("82543e"), Color("764a39"),
	Color("8b5941"), Color("9c7456"), Color("875a42"), Color("7d4f3a"), Color("926449"), Color("996f52"), Color("88573f"), Color("7b4e3a")]
const BAND_M: float = 0.8

static var _mats: Dictionary = {}


## [surface, colour] of one of the land's own keys, or [] for a key of the kit.
static func own_route(key: String) -> Array:
	var at: int = key.find(":")
	var surface: String = key.substr(0, at) if at > 0 else key
	if not surface in ["tin", "bone", "scrub"]:
		return []
	var c: Color = Color.html(key.substr(at + 1))
	c.a = 0.0
	return [surface, c]


func _route(key: String) -> Array:
	var own: Array = own_route(key)
	return own if not own.is_empty() else super(key)


## The colour of the rock `y` metres up its own mesh: the shader's beds without the noise.
static func bed_colour(y: float) -> Color:
	var at: float = maxf((y + 4.0) / BAND_M, 0.0)
	return BEDS[int(at) % BEDS.size()].lerp(BEDS[(int(at) + 1) % BEDS.size()], smoothstep(0.5, 1.0, fmod(at, 1.0)))


static func material(surface: String, broken: bool) -> Material:
	if surface == "spoil":
		if not _mats.has(surface):
			var sm: StandardMaterial3D = AssetLib.pbr_material("dry_ground_rocks", 0.16, Color(0.42, 0.35, 0.32), true)
			sm.metallic_specular = 0.1
			_mats[surface] = sm
		return _mats[surface]
	var key: String = surface + (":r" if broken and surface == "tin" else "")
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	match surface:
		"strata":
			m.shader = preload("res://planet/planets/ochre/ochre_land_rock.gdshader")
			m.set_shader_parameter("tex", AssetLib.tex("quarry_wall", "diff"))
			m.set_shader_parameter("nrm", AssetLib.tex("quarry_wall", "nor_gl"))
			var beds := PackedVector3Array()
			for c: Color in BEDS:
				beds.append(Vector3(c.r, c.g, c.b))
			m.set_shader_parameter("bands", beds)
			m.set_shader_parameter("band_m", BAND_M)
		"tin":
			m.shader = preload("res://planet/planets/ochre/ochre_land_tin.gdshader")
			m.set_shader_parameter("tex", AssetLib.tex("corrugated_iron", "diff"))
			m.set_shader_parameter("nrm", AssetLib.tex("corrugated_iron", "nor_gl"))
			m.set_shader_parameter("worn", 0.85 if broken else 0.3)
		"sand":
			m.shader = preload("res://planet/planets/ochre/ochre_land_sand.gdshader")
			m.set_shader_parameter("tex", AssetLib.tex("red_laterite_soil_stones", "diff"))
		_:
			m.shader = preload("res://planet/planets/ochre/ochre_land_plain.gdshader")
			m.set_shader_parameter("sway", 1.0 if surface == "scrub" else 0.0)
	_mats[key] = m
	return m
