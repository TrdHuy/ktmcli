extends "role_preview.gd"

const Spans = preload("name_spans.gd")
var unopened := ItemBox.new()
var current := {}
var underneath := {}
var heading:Label
var face := TextureRect.new()
var character:Label
var level:Label
var faction:Label
var family:Label
var guild:Label
var element:Label
var selected:Label
var close := Button.new()
var role_id := 0

# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd. SHADOWS cùng thứ tự với POSITIONS.
const Kit = preload("kit.gd")
const SHADOWS = preload("role_window.gd").SHADOWS
const ART := Kit.RIMS+SHADOWS+["nhan-vat/san_khau","chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","hud/khung_chan_dung"]
var kit = null
var shadows := []
var stage:TextureRect

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	heading.hide()
	heading = kit.ground(self,heading.text,Rect2(-20,-62,900,654),520.0)
	kit.symbol(close,"chung/nut_dong",46)
	stage = kit.picture("nhan-vat/san_khau",Rect2(518,150,236,328),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	stage.clip_contents = true
	stage.show_behind_parent = true
	add_child(stage)
	face.add_child(kit.picture("hud/khung_chan_dung",Rect2(-24,-22,197,191)))
	for i in equipment.size():
		kit.cell(equipment[i])
		var shadow:TextureRect = kit.picture(SHADOWS[i],Rect2(14,14,52,52))
		shadow.modulate.a = 0.6
		equipment[i].add_child(shadow)
		shadows.append(shadow)
	kit.cell(unopened)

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
	if kit:
		kit.relabel(selected,selected.text,24)

func reset():
	current = {}
	underneath = {}
	clear_content()

func clear_content():
	role_id = 0
	face.texture = null
	slots = {}
	selected.text = ""
	release_model()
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
	update_model(card.id,card)
	slots = card.slots
	heading.text = "Trang bị" if card.full else "Thông tin người chơi"
	face.texture = textures.get(card.portrait)
	face.size = Vector2(144,144)
	var x := 211.0 if card.full else 430.0
	face.position = Vector2(x-72,80)
	character.position = Vector2(x-175,236)
	character.text = Spans.plain(card.name)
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
	if textures.get("bag_effects") and not kit:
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
		if not item and not kit:
			cell.text = POSITIONS[i]
		if kit:
			shadows[i].visible = item.is_empty()
		cell.tooltip_text = "%s · %s"%[POSITIONS[i],item.name] if item else POSITIONS[i]
		cell.add_theme_color_override("font_color",item.get("color",Color.WHITE))
	if kit:
		stage.visible = card.full
		for label in [character,level,faction,family,guild,element,selected]:
			kit.relabel(label,label.text,30 if label==character else 24)
	show()
