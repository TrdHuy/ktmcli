extends Panel

const ItemBox = preload("res://ui/item_box.gd")
const POSITIONS := ["Mũ","Áo","Lưng","Vũ khí","Giày","Tay","Phù","Nhẫn","Liên",
	"Nang","Ngựa","Mặt nạ","Mật tịch","Trận","N.hành ấn","Phi phong","Quan ấn"]
const GRID := [[0,0],[0,1],[0,2],[4,0],[0,4],[0,3],[4,4],[4,2],[4,1],
	[4,3],[0,5],[1,0],[4,5],[1,5],[2,5],[3,0],[3,5]]
var unopened := ItemBox.new()
var glow := {}
var effects := {}
var current := {}
var underneath := {}
var age := 0.0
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
	close.pressed.connect(close_current)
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
	element = label_at(Vector2(36,364),Vector2(350,30),19)
	selected = label_at(Vector2(36,421),Vector2(350,90),17)
	selected.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in POSITIONS.size():
		var cell := ItemBox.new()
		cell.position = Vector2(432+82*GRID[i][0],68+82*GRID[i][1])
		cell.size = Vector2(80,80)
		cell.add_theme_font_size_override("font_size",14)
		cell.focus_mode = Control.FOCUS_NONE
		cell.pressed.connect(show_item.bind(i))
		add_child(cell)
		equipment.append(cell)
	add_child(unopened)
	unopened.position = Vector2(596,68)
	unopened.size = Vector2(80,80)

func show_item(position:int):
	if not slots.has(position):
		return
	var item:Dictionary = slots[position]
	if item.has("source"):
		events.append({"op":"inspect_item","row":item.source})
	selected.add_theme_color_override("font_color",item.color)
	selected.text = "%s × %d"%[item.name,item.count]

func reset():
	current = {}
	underneath = {}
	clear_content()

func clear_content():
	role_id = 0
	face.texture = null
	slots = {}
	selected.text = ""
	skin = {}
	frames = []
	glow = {}
	effects = {}
	material = null
	frame = 0
	elapsed = 0
	age = 0
	set_process(false)
	for cell in equipment:
		cell.display({},{},false)
	unopened.display({},{},false)
	queue_redraw()

func close_current():
	if not underneath:
		hide()
		return
	var previous := underneath
	underneath = {}
	clear_content()
	present(previous.card,previous.textures)
	if previous.get("frames"):
		animate(previous.frames,previous.effects)
	selected.text = previous.selection
	selected.add_theme_color_override("font_color",previous.color)

func portrait(id:int,portrait_id:int,visuals:Dictionary,textures:Dictionary):
	var info:Dictionary = visuals.get("portraits",{}).get(str(portrait_id),{})
	if not info:
		return
	for window in [current,underneath]:
		if window and window.card.id==id:
			window.card.portrait = info.SpriteName
	if role_id==id and visible:
		face.texture = textures.get(info.SpriteName)

func display(card:Dictionary,textures:Dictionary):
	if not card:
		return
	# The two windows are distinct singletons. Only another instance of the same type is ignored.
	if visible and current:
		if current.card.full==card.full or underneath:
			return
		underneath = current
		underneath.frames = frames
		underneath.effects = effects
		underneath.selection = selected.text
		underneath.color = selected.get_theme_color("font_color")
		clear_content()
	present(card,textures)

func present(card:Dictionary,textures:Dictionary):
	current = {"card":card,"textures":textures}
	role_id = card.id
	male = card.male
	skin = card.skin
	glow = card.get("glow",{})
	slots = card.slots
	heading.text = "Trang bị" if card.full else "Thông tin người chơi"
	face.texture = textures.get(card.portrait)
	face.size = Vector2(144,144)
	var x := 211.0 if card.full else 430.0
	face.position = Vector2(x-72,80)
	character.position = Vector2(x-175,236)
	character.text = card.name
	level.position = Vector2(x-175,282)
	level.text = "Cấp %d"%card.level
	faction.position = Vector2(x-175,320)
	faction.text = card.school
	faction.add_theme_color_override("font_color",Color.WHITE if card.full else card.color)
	family.visible = not card.full
	family.text = "Gia tộc   "+card.family
	guild.visible = not card.full
	guild.text = "Bang hội   "+card.guild
	selected.visible = card.full
	element.visible = card.full
	element.text = card.get("element","")
	element.add_theme_color_override("font_color",card.color)
	var background := StyleBoxTexture.new()
	if textures.get("bag_effects"):
		background.texture = textures.bag_effects
		background.region_rect = Rect2(0,0,80,80)
	unopened.visible = card.full
	if card.full:
		unopened.display({"locked":true},textures,false)
		if background.texture:
			unopened.add_theme_stylebox_override("disabled",background)
	for i in equipment.size():
		var cell:ItemBox = equipment[i]
		cell.visible = card.full
		if not card.full:
			continue
		if background.texture:
			cell.add_theme_stylebox_override("normal",background)
			cell.add_theme_stylebox_override("disabled",background)
		var item:Dictionary = slots.get(i,{})
		cell.display(item,textures,false)
		if not item:
			cell.text = POSITIONS[i]
		cell.tooltip_text = "%s · %s"%[POSITIONS[i],item.name] if item else cell.text
		cell.add_theme_color_override("font_color",item.get("color",Color.WHITE))
	show()

func animate(poses:Array,preview:Dictionary={}):
	if not visible or skin.is_empty() or poses.is_empty():
		return
	frames = poses
	effects = preview
	material = preview.get("material")
	var bounds := Rect2()
	for pose in frames:
		for part in pose:
			var box:Array = part[2]
			var rect := Rect2(box[4],box[5],box[2],box[3])
			bounds = bounds.merge(rect) if bounds.has_area() else rect
	if bounds.has_area():
		scale_factor = minf(238.0/bounds.size.x,320.0/bounds.size.y)
		origin = Vector2(636,313)-bounds.get_center()*scale_factor
	frame = 0
	elapsed = 0
	set_process(frames.size()>1 or not effects.is_empty())
	queue_redraw()

func _process(dt:float):
	if effects and age<0.7:
		age += dt
		queue_redraw()
		if frames.size()==1 and age>=0.7:
			set_process(false)
	elapsed = fmod(elapsed+dt,0.5)
	var next := floori(elapsed*2*frames.size())
	if next!=frame:
		frame = next
		queue_redraw()

func _draw():
	if frames.is_empty():
		return
	var layers:Dictionary = effects.frames[frame] if effects else {}
	draw_set_transform(origin,0,Vector2.ONE*scale_factor)
	for i in frames[frame].size():
		var part:Array = frames[frame][i]
		if layers.has(i) and age>=layers[i].ready:
			draw_multimesh(layers[i].mesh,part[1])
			continue
		var box:Array = part[2]
		var extent := Vector2(box[2],box[3])
		draw_texture_rect_region(part[1],Rect2(Vector2(box[4],box[5]),extent),Rect2(Vector2(box[0],box[1]),extent))
	draw_set_transform(Vector2.ZERO)
