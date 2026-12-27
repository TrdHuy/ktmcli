extends Button

const Spans = preload("name_spans.gd")
const COLORS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}
var face := TextureRect.new()
var title := Label.new()
var school := Label.new()
var level := Label.new()
var status := Label.new()
var point := Vector2(405,24)
var role := -1

func _ready():
	flat = true
	custom_minimum_size = Vector2(810,48)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	for entry in [[face,0,48],[title,60,278],[school,350,196],[level,560,126],[status,705,102]]:
		var part:Control = entry[0]
		add_child(part)
		part.position.x = entry[1]
		part.size = Vector2(entry[2],48)
		part.mouse_filter = MOUSE_FILTER_IGNORE
		if part is Label:
			part.clip_text = true
			part.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gui_input.connect(remember_point)

func remember_point(event:InputEvent):
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		point = event.position

func display(row:Dictionary,factions:Dictionary,texture:Texture2D):
	var faction:Dictionary = factions.get(str(row.get(5,0)),{})
	role = row.get(2,-1)
	face.texture = texture if row else null
	title.text = Spans.plain(row.get(3))
	school.text = faction.get("Name","") if row else ""
	school.add_theme_color_override("font_color",COLORS.get(int(faction.get("Elemental",0)),Color.WHITE) if row else Color.WHITE)
	level.text = str(row.get(4,0)) if row else ""
	var online:bool = row.get(6,0)==1
	status.text = ("[ONL]" if online else "[OFF]") if row else ""
	status.add_theme_color_override("font_color",Color.GREEN if online else Color.RED)
	disabled = not row
