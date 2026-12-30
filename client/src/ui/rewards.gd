extends Control

signal began                                                  # món đầu của một đợt, các món tới khi đợt còn chạy thì không báo nữa

const EACH := 0.3                                            # giây giữa hai món, đủ để tên món trước đã nhấc lên
var queue := []
var pending := {}
var next := EACH
var textures := {}
var kit = null

func dress(next):
	if next.ready([]):
		kit = next

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func clear():
	for child in get_children():
		child.queue_free()
	clear_pending()
	next = EACH

func clear_pending():
	queue.clear()
	pending.clear()

func push(item:Dictionary,fallback:Array=[]):
	if item.count<=0:
		return
	if queue.is_empty() and get_child_count()==0:
		began.emit()
	if pending.has(item.id):
		pending[item.id].count += item.count
	else:
		queue.append(item.id)
		pending[item.id] = item.duplicate()
		if fallback:
			pending[item.id].fallback = fallback

func take(dt:float) -> Dictionary:
	next -= dt
	if next>0:
		return {}
	next = EACH
	if queue.is_empty():
		return {}
	var id:int = queue.pop_front()
	var result:Dictionary = pending[id]
	pending.erase(id)
	return result

func _process(dt:float):
	for index in get_child_count():
		get_child(index).advance(dt,size)
	var item := take(dt)
	if item.is_empty():
		return
	var hint := preload("reward_hint.gd").new()
	hint.kit = kit
	add_child(hint)
	hint.present(item,textures,size)
	print("ITEM_HINT amount=",item.count)
