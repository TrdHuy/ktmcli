extends Control

const CAPACITY := 4
const HOLD := 5.0
const FADE := 2.0
const SPEED := 200.0
const PAUSE := 2.0
const BACKLOG := 3                                            # số tin giữ lại lúc dải phải chờ, tin cũ hơn thì bỏ
const Markup = preload("markup.gd")
# Hình của bộ Thủy Mặc cần cho dòng báo và dải chạy ngang, xem kit.gd.
const ART := ["chung/toast","chung/marquee"]
const TOAST_LINING := [0.04,0.13]                             # phần trên và dưới lòng dải mực dành cho viền vàng, so với chiều cao dải
const TOAST_ENDS := 240.0                                     # đầu bút lông và mây ở mỗi đầu hình, chữ không đè lên
var kit = null
var messages := []
var action_top := INF
var tip_scale := 1.0
var waiting := []
var marquee := TextureRect.new()
var window := Control.new()
var caption := RichTextLabel.new()
var distance := 0.0
var gap := 0.0
var held := false                                             # đang mở bảng, dải chạy ngang chờ để không che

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
	Markup.resize(caption,36)
	caption.add_theme_color_override("default_color",Color.WHITE)
	window.add_child(caption)
	set_process(false)

# Dải chạy ngang rộng thêm hai đầu mây, khoảng chữ chạy giữ nguyên.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	marquee.texture = null
	var band:Panel = kit.panel("chung/marquee",Rect2(-75,8,1325,68))
	marquee.add_child(band)
	marquee.move_child(band,0)
	kit.write(caption,kit.TEXT,42,kit.CREAM)
	for entry in messages:
		resize_tip(entry.node)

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
	if kit:
		fit_toast(node)
		return
	Markup.resize(node,maxi(1,roundi(30*tip_scale)))
	node.size = Vector2(800*tip_scale,0)
	node.size.y = node.get_content_height()

# Dải mực dài vừa câu chữ. Chữ vẫn xuống dòng ở 800 như trước, cao bao nhiêu thì hình phóng theo bấy nhiêu.
func fit_toast(node:RichTextLabel):
	var ground = kit.box("chung/toast")
	kit.write(node,kit.TEXT,maxi(1,roundi(34*tip_scale)),kit.CREAM)
	node.add_theme_constant_override("outline_size",0)
	node.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	node.size = Vector2(800*tip_scale,0)
	var extent := Vector2(node.get_content_width()+4+node.get_theme_font_size("normal_font_size")*kit.TAIL,
		node.get_content_height()/(1-TOAST_LINING[0]-TOAST_LINING[1]))
	var ends:float = TOAST_ENDS*extent.y/ground.picture.get_height()
	ground.content_margin_left = ends
	ground.content_margin_right = ends
	ground.content_margin_top = TOAST_LINING[0]*extent.y
	ground.content_margin_bottom = TOAST_LINING[1]*extent.y
	node.add_theme_stylebox_override("normal",ground)
	node.size = extent+Vector2(2*ends,0)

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
	if held:
		trim()
	set_process(true)

func trim():
	waiting = waiting.slice(-BACKLOG)

# Mở bảng thì dải nhường chỗ. Đóng bảng thì tin đang chạy dở chạy lại từ đầu, rồi tới các tin đang chờ.
func hold(on:bool):
	if held==on:
		return
	held = on
	if held:
		if marquee.visible and gap==0 and caption.text:
			waiting.push_front(caption.text)
		trim()
		marquee.hide()
		gap = 0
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
	if not held and not marquee.visible and not waiting.is_empty():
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
	set_process(not messages.is_empty() or marquee.visible or not held and not waiting.is_empty())
