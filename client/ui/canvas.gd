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

# A touch which started in the world has no GUI capture. Godot can deliver
# its release to the world even after a panel appears above the target.
func blocks_release(point:Vector2) -> bool:
	return is_visible_in_tree() and covers(self,point)

static func covers(node:Node,point:Vector2) -> bool:
	if node is Viewport or (node is CanvasItem and not node.visible):
		return false
	if node is Control:
		var stop:bool = node.get_mouse_filter_with_override()==MOUSE_FILTER_STOP
		if stop or node.clip_contents:
			var transform:Transform2D = node.get_global_transform_with_canvas()
			if transform.determinant()==0:
				return false
			var inside := Rect2(Vector2.ZERO,node.size).has_point(transform.affine_inverse()*point)
			if inside and stop:
				return true
			if node.clip_contents and not inside:
				return false
	for i in range(node.get_child_count()-1,-1,-1):
		if covers(node.get_child(i),point):
			return true
	return false
