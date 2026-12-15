extends Control

const HintButton = preload("res://ui/hint_button.gd")
const LABELS := ["Kỳ trân các","Vỏ sò","Nạp đầu","Phúc lợi","Hoạt động","Xếp hạng","Chúc phúc"]
const CAPTIONS := ["Cửa\nhàng","Quay\nsò","Quà\nnạp đầu","Phúc\nlợi","Hoạt\nđộng","Bảng\nxếp hạng","Chúc\nphúc"]
const ACTIONS := ["shop","shells","first_recharge","welfare","agenda","rank","prayer"]
const DURATION := 0.2
var sheet:Texture2D
var buttons := []
var strip := HBoxContainer.new()
var fold := Button.new()
var unfold := Button.new()
var events := []
var expanded := true
var elapsed := 0.0

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(638,45)
	var clip := Control.new()
	clip.mouse_filter = MOUSE_FILTER_IGNORE
	clip.clip_contents = true
	clip.size = Vector2(590,45)
	add_child(clip)
	strip.size = clip.size
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	strip.add_theme_constant_override("separation",3)
	clip.add_child(strip)
	for i in LABELS.size():
		var button := HintButton.new()
		button.text = LABELS[i]
		button.add_theme_font_size_override("font_size",14)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.pressed.connect(select.bind(i))
		buttons.append(button)
		strip.add_child(button)
	for toggle in [fold,unfold]:
		toggle.size = Vector2(45,45)
		toggle.position = Vector2(593,0)
		toggle.text = "›" if toggle==fold else "‹"
		toggle.tooltip_text = "Thu gọn" if toggle==fold else "Mở rộng"
		toggle.pressed.connect(slide.bind(toggle==unfold))
		add_child(toggle)
	reset()
	if sheet:
		paint()

func region(index:int,edge:int) -> AtlasTexture:
	var sprite := AtlasTexture.new()
	sprite.atlas = sheet
	sprite.region = Rect2(index*110,0,edge,edge)
	sprite.filter_clip = true
	return sprite

func set_art(texture:Texture2D):
	if texture==sheet:
		return
	sheet = texture if texture and texture.get_size()==Vector2(1100,110) else null
	if buttons:
		paint()

func paint():
	var indicator := region(7,32) if sheet else null
	for i in buttons.size():
		buttons[i].set_art(region(i,110) if sheet else null,indicator,CAPTIONS[i],LABELS[i])
	for toggle in [fold,unfold]:
		toggle.icon = region(8 if toggle==fold else 9,50) if sheet else null
		toggle.expand_icon = true
		toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		toggle.text = "" if sheet else ("›" if toggle==fold else "‹")

func layout(view:Vector2):
	position = Vector2(minf(450,view.x-size.x),230)

func reset():
	set_process(false)
	expanded = true
	strip.position.y = 0
	strip.show()
	fold.show()
	unfold.hide()
	events.clear()
	for button in buttons:
		button.change(0)

func apply(states:Dictionary):
	# Only the first five actions correspond to server-controlled function IDs.
	for id in states:
		if id is int and id>=0 and id<5 and states[id] is int:
			buttons[id].change(states[id])

func select(index:int):
	if buttons[index].is_visible_in_tree() and not buttons[index].disabled:
		events.append({"op":"top_function","action":ACTIONS[index]})

func drain() -> Array:
	var batch := events
	events = []
	return batch

func slide(show_bar:bool):
	if expanded==show_bar or is_processing():
		return
	fold.hide()
	unfold.hide()
	strip.show()
	elapsed = 0
	set_process(true)

func _process(delta:float):
	elapsed += delta
	var t := minf(elapsed/DURATION,1)
	strip.position.y = -strip.size.y*(t if expanded else 1-t)
	if t>=1:
		set_process(false)
		expanded = not expanded
		strip.visible = expanded
		fold.visible = expanded
		unfold.visible = not expanded
