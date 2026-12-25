extends Control

const ItemBox = preload("res://ui/item_box.gd")
const Markup = preload("res://ui/hud/markup.gd")
const CENTER := Vector2(543.72,439.91)
const ICON_CENTERS := [Vector2(80.1,-105.1),Vector2(140,53),Vector2(0,165),Vector2(-147,54),Vector2(-98,-108.6)]
const ICON_HEIGHTS := [202,200,200,204,204]
const SIGNS := ["Kim","Mộc","Thủy","Hỏa","Thổ"]

var launch := Button.new()
var panel := Panel.new()
var history := RichTextLabel.new()
var turns := RichTextLabel.new()
var begin := Button.new()
var take := Button.new()
var close := Button.new()
var wheel := TextureRect.new()
var arrow := TextureRect.new()
var fallback := Line2D.new()
var signs := []
var names := []
var events := []
var scroll := ScrollContainer.new()
var content := VBoxContainer.new()
var word := RichTextLabel.new()
var thing := RichTextLabel.new()
var buffs := RichTextLabel.new()
var awards := HBoxContainer.new()
var titles := []
var sheet:Texture2D

func place(node:Control,rect:Rect2):
	panel.add_child(node)
	node.position = rect.position
	node.size = rect.size

func rich(label:RichTextLabel):
	label.bbcode_enabled = true
	label.scroll_active = false
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("normal_font_size",30)

func section(title:String,node:Control):
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size",30)
	heading.add_theme_color_override("font_color",Color("ffed00"))
	heading.custom_minimum_size.y = 60
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	titles.append(heading)
	content.add_child(heading)
	if node is RichTextLabel:
		rich(node)
		node.fit_content = true
	content.add_child(node)

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(930,180)
	launch.size = Vector2(126,45)
	launch.text = "Chúc phúc"
	launch.pressed.connect(request.bind(0))
	add_child(panel)
	panel.size = Vector2(1529,1017)
	panel.hide()
	place(close,Rect2(1407.3,-4.1,100,100))
	place(begin,Rect2(953.1,879.47,225,65))
	place(take,Rect2(1235.1,879.47,225,65))
	close.pressed.connect(panel.hide)
	begin.pressed.connect(request.bind(1))
	take.pressed.connect(request.bind(2))
	wheel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(wheel,Rect2(CENTER-Vector2(321,321),Vector2(642,642)))
	for i in 5:
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var extent := Vector2(167,202 if i==1 else ICON_HEIGHTS[i])
		place(icon,Rect2(CENTER+ICON_CENTERS[i]-extent/2,extent))
		signs.append(icon)
		var tag := Label.new()
		tag.text = SIGNS[i]
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size",30)
		place(tag,Rect2(CENTER+Vector2.UP.rotated(deg_to_rad(i*72+36))*224-Vector2(60,24),Vector2(120,48)))
		names.append(tag)
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.pivot_offset = Vector2(19,284*(1.0-0.095315866))
	place(arrow,Rect2(CENTER-Vector2(1.6,0.67)-arrow.pivot_offset,Vector2(38,284)))
	arrow.add_child(fallback)
	fallback.position = arrow.pivot_offset
	fallback.points = PackedVector2Array([Vector2.ZERO,Vector2(0,-210),Vector2(-10,-190),Vector2(10,-190),Vector2(0,-210)])
	fallback.width = 5
	fallback.default_color = Color("ffcf68")
	for label in [turns,history]:
		rich(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place(history,Rect2(286.1,810.7,501.25,51.73))
	place(turns,Rect2(286.2,877.55,501,52))
	place(scroll,Rect2(938.5,100.5,533.54,736.86))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",20)
	scroll.add_child(content)
	section("Luận giải chúc phúc",word)
	section("Việc nên làm",thing)
	awards.alignment = BoxContainer.ALIGNMENT_CENTER
	awards.custom_minimum_size.y = 121.23
	awards.add_theme_constant_override("separation",0)
	section("Phần thưởng",awards)
	section("Hiệu quả chúc phúc",buffs)

func layout(view:Vector2):
	size = view
	panel.scale = Vector2.ONE*minf(view.x/2230.0,view.y/1080.0)
	panel.position = (view-panel.size*panel.scale)/2

func request(action:int):
	if (action==1 and begin.disabled) or (action==2 and take.disabled):
		return
	events.append({"op":"prayer","action":action})

func point(angle:float,index:int):
	arrow.rotation_degrees = angle
	for i in signs.size():
		signs[i].visible = index==i+1
		names[i].modulate = Color("ffcf68") if index==i+1 else Color.WHITE

func region(rect:Rect2) -> AtlasTexture:
	if not sheet:
		return null
	var image := AtlasTexture.new()
	image.atlas = sheet
	image.region = rect
	return image

func style(node:Control,key:String,rect:Rect2,inset:=0):
	if not sheet:
		node.remove_theme_stylebox_override(key)
		return
	var texture := StyleBoxTexture.new()
	texture.texture = sheet
	texture.region_rect = rect
	texture.set_expand_margin_all(-inset)
	node.add_theme_stylebox_override(key,texture)

func decorate(button:Button,text:String,rect:Rect2,inset:=0):
	button.text = "" if sheet else text
	for key in ["normal","hover","pressed","disabled"]:
		style(button,key,rect,inset)

func skin(atlas:Texture2D):
	sheet = atlas
	style(panel,"panel",Rect2(0,0,1529,1017))
	style(turns,"normal",Rect2(688,1230,501,52))
	for label in titles:
		style(label,"normal",Rect2(688,1286,470,60))
	decorate(begin,"Chúc phúc",Rect2(688,1350,225,65))
	decorate(take,"Nhận thưởng",Rect2(918,1350,225,65))
	decorate(close,"Đóng",Rect2(1148,1350,64,64),18)
	wheel.texture = region(Rect2(0,1020,642,642))
	arrow.texture = region(Rect2(646,1230,36,284))
	fallback.visible = not sheet
	for i in 5:
		signs[i].texture = region(Rect2(646+i*172,1020,167,ICON_HEIGHTS[i]))
		names[i].visible = not sheet

func enable(allow_start:bool,allow_claim:bool):
	begin.disabled = not allow_start
	take.disabled = not allow_claim
	for button in [begin,take]:
		button.modulate = Color("c8c8c880") if button.disabled else Color.WHITE

func display(data:Dictionary,result:Dictionary,textures:Dictionary={}):
	if data.action==0:
		skin(textures.get("prayer"))
		scroll.scroll_vertical = 0
		panel.show()
	turns.text = "Số lượt còn lại: [color=green]%d[/color]"%data.left
	history.text = Markup.colors(result.history)
	word.text = Markup.colors(result.word)
	thing.text = Markup.colors(result.thing)
	buffs.text = Markup.colors(result.buffs)
	for child in awards.get_children():
		awards.remove_child(child)
		child.queue_free()
	for award in result.awards:
		var item := ItemBox.new()
		awards.add_child(item)
		item.custom_minimum_size = Vector2(120,120)
		item.display(award,textures,false)
		item.pressed.connect(inspect.bind(award.source))
	enable(data.start,data.claim)

func inspect(row:Dictionary):
	if panel.visible:
		events.append({"op":"inspect_item","row":row})

func lock():
	enable(false,false)
	for sign in signs:
		sign.hide()
