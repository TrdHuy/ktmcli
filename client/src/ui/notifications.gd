extends Control

const CAPACITY := 4
const HOLD := 5.0
const FADE := 2.0
const SPEED := 200.0
const PAUSE := 2.0
const Markup = preload("res://ui/hud/markup.gd")
var messages := []
var action_top := INF
var tip_scale := 1.0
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

	if not is_equal_approx(factor,tip_scale):
		tip_scale = factor
		for entry in messages:
			resize_tip(entry.node)

func resize_tip(node:RichTextLabel):
	node.add_theme_font_size_override("normal_font_size",maxi(1,roundi(30*tip_scale)))
	node.size = Vector2(800*tip_scale,0)
	node.size.y = node.get_content_height()

func push(message:String):
	if message.is_empty():
		return
	if messages.size()>=CAPACITY:
		messages.pop_front().node.free()
	var node := RichTextLabel.new()
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.scroll_active = false
	node.bbcode_enabled = true
	node.add_theme_color_override("default_color",Color(0.4669811,1,0.980357))
	node.add_theme_constant_override("outline_size",5)
	node.text = Markup.colors(message)
	add_child(node)
	resize_tip(node)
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
	# Main canvas uses an upper center anchor and a bottom pivot.
	var y := minf(238*tip_scale,action_top-8)
	for i in range(messages.size()-1,-1,-1):
		var entry:Dictionary = messages[i]
		entry.age += dt
		var label:RichTextLabel = entry.node
		if entry.age>=HOLD+FADE:
			label.free()
			messages.remove_at(i)
			continue
		label.modulate.a = clampf((HOLD+FADE-entry.age)/FADE,0,1)
		y -= label.size.y
		label.position = Vector2((size.x-label.size.x)/2,y)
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
