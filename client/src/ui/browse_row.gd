extends Button

const Spans = preload("name_spans.gd")
var fields := []

func _init():
	toggle_mode = true
	custom_minimum_size = Vector2(785,45)
	for bounds in [[12,245],[265,190],[470,118],[610,158]]:
		var field := Label.new()
		field.position = Vector2(bounds[0],0)
		field.size = Vector2(bounds[1],45)
		field.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		field.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		field.clip_text = true
		field.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(field)
		fields.append(field)

func dress(kit):
	kit.row(self)
	for field in fields:
		kit.relabel(field,field.text,22)

func display(row:Dictionary,school:Dictionary,color:Color):
	fields[0].text = Spans.plain(row.get(3))
	fields[1].text = school.get("Name","")
	fields[1].add_theme_color_override("font_color",color)
	fields[2].text = str(row.get(7,0))
	fields[3].text = "ONLINE"
	fields[3].add_theme_color_override("font_color",Color.GREEN)
