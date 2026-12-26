extends ScrollContainer

const WIDTH := 52
const EDGE := 42
const HEIGHT := 61
var row := GridContainer.new()
var slots := []

func _ready():
	vertical_scroll_mode = SCROLL_MODE_DISABLED
	horizontal_scroll_mode = SCROLL_MODE_SHOW_NEVER
	follow_focus = false
	row.add_theme_constant_override("h_separation",0)
	row.add_theme_constant_override("v_separation",0)
	add_child(row)
	hide()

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
	return {"button":button,"picture":picture,"label":label,"effect":{},"box":box}

func refresh(entries:Array,sheet:Texture2D,margin:float,view_width:float) -> Array:
	var added := []
	visible = not entries.is_empty()
	# Màn hẹp chỉ còn chỗ cho vài ô trước bản đồ nhỏ. Không đủ thì xếp hai hàng, vẫn nằm trên khung mục tiêu.
	var room := maxf(WIDTH,view_width/2-124-margin-342)
	var fit := floori(room/WIDTH)
	var lines := 2 if entries.size()>fit else 1
	row.columns = maxi(fit,ceili(entries.size()/2.0))
	position = Vector2(margin+342,48 if lines==1 else 0)
	size = Vector2(room,HEIGHT*lines)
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
		var picture:AtlasTexture = target.picture.texture
		var atlas = picture.atlas if picture else null
		if not is_same(effect,target.effect) or (effect.icon.size()>=4 and atlas!=sheet):
			target.effect = effect
			target.picture.texture = null
			if effect.icon.size()>=4 and sheet:
				var slice := AtlasTexture.new()
				slice.atlas = sheet
				slice.region = Rect2(effect.icon[0],effect.icon[1],effect.icon[2],effect.icon[3])
				target.picture.texture = slice
		target.label.text = effect.timer
	return added

func hits() -> Array:
	var result := []
	if is_visible_in_tree():
		for slot in slots:
			var rect := get_global_rect().intersection(slot.button.get_global_rect())
			if rect.has_area():
				result.append([rect,slot])
	return result
