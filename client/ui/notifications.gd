extends Control

const CAPACITY := 4
const HOLD := 5.0
const FADE := 2.0
const SPEED := 200.0
const PAUSE := 2.0
const Markup = preload("res://ui/hud/markup.gd")
var messages := []
var action_top := INF
var waiting := []
var marquee := TextureRect.new()
var window := Control.new()
var caption := RichTextLabel.new()
var distance := 0.0
var gap := 0.0

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	marquee.mouse_filter = MOUSE_FILTER_IGNORE
	marquee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	marquee.size = Vector2(1175,84)
	marquee.hide()
	add_child(marquee)
	window.mouse_filter = MOUSE_FILTER_IGNORE
	window.clip_contents = true
	window.size = Vector2(1100.1202,100)
	window.position = (marquee.size-window.size)/2
	marquee.add_child(window)
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	caption.bbcode_enabled = true
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.scroll_active = false
	caption.fit_content = true
	caption.add_theme_font_size_override("normal_font_size",36)
	caption.add_theme_color_override("default_color",Color.WHITE)
	window.add_child(caption)
	set_process(false)

func layout(view:Vector2):
	size = view
	var factor := minf(view.x/2230,view.y/1080)
	marquee.scale = Vector2.ONE*factor
	marquee.position = Vector2(view.x/2,0)+Vector2(-587.5,216+97.13379/2-42)*factor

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
	waiting.append(Markup.colors(message))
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
		distance = 1137
		marquee.show()
	if marquee.visible and gap==0:
		distance -= dt*SPEED
		if distance < -caption.get_content_width():
			distance = 1137
			gap = PAUSE
		caption.position = Vector2(distance,(window.size.y-caption.size.y)*0.5)
	set_process(not messages.is_empty() or marquee.visible or not waiting.is_empty())
