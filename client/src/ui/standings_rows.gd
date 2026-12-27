extends ScrollContainer

const Spans = preload("name_spans.gd")
var content := VBoxContainer.new()
var entries := []
var item_count:int:
	get:
		return entries.size()

var kit = null
const HIGHLIGHT := Color("ffda87")

func _ready():
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(content)

func clear():
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	entries.clear()
	scroll_vertical = 0

func get_item_text(index:int) -> String:
	var values := PackedStringArray()
	for cell in entries[index]:
		values.append(cell.text)
	return "  ".join(values)

func cell(parent:Control,value,width:int,tint:Color) -> Label:
	var label := Label.new()
	label.text = "" if value==null else str(value)
	label.tooltip_text = label.text
	label.custom_minimum_size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color",tint)
	label.add_theme_font_size_override("font_size",16)
	if kit:
		kit.write(label,kit.TEXT,18,kit.tone(tint,kit.GOLD))
		label.add_theme_constant_override("line_spacing",-4)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func split_reports() -> Array:
	var split := HBoxContainer.new()
	content.add_child(split)
	var columns := []
	for width in [380,438]:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(width,400)
		split.add_child(scroll)
		var column := VBoxContainer.new()
		scroll.add_child(column)
		columns.append(column)
	return columns

func line(widths:Array,values:Array,colors:Dictionary={},title:bool=false,column:VBoxContainer=null):
	var background := ColorRect.new()
	background.mouse_filter = MOUSE_FILTER_IGNORE
	background.color = Color("493e2d") if title else Color("253649" if item_count%2==0 else "1c2b3d")
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 36
	row.add_theme_constant_override("separation",3)
	# Use a container so long names and member lists can wrap on narrow screens.
	var holder := MarginContainer.new()
	(column if column else content).add_child(holder)
	if kit:
		background.color = Color.TRANSPARENT
		kit.lining(background,"chung/khung_menu" if title else "chung/dong_ds",0.2 if title else 0.26,1)
	holder.add_child(background)
	holder.add_child(row)
	var cells := []
	for i in values.size():
		cells.append(cell(row,values[i],widths[i],HIGHLIGHT if title else colors.get(i,Color.WHITE)))
		if kit and title:
			cells[i].add_theme_color_override("font_color",kit.CREAM)
	if not title:
		entries.append(cells)

func bracket(matches:Dictionary):
	var rounds := HBoxContainer.new()
	rounds.custom_minimum_size.y = 405
	content.add_child(rounds)
	for stage in 4:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation",0)
		rounds.add_child(column)
		var heading := cell(column,"Vòng %d"%(stage+1),198,HIGHLIGHT)
		heading.custom_minimum_size.y = 30
		for arena in (8>>stage):
			var pair := HBoxContainer.new()
			pair.size_flags_vertical = Control.SIZE_EXPAND_FILL
			column.add_child(pair)
			var arena_label := cell(pair,"Đài %d"%(arena+1),49,HIGHLIGHT)
			var players := VBoxContainer.new()
			players.alignment = BoxContainer.ALIGNMENT_CENTER
			players.add_theme_constant_override("separation",0)
			pair.add_child(players)
			var data:Dictionary = matches.get(Vector2i(stage+1,arena+1),{})
			var first := cell(players,Spans.plain(data.get(1,"")),145,Color.WHITE)
			var second := cell(players,Spans.plain(data.get(2,"")),145,Color.WHITE)
			if data:
				entries.append([arena_label,first,second])
