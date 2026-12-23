class_name TitleCast
## Who and what the title shows that names much of the game: Lumi and his look, Juno and the crash
## site (ui/title_cinematic.gd), and the shaders of a first launch. The title reaches this only
## through Later, so its litter, its props and its menu are made while these scripts still compile.

## A world picked on the title: what its player owns moves to the profile first (CradleMode.select_world).
const LockerItems := preload("res://systems/locker_items.gd")


static func shaders() -> void:
	await ShaderPreheat.title()


## Lumi in the look of the save that Continue opens.
static func lumi(save: Dictionary) -> PatchModel:
	var model := PatchModel.new()
	var flags: Dictionary = save.get("flags", {})
	model.set_meta("lumi_style", LumiStyle.from_save_flags(flags, str(flags.get("patch_skin", ""))))  # [style]
	return model


static func film() -> TitleCinematic:
	return TitleCinematic.new()


## The loading screen's last step names the same scripts.
static func warm_up() -> ShaderWarmup:
	return ShaderWarmup.new()
