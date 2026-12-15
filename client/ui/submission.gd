extends Control

const Box = preload("res://ui/item_box.gd")
const Markup = preload("res://ui/hud/markup.gd")

var events := []
var panel := Panel.new()
var heading := RichTextLabel.new()
var description := RichTextLabel.new()
var detail := RichTextLabel.new()
var code := LineEdit.new()
var bag := ScrollContainer.new()
var cells := Control.new()
var placed := Control.new()
var equipment:Box
var message_box := TextureRect.new()
var close := Button.new()
var send := Button.new()
var funds := []
var revision := 0
var preview := false
var textures := {}
var background := StyleBoxTexture.new()

func place(parent:Control,node:Control,rect:Rect2):
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size

func _ready():
	hide()
	add_child(panel)
	close.text = "Đóng"
	close.pressed.connect(hide)
	send.text = "Đồng ý"
	send.pressed.connect(confirm)
	code.placeholder_text = "GiftCode"
	message_box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(panel,message_box,Rect2(17,82,791,317))
	panel.add_child(heading)
	panel.add_child(close)
	panel.add_child(send)
	place(panel,description,Rect2(37,92,751,297))
	panel.add_child(detail)
	for label in [heading,description,detail]:
		label.bbcode_enabled = true
		label.add_theme_font_size_override("normal_font_size",30)
	place(panel,code,Rect2(80,180,675,65))
	bag.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bag.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	place(panel,bag,Rect2(846.5,128.3,688.38,544.56))
	bag.add_child(cells)
	place(panel,placed,Rect2(41.5,445,742,430))
	for index in 15:
		slot(placed,Vector2(index%5,floori(index/5.0))*155,index)
	equipment = slot(panel,Vector2(352.73,415.5),-1)
	for i in 4:
		var label := Label.new()
		label.add_theme_font_size_override("font_size",24)
		label.clip_text = true
		place(panel,label,Rect2(847 if i in [1,2] else 1205,760 if i>=2 else 842,337,60))
		funds.append(label)

func slot(parent:Control,point:Vector2,index:int) -> Box:
	var button := Box.new()
	place(parent,button,Rect2(point,Vector2(120,120)))
	for state in ["normal","disabled"]:
		button.add_theme_stylebox_override(state,background)
	button.pressed.connect(inspect.bind(button,index,parent==cells))
	return button

func inspect(button:Box,index:int,put:bool):
	if not visible or code.visible or button.entry.is_empty():
		return
	var source:Dictionary = button.entry.source
	var action := {"op":"submission","action":"put" if put else "remove","id":source[1] if put else index,
		"submit_revision":revision}
	events.append({"op":"inspect_item","row":source,"submit_revision":revision,
		"actions":[{"label":"Đặt lên" if put else "Tháo xuống","intent":action}]})

func accepts(intent:Dictionary) -> bool:
	return visible and revision==intent.submit_revision

func confirm():
	events.append({"op":"submission","action":"send","gift":code.visible,"value":code.text,"submit_revision":revision})

func wallet(labels:Array):
	for i in mini(labels.size(),funds.size()):
		funds[i].text = labels[i]

func layout(view:Vector2):
	size = view
	var ratio := 1.0 if code.visible else minf(view.x/2230.0,view.y/1080.0)
	panel.scale = Vector2.ONE*ratio
	panel.position = (view-panel.size*ratio)/2

func region(box:Rect2) -> AtlasTexture:
	var image := AtlasTexture.new()
	image.atlas = textures.submission
	image.region = box
	return image

func decorate(gift:bool):
	var skin:Texture2D = textures.get("submission")
	if gift or not skin:
		panel.remove_theme_stylebox_override("panel")
		close.icon = null
		send.icon = null
		close.text = "Đóng"
		send.text = "Đồng ý"
		close.flat = false
		send.flat = false
		message_box.hide()
		return
	var style := StyleBoxTexture.new()
	style.texture = skin
	style.region_rect = Rect2(0,0,1416,964)
	panel.add_theme_stylebox_override("panel",style)
	message_box.texture = region(Rect2(0,964,626,214))
	message_box.show()
	for button in [close,send]:
		button.flat = true
		button.text = ""
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.icon = region(Rect2(626,964,57,57))
	send.icon = region(Rect2(683,964,294,62))

func display(data:Dictionary,fresh:=false):
	revision += 1
	var gift := data.is_empty()
	var gear:bool = data.get("include_gear",false)
	code.clear()
	code.visible = gift
	decorate(gift)
	panel.size = Vector2(834,505) if gift else Vector2(1588,1081)
	heading.position = Vector2(24,12) if gift else Vector2(196,17.54)
	heading.size = Vector2(600,48) if gift else Vector2(1192,57.46)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if gift else HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("normal_font_size",22 if gift else 36)
	heading.add_theme_color_override("default_color",Color.WHITE if gift else Color("00ffa4"))
	heading.text = Markup.colors(data.get("title","GiftCode") if data.get("title","GiftCode") else "")
	close.position = Vector2(690,12) if gift else Vector2(1488,0)
	close.size = Vector2(122,48) if gift else Vector2(100,100)
	send.position = Vector2(597,432) if gift else Vector2(1207.5,934.5)
	send.size = Vector2(215,54) if gift else Vector2(330,70)
	equipment.visible = gear
	for node in [description,detail,bag,placed]+funds:
		node.visible = not gift
	layout(size)
	if fresh or not visible:
		bag.scroll_horizontal = 0
	show()
	if gift:
		return
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_FILL if gear else HORIZONTAL_ALIGNMENT_LEFT
	description.text = Markup.colors(data.message if data.get("message") else "")
	detail.position = Vector2(41.55,990.5 if gear else 929.9)
	detail.size = Vector2(742,50 if gear else 102)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if gear else HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_color_override("default_color",Color.WHITE if gear else Color("fffc00"))
	detail.text = Markup.colors(data.detail if data.get("detail") else "")
	placed.position.y = 551.5 if gear else 445.7
	if textures.get("bag_effects"):
		background.texture = textures.bag_effects
		background.region_rect = Rect2(0,0,80,80)
	while cells.get_child_count()>data.capacity:
		var old := cells.get_child(-1)
		cells.remove_child(old)
		old.queue_free()
	cells.custom_minimum_size = Vector2(maxi(0,ceili(data.capacity/4.0)*140-20),540)
	for i in data.capacity:
		if i==cells.get_child_count():
			slot(cells,Vector2(floori(i/4.0),i%4)*140,i)
		cells.get_child(i).display(data.bag.get(i,{}),textures,false)
	for i in 15:
		placed.get_child(i).display(data.placed.get(i,{}),textures,false)
	equipment.display(data.placed.get(-1,{}),textures,false)
