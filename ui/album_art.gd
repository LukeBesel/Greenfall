extends RefCounted
## The record sleeves show these places before the fall. No present-day bots
## or debris in the photographs. Keep IDs stable when the catalog is reordered.

const SHEET: Texture2D = preload("res://ui/juno_sleeves.png")
const PRESSINGS := [
	"sunbaked", "greenfall_main", "fall_of_lm1",
	"morning_shift", "harbor_lights", "pocket_orbit",
	"dune_caravan", "strip_mine_shuffle", "clean_sweep",
]
const ARCHIVE: Texture2D = preload("res://ui/old_world_records.png")
const SECOND := [
	"sprout_step", "neon_gutters", "old_town_at_rest",
	"verdance_in_bloom", "glass_dunes", "low_tide_lofi",
	"salt_and_sails", "aurora_drift", "ember_market",
]
const WAVES: JSON = preload("res://data/album_waves.json")
static var _cache := {}


static func sleeve(id: String) -> AtlasTexture:
	if _cache.has(id):
		return _cache[id]
	var sheet := SHEET
	var tile := PRESSINGS.find(id)
	if tile < 0:
		sheet = ARCHIVE
		tile = SECOND.find(id)
	if tile < 0:
		return null
	var extent := sheet.get_size() / 3.0
	var image := AtlasTexture.new()
	image.atlas = sheet
	# Inset the print by a few pixels to keep neighboring colors out of the mipmaps.
	image.region = Rect2(Vector2(tile % 3, tile / 3) * extent, extent).grow(-6.0)
	image.filter_clip = true
	_cache[id] = image
	return image


static func photo() -> TextureRect:
	var view := TextureRect.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	return view


static func envelope(id: String) -> Array:
	return WAVES.data.get(id, [])
