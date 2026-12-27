extends Control

const Prompt = preload("message_box.gd")

# Each ordinary notification owns its editor and reply target until answered.
# The independent account dialog never enters this stack.
var stack := []
var kit = null
var completed := []
var edit:LineEdit:
	get:
		return stack.back().edit if stack else null

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func layout(view:Vector2):
	size = view
	for box in stack:
		box.layout(view)

func present(row:Dictionary):
	if row.has("pin"):
		return
	collect_closed()
	var box := Prompt.new()
	add_child(box)
	if kit:
		box.dress(kit)
	box.layout(size)
	box.present(row)
	if not box.visible:
		box.free()
		return
	if stack:
		stack.back().hide()
	stack.append(box)
	show()

func take_warning() -> String:
	if stack.is_empty():
		return ""
	var text:String = stack.back().warning
	stack.back().warning = ""
	return text

func collect_closed():
	if stack.is_empty() or stack.back().visible:
		return
	var box = stack.pop_back()
	completed.append_array(box.events)
	box.free()
	if stack:
		stack.back().show()
	else:
		hide()

func drain() -> Array:
	collect_closed()
	var result := completed
	completed = []
	return result

func dismiss():
	completed.clear()
	for box in stack:
		box.dismiss()
		box.free()
	stack.clear()
	hide()
