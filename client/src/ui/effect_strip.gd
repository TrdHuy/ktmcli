extends ScrollContainer

const Kit = preload("kit.gd")
const WIDTH := 52
const EDGE := 42
const HEIGHT := 61
const SPARE := 8                                             # chữ dưới ô đầu rộng hơn ô, chừa chỗ bên trái để không bị cắt
const ICONS := 779.0/2230                                     # top_functions.gd: từ mép phải tới mép trái cột nút thứ tư
var row := GridContainer.new()
var slots := []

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

func dress(next):
	kit = next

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
	label.position = Vector2(-5,41)
	label.size = Vector2(WIDTH,20)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",15)
	label.add_theme_constant_override("outline_size",5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)
	if kit:
		kit.caption(label,17)
		label.position.y = 34
		for state in kit.STATES:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	return {"button":button,"picture":picture,"label":label,"effect":{},"sheet":null,"box":box}

func refresh(entries:Array,textures:Dictionary,margin:float,view_width:float) -> Array:
	var added := []
	visible = not entries.is_empty()
	# Dải dừng trước cụm nút hoạt động. Không đủ chỗ thì xếp hai hàng, vẫn nằm trên khung mục tiêu.
	var room := maxf(WIDTH,view_width*(1-ICONS)-margin*2-342-12)
	var fit := floori(room/WIDTH)
	var lines := 2 if entries.size()>fit else 1
	row.columns = maxi(fit,ceili(entries.size()/2.0))
	position = Vector2(margin+342-SPARE,48 if lines==1 else 0)
	size = Vector2(room+SPARE,HEIGHT*lines)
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
				target.label.add_theme_font_size_override("font_size",kit.Fit.points(kit.font(kit.TEXT),effect.timer,target.label.size,17,11,false))
	return added

func hits() -> Array:
	var result := []
	if is_visible_in_tree():
		for slot in slots:
			var rect := get_global_rect().intersection(slot.button.get_global_rect())
			if rect.has_area():
				result.append([rect,slot])
	return result
