# Nghi lễ bái sư (KiemTheMobile#517): chạy một lần, chạm để qua. Nằm trên cả màn chờ bản đồ vì server đưa về thôn ngay lúc này.
extends Control

const Figure = preload("dojo_figure.gd")
const ART := ["vao-game/nen_nhan_vat","hoat-dong/phao_hoa"]
const EMBLEMS := preload("dojo.gd").EMBLEMS
const LONG := 7.0              # giây rồi tự đóng
const LEAST := 1.0             # chạm sớm hơn chừng này thì chưa qua, tránh bấm đúp vào nút Bái sư

var host := Control.new()
var back := TextureRect.new()
var halo := TextureRect.new()
var flames := []
var figure := Figure.new()
var emblem := TextureRect.new()
var gleam := TextureRect.new()
var title := Label.new()
var note := Label.new()
var kit = null
var clock := 0.0
var calm := false:
	set(value):
		calm = value
		figure.calm = value

func _init():
	hide()
	mouse_filter = MOUSE_FILTER_STOP
	gui_input.connect(func(event):
		if clock>=LEAST and (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
			hide())
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	for node in [back,host]:
		node.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(node)
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	host.size = Vector2(2230,1080)
	var ring := light([[0.0,Color("ffdf7bcc")],[0.4,Color("ffb83a44")],[0.68,Color("ffb83a00")]])
	place(halo,Rect2(590,30,1050,1050),ring)
	figure.size = host.size
	figure.feet = Vector2(1115,860)
	figure.tall = 460
	host.add_child(figure)
	for x in [420,1610]:
		var flame := TextureRect.new()
		place(flame,Rect2(x,180,200,332),null)
		flames.append(flame)
	place(gleam,Rect2(1365,295,300,300),light([[0.0,Color("ffd76aff")],[0.55,Color("ffd76a88")],[1.0,Color("ffd76a00")]]))
	place(emblem,Rect2(1400,330,230,230),null)
	for row in [[title,Rect2(0,836,2230,130)],[note,Rect2(0,972,2230,50)]]:
		row[0].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row[0].vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row[0].mouse_filter = MOUSE_FILTER_IGNORE
		host.add_child(row[0])
		row[0].position = row[1].position
		row[0].size = row[1].size

func place(node:TextureRect,area:Rect2,picture:Texture2D):
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.texture = picture
	host.add_child(node)
	node.position = area.position
	node.size = area.size
	node.pivot_offset = area.size/2

static func light(stops:Array) -> GradientTexture2D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array(stops.map(func(row): return row[0]))
	fade.colors = PackedColorArray(stops.map(func(row): return row[1]))
	var result := GradientTexture2D.new()
	result.gradient = fade
	result.fill = GradientTexture2D.FILL_RADIAL
	result.fill_from = Vector2(0.5,0.5)
	result.fill_to = Vector2(0.5,0)
	result.width = 256
	result.height = 256
	return result

func dress(next):
	if kit or not next.ready(ART+EMBLEMS.slice(1)):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	back.texture = kit.image("vao-game/nen_nhan_vat")
	for flame in flames:
		flame.texture = kit.image("hoat-dong/phao_hoa")
	kit.write(title,kit.TITLE,92,Color("ffe9b0"))
	kit.write(note,kit.TEXT,30,Color("fff3d0"))
	for label in [title,note]:
		label.add_theme_color_override("font_outline_color",kit.EDGE)
		label.add_theme_constant_override("outline_size",14 if label==title else 8)

# school: dòng của phái trong bảng phái. poses: dáng bảng chọn phái vừa múa.
func start(school:Dictionary,items:Array,poses:Array):
	title.text = "Nhập môn "+str(school.get("Name",""))
	note.text = "Nhận "+", ".join(items.map(func(item): return item.name)) if items else "Nhận vũ khí và áo "+str(school.get("Name",""))
	emblem.texture = kit.image(EMBLEMS[clampi(int(school.get("Elemental",0)),1,5)]) if kit else null
	figure.play(poses,[])
	clock = 0.0
	show()
	animate()

func layout(view:Vector2):
	if not visible:
		return
	position = Vector2.ZERO
	size = view
	back.size = view
	var fit := minf(view.x/2230,view.y/1080)
	host.scale = Vector2.ONE*fit
	host.position = ((view-host.size*fit)/2).round()

func _process(delta:float):
	clock += delta
	if clock>=LONG:
		hide()
	else:
		animate()

func animate():
	var wave := 0.0 if calm else 0.5-0.5*cos(clock*TAU/2.4)
	halo.scale = Vector2.ONE*(1+0.12*wave)
	halo.modulate.a = 1-0.35*wave
	for i in flames.size():
		var beat := 1.0 if calm else fmod(clock+i*0.8,1.6)/1.6
		flames[i].scale = Vector2.ONE*(1.0 if calm else 0.7+0.4*beat)
		flames[i].modulate.a = 1.0 if calm else minf(1,3*(1-beat))
	modulate.a = 1.0 if calm else clampf(minf(clock/0.4,(LONG-clock)/0.4),0,1)
