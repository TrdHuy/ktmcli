extends Control

const CAPACITY := 4
const HOLD := 5.0
const FADE := 2.0
const SPEED := 200.0
const PAUSE := 2.0
const SCALE := 720.0/1080.0
var messages := []
var action_top := INF
var waiting := []
var marquee := ColorRect.new()
var caption := Label.new()
var distance := 0.0
var gap := 0.0

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	marquee.mouse_filter = MOUSE_FILTER_IGNORE
	marquee.clip_contents = true
	marquee.size = Vector2(1177,58)*SCALE
	marquee.color = Color(0,0,0,0.65)
	marquee.hide()
	add_child(marquee)
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size",24)
	caption.add_theme_color_override("font_color",Color("ffcf68"))
	marquee.add_child(caption)
	set_process(false)

func layout(view:Vector2):
	size = view
	marquee.position = Vector2((view.x-marquee.size.x)*0.5,144)

static func plain(text:String) -> String:
	return RegEx.create_from_string("</?[a-zA-Z][^>]*>").sub(text,"",true)

func push(message:String):
	if message.is_empty():
		return
	if messages.size()>=CAPACITY:
		messages.pop_front().node.free()
	var node := Label.new()
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size",20)
	node.add_theme_constant_override("outline_size",5)
	node.text = plain(message)
	add_child(node)
	messages.append({"node":node,"age":0.0})
	set_process(true)

func broadcast(message:String):
	waiting.append(plain(message))
	set_process(true)

func reset():
	for entry in messages:
		entry.node.free()
	messages.clear()
	waiting.clear()
	marquee.hide()
	caption.text = ""
	gap = 0
	set_process(false)

func _process(dt:float):
	var y := size.y-118
	for i in range(messages.size()-1,-1,-1):
		var entry:Dictionary = messages[i]
		entry.age += dt
		var label:Label = entry.node
		if entry.age>=HOLD+FADE:
			label.free()
			messages.remove_at(i)
			continue
		label.modulate.a = clampf((HOLD+FADE-entry.age)/FADE,0,1)
		label.size.x = size.x
		y = minf(y,action_top-label.size.y-8)
		label.position = Vector2(0,y)
		y -= label.size.y
	if gap>0:
		gap = maxf(0.0,gap-dt)
		if gap==0:
			marquee.hide()
	if not marquee.visible and not waiting.is_empty():
		caption.text = waiting.pop_front()
		caption.reset_size()
		distance = 1137*SCALE
		marquee.show()
	if marquee.visible and gap==0:
		distance -= dt*SPEED*SCALE
		if distance < -caption.get_minimum_size().x:
			distance = 1137*SCALE
			gap = PAUSE
		caption.position = Vector2(distance,(marquee.size.y-caption.size.y)*0.5)
	set_process(not messages.is_empty() or marquee.visible or not waiting.is_empty())
