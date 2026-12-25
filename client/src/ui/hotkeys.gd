extends Control

const Markup = preload("res://ui/hud/markup.gd")
const SLOTS := [
	Rect2(985.78,491.5,180,180),Rect2(825.78,594.5,134,134),
	Rect2(825.78,440.9,134,134),Rect2(945.78,333.5,134,134),
	Rect2(1107.78,333.5,134,134),Rect2(301.29,587,140,140)]
const LABELS := ["Đánh chính","Ô 1","Ô 2","Ô 3","Ô 4","Vòng sáng"]
const MAIN := Rect2(0,953,177,178)
const SUB := Rect2(177,953,133,134)
const AURA := Rect2(310,953,138,140)
var textures := {}
var events := []
var frame := Panel.new()
var chooser := Control.new()
var popup := Panel.new()
var scroll := ScrollContainer.new()
var row := HBoxContainer.new()
var buttons := []
var icons := []
var options := []
var selected := -1
var reset_button:Button
var close_button:Button
var cancel:Button
var art := []

func place(parent:Control,node:Control,rect:Rect2):
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size

func picture(parent:Control,rect:Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(parent,image,rect)
	return image

func button(parent:Control,rect:Rect2,label:String,region:Rect2,inner:=Rect2()) -> Button:
	var control := Button.new()
	control.text = label
	control.clip_text = true
	place(parent,control,rect)
	var image := picture(control,inner if inner.has_area() else Rect2(Vector2.ZERO,rect.size))
	art.append([control,image,region])
	return control

func description(parent:Control,rect:Rect2,text:String,points:int,justify:=false):
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.scroll_active = false
	label.text = Markup.colors(text).replace("<u>","[u]").replace("</u>","[/u]")
	label.add_theme_font_size_override("normal_font_size",points)
	# Approximate the centered underlay of the assignment prefab's SDF material.
	if parent==frame:
		label.add_theme_color_override("font_outline_color",Color(0.24528301,0,0))
		label.add_theme_constant_override("outline_size",5)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	if justify:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_FILL
	place(parent,label,rect)
	label.fit_content = true

func _ready():
	hide()
	add_child(frame)
	frame.size = Vector2(1337,1000)
	description(frame,Rect2(35.4,303,590.6,95.2),"     <color=yellow>Vòng sáng</color> hỗ trợ <color=green>bản thân và đồng đội</color>, cũng có thể gây hiệu quả xấu lên <color=green>kẻ địch</color>. Có thể <color=orange>bật/tắt</color> tùy ý.",30)
	description(frame,Rect2(678.2,199.6,562.6,100.4),"     Kỹ năng <color=yellow>tay trái</color>, tấn công về phía <color=green>mục tiêu chỉ định</color> hoặc <color=green>tự chọn mục tiêu</color> nếu <color=orange>không có</color> mục tiêu chỉ định.",30,true)
	for i in 6:
		var control := button(frame,SLOTS[i],LABELS[i],MAIN if i==0 else (AURA if i==5 else SUB))
		control.pressed.connect(show_group.bind(i))
		buttons.append(control)
		var inset := 20 if i==0 else (12 if i==5 else 7)
		icons.append(picture(control,Rect2(Vector2.ONE*inset,control.size-Vector2.ONE*2*inset)))
	reset_button = button(frame,Rect2(1128.8,627.5,113,101),"Đặt lại",Rect2(448,953,110,101))
	reset_button.pressed.connect(reset)
	close_button = button(frame,Rect2(1237,0,100,100),"Đóng",Rect2(558,953,90,87),Rect2(18,18,64,64))
	close_button.pressed.connect(hide)
	add_child(chooser)
	chooser.hide()
	chooser.add_child(popup)
	popup.size = Vector2(624.6752,362.6466)
	description(popup,Rect2(21,18,539,48),"<color=#fbff00>Thiết lập kỹ năng</color>",36)
	description(popup,Rect2(29.3,72,565.27,103.1),"Chọn một kỹ năng trong <color=green>danh sách bên dưới</color>, sau đó ấn vào kỹ năng để <color=orange><u>thiết lập</u></color> vào ô kỹ năng tương ứng.",26,true)
	art.append([null,picture(popup,Rect2(70,190.5,484.72,4.87)),Rect2(0,1131,498,5)])
	cancel = button(popup,Rect2(524.7,0,100,100),"Đóng",Rect2(648,953,42,50),Rect2(42.17,12.25,45.66,51.49))
	cancel.pressed.connect(dismiss)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	place(popup,scroll,Rect2(29.7,218.65,565.27,110))
	row.add_theme_constant_override("separation",20)
	scroll.add_child(row)

func layout(view:Vector2):
	size = view
	chooser.size = view
	var ratio := minf(view.x/2230.0,view.y/1080.0)
	frame.scale = Vector2.ONE*ratio
	frame.position = (view-frame.size*ratio)/2
	popup.scale = frame.scale
	popup.position = view-Vector2(905.675,668.5264)*ratio

func region(atlas:Texture2D,box:Rect2) -> AtlasTexture:
	var image := AtlasTexture.new()
	image.atlas = atlas
	image.region = box
	return image

func decorate(panel:Panel,atlas:Texture2D,box:Rect2):
	var style := StyleBoxTexture.new()
	style.texture = atlas
	style.region_rect = box
	panel.add_theme_stylebox_override("panel",style)

func skill_icon(entry:Dictionary) -> Texture2D:
	var box:Array = entry.get("icon",[])
	if box.size()!=4 or not textures.get("skill_icons"):
		return null
	return region(textures.skill_icons,Rect2(box[0],box[1],box[2],box[3]))

func open(data:Dictionary):
	if visible:
		return
	dismiss()
	var sheet:Texture2D = textures.get("hand_skill")
	if sheet:
		decorate(frame,sheet,Rect2(0,0,1273,953))
		decorate(popup,sheet,Rect2(823,953,450,380))
		for part in art:
			part[1].texture = region(sheet,part[2])
			if part[0]:
				part[0].flat = true
				part[0].text = ""
	refresh(data)
	show()

func refresh(data:Dictionary,changed:int=-2):
	options = data.groups
	for i in 6:
		if changed>=0 and i!=changed:
			continue
		var entry:Dictionary = {} if changed==-1 else data.slots[i]
		icons[i].texture = skill_icon(entry)
		icons[i].visible = icons[i].texture!=null
		if not textures.get("hand_skill"):
			buttons[i].text = entry.get("name",LABELS[i])

func show_group(index:int):
	if not visible or chooser.visible:
		return
	selected = index
	var group:Array = options[0 if index==0 else (2 if index==5 else 1)]
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	for entry in group:
		var option := Button.new()
		option.custom_minimum_size = Vector2(110,110)
		option.clip_text = true
		var image := skill_icon(entry)
		if image:
			option.flat = true
			picture(option,Rect2(0,0,110,110)).texture = image
		else:
			option.text = entry.name
		option.pressed.connect(pick.bind(entry.id))
		row.add_child(option)
	scroll.scroll_horizontal = 0
	chooser.show()

func dismiss():
	selected = -1
	chooser.hide()

func pick(id:int):
	if visible and chooser.visible:
		events.append({"op":"hotkey","index":selected,"id":id})
		dismiss()

func reset():
	if visible and not chooser.visible:
		events.append({"op":"hotkey","index":-1,"id":-1})
