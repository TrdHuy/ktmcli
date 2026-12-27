extends Panel

var portrait := TextureRect.new()
var caption := Label.new()
var level := Label.new()
var faction := Label.new()
var guild := Label.new()
var family := Label.new()
var link := preload("rich_text.gd").new()
var close := Button.new()
var target := {}
var role := 0

func _ready():
	hide()
	position = Vector2(138,106)
	size = Vector2(584,350)
	var heading := Label.new()
	heading.text = "Vị trí người chơi"
	heading.add_theme_color_override("font_color",Color("ffdf92"))
	heading.add_theme_font_size_override("font_size",22)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	for placement in [[heading,26,16,385,38],[close,448,14,110,46],[portrait,28,75,130,130],
			[caption,182,72,352,36],[level,182,109,130,36],[faction,318,109,226,36],
			[guild,182,146,366,36],[family,182,184,366,36],[link,32,248,516,72]]:
		var node:Control = placement[0]
		add_child(node)
		node.position = Vector2(placement[1],placement[2])
		node.size = Vector2(placement[3],placement[4])
		if node is Label:
			node.clip_text = true
			node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for field in [caption,level,faction,guild,family]:
		field.add_theme_font_size_override("font_size",19)
	link.add_theme_font_size_override("normal_font_size",21)
	close.text = "Đóng"
	close.pressed.connect(hide)

var kit = null

func dress(next):
	kit = next
	kit.popup(self)
	for field in get_children():
		if field is Label:
			kit.relabel(field)
	kit.write(link,kit.TEXT,25)
	kit.button(close,"chung/nut_phu",23,kit.INK)

func avatar(id:int,info:Dictionary,textures:Dictionary):
	if id==role and info.has("SpriteName"):
		portrait.texture = textures.get(info.SpriteName)

func display(row:Dictionary,school:Dictionary,color:Color,area:Dictionary):
	role = row[2]
	caption.text = row[3] if row.get(3) else ""
	level.text = "Cấp %d"%row.get(7,0)
	faction.text = school.get("Name","")
	faction.add_theme_color_override("font_color",kit.tone(color) if kit else color)
	guild.text = "Bang hội  "+(row[36] if row.get(36) else "")
	family.text = "Gia tộc  "+(row[39] if row.get(39) else "")
	target.clear()
	link.clear()
	if area.is_empty():
		link.text = "Phụ bản"
	else:
		var grid := Vector2(row[8],row[9])
		# The position report contains cells. Navigation consumes world coordinates.
		target = {"op":"chat_route","map":row[24],"position":grid*20}
		link.write_link("GoToTarget",[[area.Name,Color.GREEN],[" ",null],["(%d, %d)"%[row[8],row[9]],Color("05c9ff")]].map(
			func(part): return [part[0],kit.shade(part[1]) if kit and part[1] else part[1]]))
	show()
