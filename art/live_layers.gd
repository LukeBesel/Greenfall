class_name LiveLayers
extends RefCounted
## Changes the layers of something that is already standing in the world. Always use this instead of
## `node.layers = x` once the node may have been drawn.
##
## Godot 4.7.2 notes which lamp shines on which mesh, and forgets that note only while the lamp's mask
## and the mesh's layers still match (RendererSceneCull::_instance_unpair). A mesh moved to layer 0
## under a lamp therefore stayed in the lamp's list. Once one of the two was freed the game crashed:
## "BUG, indexing did not unpair geometries from light", then signal 11. Hidden for the moment of the
## change, the notes are cleared with the old layers and made again with the new ones.


static func put(node: VisualInstance3D, layers: int) -> void:
	if node.layers == layers:
		return
	var id := node.get_instance()
	RenderingServer.instance_set_visible(id, false)
	node.layers = layers
	RenderingServer.instance_set_visible(id, node.is_visible_in_tree())


## The same for what a lamp shines on.
static func shine_on(lamp: Light3D, mask: int) -> void:
	if lamp.light_cull_mask == mask:
		return
	var id := lamp.get_instance()
	RenderingServer.instance_set_visible(id, false)
	lamp.light_cull_mask = mask
	RenderingServer.instance_set_visible(id, lamp.is_visible_in_tree())
