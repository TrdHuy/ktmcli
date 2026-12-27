extends Control

const Card = preload("recharge_card.gd")
const Item = preload("item_box.gd")
const Slots = preload("welfare_slots.gd")

var cards := []
var sheet:Texture2D
var banner := TextureRect.new()
var title := Label.new()
var bottom := TextureRect.new()
var footer := RichTextLabel.new()
var scroll := ScrollContainer.new()
var column := VBoxContainer.new()
var has_data := false

var previews := []
var window:Control                                       # khung dựng từ prefab, null thì trang giữ số đo của bảng cũ
var tab := ""
const ROW := "/Item List/Viewport/Content/Award Item Prefab"
const GOODS := "/Item List/Viewport/Content"

func dress(frame:Control,path:String):
	window = frame
	tab = path
	window.arrange(tab,[["",self],["/Banner",banner],["/Banner",title],["/Bottom Panel",bottom],
		["/Bottom Panel"+window.child(tab+"/Bottom Panel",0),footer],["/Item List",scroll],[GOODS,column]])

func inked() -> bool:
	return window!=null and window.kit!=null

func _ready():
	hide()
	position = Vector2(15,70)
	size = Vector2(855,396)
	for node in [banner,bottom,title,footer,scroll]:
		add_child(node)
	for image in [banner,bottom]:
		image.mouse_filter = MOUSE_FILTER_IGNORE
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.size = Vector2(855,108)
	title.size = banner.size
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",24)
	bottom.position = Vector2(0,344)
	bottom.size = Vector2(855,52)
	footer.position = Vector2(12,349)
	footer.size = Vector2(831,46)
	footer.bbcode_enabled = true
	footer.scroll_active = false
	footer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scroll.position = Vector2(0,110)
	scroll.size = Vector2(855,232)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 8
	scroll.add_child(column)
	column.add_theme_constant_override("separation",8)
	visibility_changed.connect(reset_effects)
	set_process(false)

func reset_effects():
	set_process(is_visible_in_tree() and sheet!=null and not cards.is_empty())
	if is_processing():
		for card in cards:
			set_frame(card,0)

func set_frame(card:Dictionary,index:int):
	card.frame = index
	card.elapsed = 0.0
	card.animation.region = Rect2((index%10)*80,800+240*card.state+80*int(index/10),80,80)

func _process(delta:float):
	for card in cards:
		card.elapsed += delta
		if card.elapsed>=2.0/30.0:
			set_frame(card,(card.frame+1)%30)

func clear():
	previews.clear()
	hide()
	set_process(false)
	has_data = false
	cards.clear()
	scroll.scroll_vertical = 0
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()

func art(node:TextureRect,source:Rect2):
	node.texture = Card.region(sheet,source) if sheet else null
	node.visible = sheet!=null

func picture(host:Control,rect:Rect2) -> TextureRect:
	var node := TextureRect.new()
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.position = rect.position
	node.size = rect.size
	host.add_child(node)
	return node

func add_item(card:Dictionary,entry:Dictionary,box_data:Array,textures:Dictionary):
	var box := Item.new()
	card.boxes.add_child(box)
	box.custom_minimum_size = Vector2(80,80)
	box.tooltip_text = entry.label
	box.mouse_filter = MOUSE_FILTER_PASS
	entry.icon = box_data if box_data.size()==5 else []
	entry.unbound = false
	if inked():
		window.kit.cell(box)
	box.display(entry,textures,false)
	box.pressed.connect(func(): previews.append(box.preview()))
	if sheet:
		var overlay := picture(box,Rect2(-7,-7,94,94))
		overlay.texture = card.animation
	if window:
		window.arrange(tab+ROW+GOODS+"/Item Prefab",[["/UIItemBox",box]]+([["/Animation - Can Get",box.get_child(-1)]] if sheet else []))

func add_row(row:Dictionary,items:Dictionary,icons:Dictionary,textures:Dictionary):
	var host := Control.new()
	host.custom_minimum_size = Vector2(832,112)
	column.add_child(host)
	if sheet:
		art(picture(host,Rect2(0,0,832,112)),Rect2(0,400,938,170))
	else:
		var background := Panel.new()
		background.mouse_filter = MOUSE_FILTER_IGNORE
		background.size = host.custom_minimum_size
		host.add_child(background)
	var value := Label.new()
	value.size = Vector2(166,112)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.text = str(row.threshold)
	value.add_theme_font_size_override("font_size",25)
	host.add_child(value)
	var strip := ScrollContainer.new()
	strip.position = Vector2(168,8)
	strip.size = Vector2(496,96)
	strip.scroll_deadzone = 8
	strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	host.add_child(strip)
	var boxes := HBoxContainer.new()
	boxes.add_theme_constant_override("separation",20)
	strip.add_child(boxes)
	var button := Button.new()
	button.position = Vector2(686,32)
	button.size = Vector2(124,48)
	button.text = "" if sheet else "Nhận"
	button.flat = sheet!=null
	host.add_child(button)
	if sheet:
		art(picture(button,Rect2(0,1,124,45)),Rect2(0,685,141,51))
	var marker := picture(host,Rect2(696,13,104,86))
	var status := Label.new()
	status.position = Vector2(666,0)
	status.size = Vector2(166,112)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.add_child(status)
	if window:
		window.arrange(tab+ROW,[["",host],["",host.get_child(0)],[window.child(tab+ROW,0),value],["/Item List",strip],
			[GOODS,boxes],["/Button Get",button],["/Mark - Can Not Get",marker],["/Mark - Can Not Get",status]])
		window.arrange(tab+ROW+"/Button Get",[["",button.get_child(0)]] if sheet else [])
	if inked():
		host.get_child(0).add_theme_stylebox_override("panel",window.kit.box("chung/dong_ds",0.9))
		window.kit.write(value,window.kit.TITLE,64)
		window.kit.button(button,"chung/nut_chinh",30)
		marker.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var goods := Slots.entries(row.goods,items,{},{})
	var animation := AtlasTexture.new()
	animation.atlas = sheet
	animation.filter_clip = true
	var card := {"id":row.id,"state":-1,"value":value,"boxes":boxes,"strip":strip,"claim":button,
		"marker":marker,"status":status,"goods":goods,"animation":animation,"frame":0,"elapsed":0.0}
	for entry in goods:
		var item:Dictionary = items[str(entry.id)]
		entry.name = item.Name
		var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
		add_item(card,entry,icons.get(key,[]),textures)
	cards.append(card)
	update(card,row.state)

func update(card:Dictionary,state:int):
	if card.state==state:
		return
	card.state = state
	card.value.add_theme_color_override("font_color",Slots.COLORS[state])
	card.claim.visible = state==1
	card.claim.disabled = state!=1
	card.status.text = "Đã nhận" if state==2 else "Chưa đủ điều kiện"
	card.status.visible = not sheet and state!=1
	art(card.marker,Rect2(280 if state==2 else 144,685,134,110))
	card.marker.visible = sheet!=null and state!=1
	if inked():
		var kit = window.kit
		card.marker.texture = kit.image("hoat-dong/dau_da_nhan" if state==2 else "hoat-dong/dau_chua_dat")
		card.marker.visible = state!=1
		card.status.hide()
		card.value.add_theme_color_override("font_color",[kit.INK,kit.GOLD,kit.shade(Color.GREEN)][state])
		for box in card.boxes.get_children():
			kit.cell(box,state==1)
	set_frame(card,0)

func display(view:Dictionary,items:Dictionary,icons:Dictionary,textures:Dictionary):
	clear()
	has_data = true
	sheet = textures.get("milestones")
	if inked() or (sheet and (sheet.get_width()<1024 or sheet.get_height()<1520)):   # gói mới nối thêm hình khung hội thoại vào bên phải và dưới
		sheet = null
	var level:bool = view.kind==634
	title.text = "Thưởng cấp" if level else "Tích lũy đăng nhập"
	title.visible = not sheet
	art(banner,Rect2(0,0 if level else 200,1022,198))
	art(bottom,Rect2(0,572,1022,111))
	if inked():
		title.hide()
		window.banner(banner,["Tăng cấp tặng quà khủng","Cực nhiều phần thưởng đang đợi bạn"] if level else ["Tích lũy đăng nhập","Tặng quà hậu hĩnh!"],
			"hoat-dong/len_cap" if level else "hoat-dong/hop_ngay")
	if not level and not view.get("open",true):
		footer.text = "[center]Phúc lợi này chưa được mở![/center]"
	else:
		var pattern := "Bạn đang đạt cấp [color=green]%d[/color]." if level else "Bạn đã đăng nhập liên tiếp [color=green]%d ngày[/color]."
		var prompt := "Nhấn [color=yellow]Nhận[/color] tại mốc tương ứng để nhận quà." if view.get("hint",false) else ""
		footer.text = "[center]"+pattern%view.get("record",0)+prompt+"[/center]"
		if inked():
			footer.text = window.kit.on_paper(footer.text)
		for row in view.rows:
			add_row(row,items,icons,textures)
	show()
	reset_effects()
