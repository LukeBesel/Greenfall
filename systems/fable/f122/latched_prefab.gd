extends SitePrefab
## [F122] SitePrefab with one rule added: a change that arrives while the town is still being built
## is remembered and applied once, when the build ends. Not wired into the game; it is the proposed
## change to planet/sites/site_prefab.gd in a form the tests can run (docs/fable/F122.md).
##
## Why: SitePrefab.set_stage / set_restoration / set_state call _restyle(), and _restyle() starts
## build() whenever there is no content yet. While a town builds across frames there is no content,
## so a level change in that window starts a second build beside the first. Both finish: the town
## stands twice (two "Content" nodes, the older one never freed) and `rebuilt` fires twice.

var _building: bool = false
var _stale: bool = false


func build() -> void:
	if _building:
		_stale = true  # asked again mid-build: once is enough, after this one
		return
	_building = true
	await super.build()
	_building = false
	if _stale:
		_stale = false
		_restyle()  # in place when the builder can, else one more build, never two at once


func _restyle() -> void:
	if _building:
		_stale = true
		return
	super._restyle()
