extends HBoxContainer

const COLORS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}
const HEADERS := ["Hạng","Tên nhân vật","Cấp độ","Môn phái","Giá trị"]
var fields := []

func _init():
	add_theme_constant_override("separation",3)
	for width in [56,188,74,143,146]:
		var label := Label.new()
		label.custom_minimum_size = Vector2(width,30)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.clip_text = true
		add_child(label)
		fields.append(label)

func dress(kit):
	for field in fields:
		kit.write(field,kit.TEXT,kit.Fit.points(kit.font(kit.TEXT),field.text,field.custom_minimum_size,21,12,false),kit.tone(field.get_theme_color("font_color")))

func header():
	for i in fields.size():
		fields[i].text = HEADERS[i]
		fields[i].add_theme_color_override("font_color",Color("f7d68b"))

func display(row:Dictionary,factions:Dictionary):
	var school:Dictionary = factions.get(str(row.get(4,0)),{})
	var values := [row.get(8,0),row.get(3,""),row.get(6,0),school.get("Name",""),row.get(7,0)]
	for i in fields.size():
		fields[i].text = str(values[i]) if row and values[i]!=null else ""
	fields[3].add_theme_color_override("font_color",COLORS.get(int(school.get("Elemental",0)),Color.WHITE))
