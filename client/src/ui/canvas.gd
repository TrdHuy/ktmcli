extends Control

# Cửa sổ vừa hiện, nội dung còn có thể đổi trong khung này. Rồi tới lúc biết chắc cửa sổ nào mở, cửa sổ nào đóng.
signal appearing(window:Control)
signal settled(fresh:Array,gone:Array)

# MainGame draws these branches in sibling order. The HUD belongs inside
# Dynamic UI so a later modal always covers it, even after a HUD rebuild.
var underlay := Control.new()
var dynamic := Control.new()
var main := Control.new()
var on_top := Control.new()
var persistent := Control.new()
# Branches of Dynamic UI as mounted, and its open windows from oldest to newest.
var mounted := []
var opened := []
var known := []                                              # opened của lần xếp trước

func _init():
	set_process(false)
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
	if not top and node not in mounted:
		mounted.append(node)

# Unity builds a window when it opens and destroys it when it closes, so the
# newest one is always the last sibling. Windows here stay mounted and only hide.
func add_window(window:Control):
	window.visibility_changed.connect(note_window.bind(window))

func note_window(window:Control):
	if window.visible and window not in opened:
		opened.append(window)
		appearing.emit(window)
	# A refresh may hide and show a window in one go. Unity edits it in place,
	# so wait until the frame settles before treating it as closed.
	set_process(true)

func _process(_delta):
	set_process(false)
	arrange()

func arrange():
	mounted = mounted.filter(func(node): return is_instance_valid(node) and node in dynamic.get_children())
	opened = opened.filter(func(window): return is_instance_valid(window) and window.visible)
	var order := mounted.duplicate()
	for window in opened:
		for node in mounted:
			if node==window or node.is_ancestor_of(window):
				order.erase(node)
				order.append(node)
	# The HUD keeps the bottom of Dynamic UI.
	for i in order.size():
		dynamic.move_child(order[i],i+1)
	var before := known.filter(func(window): return is_instance_valid(window))
	known = opened.duplicate()
	var fresh := known.filter(func(window): return window not in before)
	var gone := before.filter(func(window): return window not in known)
	if fresh or gone:
		settled.emit(fresh,gone)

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
	return topmost(node,point)!=null

# Nút nhận cú chạm ở điểm này, null khi không có.
static func topmost(node:Node,point:Vector2) -> Control:
	if node is Viewport or (node is CanvasItem and not node.visible):
		return null
	if node is Control:
		var stop:bool = node.get_mouse_filter_with_override()==MOUSE_FILTER_STOP
		if stop or node.clip_contents:
			var transform:Transform2D = node.get_global_transform_with_canvas()
			if transform.determinant()==0:
				return null
			var inside := Rect2(Vector2.ZERO,node.size).has_point(transform.affine_inverse()*point)
			if node.clip_contents and not inside:
				return null
			for i in range(node.get_child_count()-1,-1,-1):
				var above := topmost(node.get_child(i),point)
				if above:
					return above
			return node if inside and stop else null
	for i in range(node.get_child_count()-1,-1,-1):
		var found := topmost(node.get_child(i),point)
		if found:
			return found
	return null
