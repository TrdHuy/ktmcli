extends Panel

const POSITIONS := ["Mũ","Áo","Đai","Vũ khí","Giày","Hộ uyển","Hộ phù","Nhẫn","Dây chuyền",
	"Ngọc bội","Ngựa","Mặt nạ","Mật tịch","Trận pháp","Ngũ hành ấn","Phi phong","Quan ấn"]
var events := []
var heading:Label
var face := TextureRect.new()
var character:Label
var level:Label
var faction:Label
var family:Label
var guild:Label
var element:Label
var equipment := []
var selected:Label
var slots := {}
var close := Button.new()
var role_id := 0
var male := false
var skin := {}
var frames := []
var frame := 0
var elapsed := 0.0
var scale_factor := 1.0
var origin := Vector2.ZERO

func label_at(point:Vector2,extent:Vector2,font_size:int) -> Label:
	var label := Label.new()
	label.position = point
	label.size = extent
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_size_override("font_size",font_size)
	add_child(label)
	return label

func _ready():
	hide()
	set_process(false)
	size = Vector2(860,568)
	heading = label_at(Vector2(166,14),Vector2(528,48),25)
	add_child(close)
	close.text = "Đóng"
	close.position = Vector2(712,20)
	close.size = Vector2(126,48)
	close.pressed.connect(hide)
	hidden.connect(reset)
	add_child(face)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	character = label_at(Vector2.ZERO,Vector2(350,38),24)
	character.add_theme_color_override("font_color",Color("ffda87"))
	level = label_at(Vector2.ZERO,Vector2(350,30),19)
	faction = label_at(Vector2.ZERO,Vector2(350,30),19)
	family = label_at(Vector2(192,370),Vector2(476,38),19)
	guild = label_at(Vector2(192,414),Vector2(476,38),19)
	element = label_at(Vector2(255,260),Vector2(350,30),19)
	selected = label_at(Vector2(611,496),Vector2(233,67),15)
	selected.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in POSITIONS.size():
		var cell := Button.new()
		cell.position = Vector2(16 if i<9 else 611,80+52*(i%9))
		cell.size = Vector2(233,47)
		cell.clip_text = true
		cell.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cell.add_theme_constant_override("icon_max_width",36)
		cell.focus_mode = Control.FOCUS_NONE
		cell.pressed.connect(show_item.bind(i))
		add_child(cell)
		equipment.append(cell)

func show_item(position:int):
	if not slots.has(position):
		return
	var item:Dictionary = slots[position]
	if item.has("source"):
		events.append({"op":"inspect_item","row":item.source})
	selected.add_theme_color_override("font_color",item.color)
	selected.text = "%s × %d"%[item.name,item.count]

func reset():
	role_id = 0
	face.texture = null
	slots = {}
	selected.text = ""
	skin = {}
	frames = []
	frame = 0
	elapsed = 0
	set_process(false)
	for cell in equipment:
		cell.icon = null
	queue_redraw()

func display(card:Dictionary,textures:Dictionary):
	if visible or card.is_empty():
		return
	role_id = card.id
	male = card.male
	skin = card.skin
	slots = card.slots
	heading.text = "Trang bị" if card.full else "Thông tin người chơi"
	face.texture = textures.get(card.portrait)
	face.size = Vector2(100,100) if card.full else Vector2(144,144)
	face.position = Vector2(430-face.size.x/2,68 if card.full else 80)
	character.position = Vector2(255,170 if card.full else 236)
	character.text = card.name
	level.position = Vector2(255,205 if card.full else 282)
	level.text = "Cấp %d"%card.level
	faction.position = Vector2(255,232 if card.full else 320)
	faction.text = card.school
	faction.add_theme_color_override("font_color",Color.WHITE if card.full else card.color)
	family.visible = not card.full
	family.text = "Gia tộc   "+card.family
	guild.visible = not card.full
	guild.text = "Bang hội   "+card.guild
	element.visible = card.full
	element.text = card.get("element","")
	element.add_theme_color_override("font_color",card.color)
	for i in equipment.size():
		var cell:Button = equipment[i]
		cell.visible = card.full
		if not card.full:
			continue
		var item:Dictionary = card.slots.get(i,{})
		cell.text = item.get("name",POSITIONS[i])
		cell.tooltip_text = "%s · %s"%[POSITIONS[i],cell.text] if item else cell.text
		cell.disabled = item.is_empty()
		cell.add_theme_color_override("font_color",item.get("color",Color.WHITE))
		var box:Array = item.get("icon",[])
		if box.size()==5 and textures.has("items%d"%int(box[0])):
			var icon := AtlasTexture.new()
			icon.atlas = textures["items%d"%int(box[0])]
			icon.region = Rect2(box[1],box[2],box[3],box[4])
			cell.icon = icon
	show()

func animate(poses:Array):
	if not visible or skin.is_empty() or poses.is_empty():
		return
	frames = poses
	var bounds := Rect2()
	for pose in frames:
		for part in pose:
			var box:Array = part[2]
			var rect := Rect2(box[4],box[5],box[2],box[3])
			bounds = bounds.merge(rect) if bounds.has_area() else rect
	if bounds.has_area():
		scale_factor = minf(328.0/bounds.size.x,245.0/bounds.size.y)
		origin = Vector2(430,420)-bounds.get_center()*scale_factor
	frame = 0
	elapsed = 0
	set_process(frames.size()>1)
	queue_redraw()

func _process(dt:float):
	elapsed = fmod(elapsed+dt,0.5)
	var next := floori(elapsed*2*frames.size())
	if next!=frame:
		frame = next
		queue_redraw()

func _draw():
	if frames.is_empty():
		return
	for part in frames[frame]:
		var box:Array = part[2]
		var extent := Vector2(box[2],box[3])
		var at := origin+Vector2(box[4],box[5])*scale_factor
		draw_texture_rect_region(part[1],Rect2(at,extent*scale_factor),Rect2(Vector2(box[0],box[1]),extent))
