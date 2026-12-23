class_name ProgressSheet
extends RefCounted
## The two small pictures behind the progress globe (ui/progress_globe.gd):
##   index   which big hex of the far shell lies at each longitude and latitude (never changes)
##   share   per big hex: R its cleaned share, G the area Lumi is in, B ground the planet's % counts,
##           A water
## A hex counts as clean by the same rule as the percentages (SphereCells.is_dirty, base ground left
## out), so what is lit is what the numbers say. The full count runs on a worker thread; after that
## only big hexes that changed are counted again.

const INDEX := Vector2i(768, 384)

static var _index_cells: int = 0
static var _index: ImageTexture

var share: ImageTexture
var last_us: int = 0  # what the last full count took on its thread

var _shell: SphereShell
var _regions: Array[PackedInt32Array] = []
var _img: Image
var _index_img: Image
var _area: int = -1
var _area_drawn: int = -2
var _dirty: Dictionary = {}
var _task: int = -1
var _stop: bool = false


func setup(shell: SphereShell, regions: Array[PackedInt32Array]) -> void:
	_shell = shell
	_regions = regions


func ready() -> bool:
	return share != null and index() != null


func index() -> ImageTexture:
	return _index if _shell and _index_cells == _shell.coarse.cell_count() else null


## The panel opens: count the whole planet afresh and follow changes until stop().
func start(area: int) -> void:
	_area = area
	_dirty.clear()
	if not _shell.cells.cell_changed.is_connected(_on_cell):
		_shell.cells.cell_changed.connect(_on_cell)
	if _task < 0:
		_stop = false
		_task = WorkerThreadPool.add_task(_count_all.bind(_shell.cells.state, _shell.cells.junk, _shell.cells.flags, index() == null), false, "progress globe")


func stop() -> void:
	if _shell and _shell.cells.cell_changed.is_connected(_on_cell):
		_shell.cells.cell_changed.disconnect(_on_cell)


## The scene is going: the thread must not outlive the planet it reads.
func close() -> void:
	stop()
	_stop = true
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func set_area(area: int) -> void:
	_area = area


## Main thread, a few times a second while open. True when the pictures are ready to draw.
func sync() -> bool:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return ready()
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _index_img:
			_index = ImageTexture.create_from_image(_index_img)
			_index_cells = _shell.coarse.cell_count()
			_index_img = null
		_area_drawn = -2
	if _img == null:
		return false
	var changed := not _dirty.is_empty()
	if changed:
		var cells := _shell.cells
		for c: int in _dirty:
			_count(c, cells.state, cells.junk, cells.flags)
		_dirty.clear()
	if _area_drawn != _area:
		_draw_area(_area_drawn, 0.0)
		_draw_area(_area, 1.0)
		_area_drawn = _area
		changed = true
	if share == null:
		share = ImageTexture.create_from_image(_img)
	elif changed:
		share.update(_img)
	return ready()


## What the picture says about a big hex (tests).
func share_of(c: int) -> Color:
	@warning_ignore("integer_division")
	return _img.get_pixel(c % SphereShell.TEX_W, c / SphereShell.TEX_W)


func _on_cell(cell: int) -> void:
	_dirty[_shell.owner_of(cell)] = true


func _count_all(state: PackedByteArray, junk: PackedFloat32Array, flags: PackedByteArray, with_index: bool) -> void:
	var t0 := Time.get_ticks_usec()
	var n := _shell.coarse.cell_count()
	@warning_ignore("integer_division")
	var img := Image.create(SphereShell.TEX_W, (n + SphereShell.TEX_W - 1) / SphereShell.TEX_W, false, Image.FORMAT_RGBA8)
	var counted := PackedInt32Array()
	counted.resize(n)
	for reg: PackedInt32Array in _regions:
		for cell: int in reg:
			counted[_shell.owner_of(cell)] += 1
	for c: int in n:
		if _stop:
			return
		var b := clampf(float(counted[c]) / maxf(1.0, _shell.members_of(c).size()) * 2.0, 0.0, 1.0)
		@warning_ignore("integer_division")
		img.set_pixel(c % SphereShell.TEX_W, c / SphereShell.TEX_W, _shares(c, state, junk, flags, b))
	_img = img
	if with_index:
		_index_img = _make_index()
	last_us = Time.get_ticks_usec() - t0


func _shares(c: int, state: PackedByteArray, junk: PackedFloat32Array, flags: PackedByteArray, counted: float) -> Color:
	var members := _shell.members_of(c)
	var land := 0
	var clean := 0
	var water := 0
	for i: int in members:
		var s := state[i]
		if s == PlanetData.State.WATER:
			water += 1
		elif not (flags[i] & SphereCells.F_HUB):
			land += 1
			if s != PlanetData.State.JUNK or junk[i] <= SphereCells.CLEAN_LEFT:
				clean += 1
	return Color(float(clean) / maxf(1.0, land), 0.0, counted, float(water) / maxf(1.0, members.size()))


func _count(c: int, state: PackedByteArray, junk: PackedFloat32Array, flags: PackedByteArray) -> void:
	var was := share_of(c)
	var now := _shares(c, state, junk, flags, was.b)
	now.g = was.g
	@warning_ignore("integer_division")
	_img.set_pixel(c % SphereShell.TEX_W, c / SphereShell.TEX_W, now)


func _draw_area(area: int, value: float) -> void:
	if area < 0 or area >= _regions.size():
		return
	var seen: Dictionary = {}
	for cell: int in _regions[area]:
		var c := _shell.owner_of(cell)
		seen[c] = int(seen.get(c, 0)) + 1
	for c: int in seen:
		var p := share_of(c)
		p.g = value * clampf(float(seen[c]) / maxf(1.0, _shell.members_of(c).size()) * 2.0, 0.0, 1.0)
		@warning_ignore("integer_division")
		_img.set_pixel(c % SphereShell.TEX_W, c / SphereShell.TEX_W, p)


func _make_index() -> Image:
	var data := PackedByteArray()
	data.resize(INDEX.x * INDEX.y * 2)
	var grid := _shell.coarse
	var o := 0
	var start := 0
	for y: int in INDEX.y:
		if _stop:
			return null
		var lat := PI * (y + 0.5) / INDEX.y
		var ring := sin(lat)
		var up := cos(lat)
		var hint := start
		for x: int in INDEX.x:
			var lon := TAU * ((x + 0.5) / INDEX.x - 0.5)
			hint = grid.walk(Vector3(cos(lon) * ring, up, sin(lon) * ring), hint)
			if x == 0:
				start = hint
			data[o] = hint & 255
			data[o + 1] = hint >> 8
			o += 2
	return Image.create_from_data(INDEX.x, INDEX.y, false, Image.FORMAT_RG8, data)
