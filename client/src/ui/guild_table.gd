extends ScrollContainer

const Spans = preload("name_spans.gd")
const RANK := ["Bang chúng","Bang chủ","Phó bang chủ","Trưởng lão","Tinh anh"]
const COLORS = preload("contact_row.gd").COLORS
var list := VBoxContainer.new()
var group := ButtonGroup.new()
var buttons := []
var kit = null                                               # kit.gd, null thì dùng dòng cũ
var item_count:int:
	get: return buttons.size()

func _init():
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	add_child(list)
	list.size_flags_horizontal = SIZE_EXPAND_FILL

static func rank_name(rank:int) -> String:
	return RANK[maxi(0,rank)] if rank<RANK.size() else "Không rõ"

static func prestige(value:int) -> String:
	var text := str(value)
	for i in range(text.length()-3,0,-3):
		text = text.insert(i,".")
	return text

static func faction(row:Dictionary,schools:Dictionary) -> Dictionary:
	var school:Dictionary = schools.get(str(row[3]),{})
	return {"name":school.get("Name",""),"color":COLORS.get(int(school.get("Elemental",0)),Color.WHITE)}

func clear():
	for row in buttons:
		list.remove_child(row)
		row.queue_free()
	group = ButtonGroup.new()
	buttons.clear()
	scroll_vertical = 0

func add(values:Array,widths:Array,colors:Dictionary={},selectable:=true) -> Button:
	var row := Button.new()
	row.custom_minimum_size = Vector2(0,48)
	if selectable:
		row.toggle_mode = true
		row.button_group = group
	else:
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.focus_mode = FOCUS_NONE
		row.flat = true
	buttons.append(row)
	list.add_child(row)
	var x := 5
	for i in values.size():
		var field := Label.new()
		row.add_child(field)
		field.text = Spans.plain(str(values[i])) if values[i]!=null else ""
		field.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		field.clip_text = true
		field.mouse_filter = MOUSE_FILTER_IGNORE
		field.position.x = x
		field.size = Vector2(widths[i]-2,48)
		field.add_theme_font_size_override("font_size",14 if size.x<600 else 17)
		field.add_theme_color_override("font_color",colors.get(i,Color.WHITE))
		x += widths[i]
		if kit:
			if i==0:                                         # cột đầu tránh cành trúc của hình dòng
				field.position.x += 12
				field.size.x -= 18
			kit.relabel(field,field.text,18 if size.x<600 else 22)
	if kit:
		kit.row(row)
	row.tooltip_text = get_item_text(buttons.size()-1)
	return row

func get_item_text(index:int) -> String:
	var fields := PackedStringArray()
	for cell in buttons[index].get_children():
		fields.append(cell.text)
	return "   ".join(fields)

func select(index:int):
	buttons[index].button_pressed = true
