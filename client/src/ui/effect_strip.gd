extends ScrollContainer

const Kit = preload("kit.gd")
# Khung 2230x1080: dải nằm cùng hàng với biển cấp và nút Đội ngũ.
const WIDTH := 66
const EDGE := 52
const HEIGHT := 78
const SPARE := 8                                             # chữ dưới ô đầu rộng hơn ô, chừa chỗ bên trái để không bị cắt
const LEFT := 520.0
const TOP := 227.0
const COMPACT := Vector2(516,68)                             # trong dải thu gọn, sau nút PK (KiemTheMobile#429)
const FOLD := 84.0                                           # chừa cho nút mở lại ở cuối dải thu gọn
const ICONS := 933.0                                         # từ mép phải tới mép trái cột nút thứ tư của top_functions.gd
var row := GridContainer.new()
var slots := []
var compact := false

func _ready():
	vertical_scroll_mode = SCROLL_MODE_DISABLED
	horizontal_scroll_mode = SCROLL_MODE_SHOW_NEVER
	follow_focus = false
	row.add_theme_constant_override("h_separation",0)
	row.add_theme_constant_override("v_separation",0)
	add_child(row)
	var inset := StyleBoxEmpty.new()
	inset.content_margin_left = SPARE
	add_theme_stylebox_override("panel",inset)
	hide()

var kit = null

var rim:StyleBox

func dress(next):
	kit = next
	rim = kit.box("chung/o_thuong",0.22)

func make_slot() -> Dictionary:
	var box := Control.new()
	box.custom_minimum_size = Vector2(WIDTH,HEIGHT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.focus_mode = Control.FOCUS_NONE
	button.size = Vector2(EDGE,EDGE)
	box.add_child(button)
	var picture := TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = button.size
	button.add_child(picture)
	var label := Label.new()
	label.position = Vector2((EDGE-WIDTH)/2.0,EDGE)
	label.size = Vector2(WIDTH,26)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",21)
	label.add_theme_constant_override("outline_size",5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)
	if kit:
		kit.caption(label,23)
		label.position.y = EDGE-7
		for state in kit.STATES:
			button.add_theme_stylebox_override(state,rim)
		picture.position = Vector2(4,4)
		picture.size = button.size-Vector2(8,8)
	return {"button":button,"picture":picture,"label":label,"effect":{},"sheet":null,"box":box}

func refresh(entries:Array,textures:Dictionary,margin:float,view:Vector2) -> Array:
	var added := []
	visible = not entries.is_empty()
	# Dải dừng trước cụm nút hoạt động. Không đủ chỗ thì xếp hai hàng, vẫn nằm trên khung mục tiêu.
	scale = Vector2.ONE*minf(view.x/2230,view.y/1080)
	var corner := COMPACT if compact else Vector2(LEFT,TOP)
	var room := maxf(WIDTH,(view.x-margin*2)/scale.x-ICONS-corner.x-(FOLD if compact else 0.0))
	var fit := floori(room/WIDTH)
	if compact:                                              # một hàng, dải dài theo số hiệu ứng
		row.columns = maxi(1,entries.size())
		room = mini(fit,entries.size())*WIDTH-(WIDTH-EDGE)/2
	else:
		row.columns = maxi(fit,ceili(entries.size()/2.0))
	position = (corner-Vector2(SPARE,0))*scale+Vector2(margin,0)
	size = Vector2(room+SPARE,HEIGHT*(2 if entries.size()>fit and not compact else 1))
	while slots.size()>entries.size():
		var slot:Dictionary = slots.pop_back()
		row.remove_child(slot.box)
		slot.box.queue_free()
	for i in entries.size():
		if i>=slots.size():
			var created := make_slot()
			slots.append(created)
			added.append(created)
		var target:Dictionary = slots[i]
		var effect:Dictionary = entries[i]
		var sheet = textures.get("skill_icons")
		if not is_same(effect,target.effect) or target.sheet!=sheet:
			target.effect = effect
			target.sheet = sheet
			target.picture.texture = Kit.skill(textures,effect.icon)
		if target.label.text!=effect.timer:
			target.label.text = effect.timer
			if kit:
				target.label.add_theme_font_size_override("font_size",kit.Fit.points(kit.font(kit.BRIGHT),effect.timer,target.label.size,23,14,false))
	return added

func hits() -> Array:
	var result := []
	if is_visible_in_tree():
		for slot in slots:
			var rect := get_global_rect().intersection(slot.button.get_global_rect())
			if rect.has_area():
				result.append([rect,slot])
	return result
