extends Control

# MainGame draws these branches in sibling order. The HUD belongs inside
# Dynamic UI so a later modal always covers it, even after a HUD rebuild.
var underlay := Control.new()
var dynamic := Control.new()
var main := Control.new()
var on_top := Control.new()
var persistent := Control.new()

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for layer in [underlay,dynamic,on_top,persistent]:
		add_child(layer)
	dynamic.add_child(main)
	for layer in [underlay,dynamic,main,on_top,persistent]:
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

static func create_ui(prefab:Resource) -> Node:
	# Assets are resolved by the caller before construction, as for other
	# preloaded UI scripts. Mounting is a separate operation.
	if prefab is PackedScene:
		return prefab.instantiate()
	if prefab is Script and prefab.can_instantiate() and ClassDB.is_parent_class(prefab.get_instance_base_type(),"Node"):
		return prefab.new()
	return null

func attach(layer:Control,node:Node):
	if node in layer.get_children():
		return
	# An instantiated child still has a sibling index before entering the tree.
	if node.get_index(true)>=0:
		node.reparent(layer,false)
	else:
		layer.add_child(node)

func add_underlay(node:Node):
	attach(underlay,node)

func add_main(node:Node):
	attach(main,node)

func add_ui(node:Node,top:=false):
	attach(on_top if top else dynamic,node)

func add_static(node:Node):
	attach(persistent,node)

func remove_ui(node:Node):
	if is_instance_valid(node) and is_ancestor_of(node) and node not in [underlay,dynamic,main,on_top,persistent]:
		node.queue_free()

func destroy_main():
	for child in main.get_children():
		child.queue_free()

func destroy_dynamic():
	destroy_main()
	for child in dynamic.get_children():
		if child!=main:
			child.queue_free()

func destroy_top():
	for child in on_top.get_children():
		child.queue_free()

func destroy_underlay():
	for child in underlay.get_children():
		child.queue_free()
