extends Control

const Item = preload("item_box.gd")
const Card = preload("recharge_card.gd")
const Menu = preload("recharge.gd")
const Markup = preload("markup.gd")

var cells := []
var selected := -1
var pending := false
var sheet:Texture2D
var glow := AtlasTexture.new()
var elapsed := 0.0
var grid := Control.new()
var banner := TextureRect.new()
var side := TextureRect.new()
var lock := TextureRect.new()
var slogan := RichTextLabel.new()
var remaining := Label.new()
var credit := Label.new()
var day := Label.new()
var preview := Item.new()
var stamp := TextureRect.new()
var taken := Label.new()
var frame := -1
var lights := false
var heading := Label.new()
var award := Label.new()
var step := Vector2(110,60)
var window:Control                                       # khung dựng từ prefab, null thì trang giữ số đo của bảng cũ
var tab := ""
const CELL := "/Grid/Item Prefab"
const SIDE := "/Right Panel"

func label(node:Label,rect:Rect2,value:String,font:int=16):
	if not node.is_inside_tree():
		add_child(node)
	node.position = rect.position
	node.size = rect.size
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.clip_text = true
	node.text = value
	node.add_theme_font_size_override("font_size",font)
	node.add_theme_constant_override("outline_size",3)
	node.add_theme_color_override("font_outline_color",Color.BLACK)
	node.mouse_filter = MOUSE_FILTER_IGNORE

var previews := []

func _ready():
	hide()
	position = Vector2(15,70)
	size = Vector2(855,396)
	for art in [banner,side,lock,stamp]:
		add_child(art)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.mouse_filter = MOUSE_FILTER_IGNORE
	label(heading,Rect2(0,1,666,28),"Phúc Lợi Thẻ Tháng",21)
	add_child(slogan)
	slogan.position = Vector2(0,27)
	slogan.size = Vector2(666,41)
	slogan.bbcode_enabled = true
	slogan.scroll_active = false
	slogan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slogan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slogan.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slogan.add_theme_font_size_override("normal_font_size",16)
	slogan.add_theme_constant_override("outline_size",3)
	slogan.add_theme_color_override("font_outline_color",Color.BLACK)
	slogan.mouse_filter = MOUSE_FILTER_IGNORE
	label(remaining,Rect2(0,68,666,25),"")
	label(award,Rect2(657,101,198,24),"Phần Thưởng",18)
	label(day,Rect2(657,125,198,22),"")
	label(credit,Rect2(657,228,157,40),"")
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label(taken,Rect2(657,268,198,54),"Đã nhận")
	add_child(grid)
	grid.position = Vector2(30,100)
	grid.size = Vector2(610,296)
	add_child(preview)
	preview.position = Vector2(716,148)
	preview.pressed.connect(func(): previews.append(preview.preview()))
	glow.filter_clip = true
	visibility_changed.connect(update_clock)
	clear()

func dress(frame_:Control,path:String):
	window = frame_
	tab = path
	var purse := HBoxContainer.new()                         # số đồng khóa và hình đồng khóa đứng giữa hàng
	purse.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(purse)
	for node in [credit,lock]:
		node.reparent(purse)
		node.size_flags_vertical = SIZE_SHRINK_CENTER
	for node in [credit,remaining]:
		node.clip_text = false
	credit.autowrap_mode = TextServer.AUTOWRAP_OFF
	window.arrange(tab,[["",self],["/Banner",banner],["/Banner/Title",heading],["/Banner/Slogan Text",slogan],
		["/Banner/Day Remain Label",remaining],[SIDE,side],[SIDE+"/Title",award],[SIDE+"/Day Text",day],[SIDE+"/Item",preview],
		[SIDE+"/Mark Already Gotten",stamp],[SIDE+"/Mark Already Gotten",taken],[SIDE+"/Bound Token Box",purse],
		[SIDE+"/Bound Token Box/Bound Token Text",credit],[SIDE+"/Bound Token Box/Icon",lock],["/Grid",grid]])
	var gap:Array = window.specs[tab+"/Grid"].flow.gap
	step = window.spot_of(tab,CELL).size+Vector2(gap[0],gap[1])

func inked() -> bool:
	return window!=null and window.kit!=null

func ink():
	var kit = window.kit
	window.banner(banner,[])
	for art in [side,lock,stamp]:
		art.show()
	if side.get_child_count()==0:
		side.add_child(kit.panel("chung/khung_sang",Rect2(0,8,side.size.x,side.size.y-16),0.6))
	lock.texture = kit.bound("chung/dong")
	stamp.texture = kit.image("hoat-dong/dau_da_nhan")
	for art in [lock,stamp]:
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	kit.write(heading,kit.TITLE,44,kit.ACCENT)
	slogan.add_theme_constant_override("line_separation",-9)
	for row in [[heading,Rect2(96,12,560,53)],[slogan,Rect2(96,62,570,76)],[remaining,Rect2(96,134,400,38)]]:   # tránh cành trúc và vệt đỏ
		row[0].custom_minimum_size = Vector2.ZERO                # prefab để ô rộng hơn, chữ sẽ đè lên túi tiền
		row[0].position = row[1].position
		row[0].size = row[1].size
	kit.cell(preview)

func update_clock():
	set_process(is_visible_in_tree() and lights and sheet!=null)
	if is_processing():
		frame = -1
		_process(0)

func clear():
	previews.clear()
	hide()
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	cells.clear()
	selected = -1
	pending = false
	day.text = ""
	preview.display({},{},false)
	stamp.hide()
	taken.hide()
	lights = false
	set_process(false)

func apply(art:TextureRect,rect:Rect2,source:Rect2):
	if not window:
		art.position = rect.position
		art.size = rect.size
	art.texture = Card.region(sheet,source) if sheet else null
	art.visible = sheet!=null

func _process(delta:float):
	# The reference waits between sprites and never skips a frame on a slow device.
	elapsed += delta
	if frame>=0 and elapsed<2.0/30.0:
		return
	frame = (frame+1)%30
	elapsed = 0.0
	glow.region = Rect2((frame%10)*102,int(frame/10)*102+432,102,102)

func entry(row:Dictionary,items:Dictionary,icons:Dictionary) -> Dictionary:
	var fields := str(row.goods).split(",")
	if fields.size()<2 or not fields[0].is_valid_int() or not fields[1].is_valid_int():
		return {}
	var id := fields[0].to_int()
	var item:Dictionary = items.get(str(id),{})
	if not item:
		return {}
	var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
	var region:Array = icons.get(key,[])
	var reward := Item.reward(id,fields[1].to_int(),item)
	reward.icon = region if region.size()==5 else []
	reward.unbound = false
	return reward

func add_cell(row:Dictionary,reward:Dictionary,textures:Dictionary):
	var index := cells.size()
	var box := Item.new()
	grid.add_child(box)
	box.custom_minimum_size = Vector2(56,56)
	box.size = box.custom_minimum_size
	if inked():
		window.kit.cell(box,row.get("available",row.state==1))
	box.display(reward,textures,false)
	box.disabled = false
	var available:bool = row.get("available",row.state==1)
	var caption := "Ngày %d"%row.id
	box.tooltip_text = caption
	if reward:
		box.tooltip_text += "   %s ×%d"%[reward.name,reward.count]
	var ribbon := TextureRect.new()
	box.add_child(ribbon)
	ribbon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ribbon.mouse_filter = MOUSE_FILTER_IGNORE
	apply(ribbon,Rect2(0,0,52,52),Rect2(136,312,90,90))
	var badge := Label.new()
	box.add_child(badge)
	label(badge,Rect2(-7,9,48,16),caption,11)
	var parts := [["/UIItemBox",box],["/Date Box",ribbon],["/Date Box/Date Time Text",badge]]
	if available:
		lights = true
		if sheet:
			var animation := TextureRect.new()
			box.add_child(animation)
			animation.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			animation.mouse_filter = MOUSE_FILTER_IGNORE
			animation.texture = glow
			animation.position = Vector2(-8,-8)
			animation.size = Vector2(72,72)
			parts.append(["/Animation - Can Get",animation])
		else:
			badge.add_theme_color_override("font_color",Color.GOLD)
	if row.state==2:
		if sheet or inked():
			var mark := TextureRect.new()
			box.add_child(mark)
			mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mark.mouse_filter = MOUSE_FILTER_IGNORE
			apply(mark,Rect2(0,5,56,46),Rect2(0,312,134,110))
			if inked():
				mark.show()
				mark.texture = window.kit.image("chung/dau_check")
				mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			parts.append(["/Mark Already Gotten",mark])
		else:
			badge.text = "✓ %d"%row.id
	if window:
		window.arrange(tab+CELL,parts)
	box.position = step*Vector2(index%6,index/6)
	badge.pivot_offset = badge.size/2
	badge.rotation = -PI/4
	if inked():                                              # ngày viết thẳng ở mép trên của ô, không có dải chéo
		badge.rotation = 0
		badge.position = Vector2(0,-4)
		badge.size = Vector2(box.size.x,26)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		window.kit.caption(badge,23)
	cells.append({"box":box,"row":row,"reward":reward,"available":available})

func display(view:Dictionary,items:Dictionary,icons:Dictionary,textures:Dictionary):
	var previous := -1 if view.get("refresh",not pending) else selected
	clear()
	sheet = textures.get("monthly")
	if inked() or (sheet and sheet.get_size()!=Vector2(1024,744)):
		sheet = null
	apply(banner,Rect2(0,0,855,94),Rect2(0,0,1022,198))
	apply(side,Rect2(657,100,198,295),Rect2(0,200,1022,111))
	apply(lock,Rect2(813,235,34,27),Rect2(570,312,42,33))
	apply(stamp,Rect2(719,266,74,61),Rect2(0,312,134,110))
	if inked():
		ink()
	stamp.hide()
	credit.text = Menu.money(view.credit)+("" if sheet or inked() else " đồng khóa")
	slogan.text = Markup.colors(view.slogan if view.slogan else "")
	if inked():
		slogan.text = window.kit.on_paper(slogan.text)
		var kit = window.kit
		kit.resize(slogan,kit.Fit.points(slogan.get_theme_font("normal_font"),slogan.get_parsed_text(),slogan.size+Vector2(0,9),30,16))
	remaining.text = "Số ngày còn lại: %d"%view.remaining
	glow.atlas = sheet
	for row in view.rows:
		add_cell(row,entry(row,items,icons),textures)
		if row.id==previous:
			selected = previous
	show()
	update_clock()

func select(index:int,textures:Dictionary):
	var cell:Dictionary = cells[index]
	selected = cell.row.id
	day.text = "Ngày %d"%selected
	preview.display(cell.reward,textures,false)
	stamp.visible = (sheet!=null or inked()) and cell.row.state==2
	taken.visible = sheet==null and not inked() and cell.row.state==2
