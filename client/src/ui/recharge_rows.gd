extends ScrollContainer

const Card = preload("recharge_card.gd")
const Rewards = preload("welfare_slots.gd")
const ItemBox = preload("item_box.gd")
const Menu = preload("recharge.gd")
var cards := []
var column := VBoxContainer.new()
var sheet:Texture2D
var first := false

var previews := []
var window:Control                                       # khung dựng từ prefab, null thì trang giữ số đo của bảng cũ
var tab := ""                                            # mẫu của một dòng quà
const LIST := "/Award Item List"
const GOODS := "/Item List/Viewport/Content"

# Mục nạp lần đầu là một trang cố định có hình ngang ở trên, các mục khác lặp lại một dòng mẫu.
func dress(frame:Control,page:String,part:String):
	window = frame
	if window.specs.has(page+part+LIST):
		tab = page+part+LIST+"/Viewport/Content/UIWelfare_Recharge_ItemList"
		window.arrange(page,[[part+LIST,self],[part+LIST+"/Viewport/Content",column]])
	else:
		tab = page+part+"/Award Item Box"
		window.arrange(page,[[part+"/Banner",self]])
		size.y = window.specs[page+part].rect[3]
		column.add_theme_constant_override("separation",-roundi(window.spot_of(tab,"/../Banner").end.y))

func _ready():
	hide()
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	scroll_deadzone = 8
	column.add_theme_constant_override("separation",10)
	add_child(column)

func picture(host:Control,rect:Rect2,region:Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.position = rect.position
	image.size = rect.size
	if sheet:
		image.texture = Card.region(sheet,region)
	host.add_child(image)
	return image

func contents(host:Control,goods:Array,textures:Dictionary) -> ScrollContainer:
	var strip := ScrollContainer.new()
	strip.vertical_scroll_mode = SCROLL_MODE_DISABLED
	strip.horizontal_scroll_mode = SCROLL_MODE_SHOW_NEVER
	strip.scroll_deadzone = 8
	strip.position = Vector2(18,15 if first else 21)
	strip.size = Vector2(620 if first else 464,90)
	host.add_child(strip)
	var boxes := HBoxContainer.new()
	boxes.add_theme_constant_override("separation",24)
	strip.add_child(boxes)
	for entry in goods:
		var box := ItemBox.new()
		if inked():
			window.kit.cell(box)
		boxes.add_child(box)
		box.custom_minimum_size = Vector2(88,88)
		box.tooltip_text = entry.label
		box.mouse_filter = MOUSE_FILTER_PASS
		box.display(entry,textures,false)
		box.pressed.connect(func(): previews.append(box.preview()))
	if window:
		window.arrange(tab,[["/Item List",strip],[GOODS,boxes]])
		for box in boxes.get_children():
			window.arrange(tab+GOODS,[["/UIItemBox",box]])
	return strip

func inked() -> bool:
	return window!=null and window.kit!=null

func add_reward(row:Dictionary,goods:Array,textures:Dictionary):
	var host := Control.new()
	host.custom_minimum_size = Vector2(656,198 if first else 136)
	column.add_child(host)
	var rect := Rect2(0,0,656,120 if first else 136)
	if sheet and sheet.get_height()>=1000:
		picture(host,rect,Rect2(0,846,689,153))
	else:
		var background := Panel.new()
		background.size = rect.size
		background.mouse_filter = MOUSE_FILTER_IGNORE
		host.add_child(background)
	var strip := contents(host,goods,textures)
	var button := Button.new()
	button.position = Vector2(235,136) if first else Vector2(509,27)
	button.size = Vector2(186,57) if first else Vector2(128,48)
	button.flat = sheet!=null
	host.add_child(button)
	var art := picture(button,Rect2(Vector2.ZERO,button.size),Rect2(692,784,196,60))
	var stamp := picture(host,Rect2(button.position+button.size/2-Vector2(46,38),Vector2(92,76)),Rect2(900,664,120,98))
	var amount:Label
	if not first:
		amount = Label.new()
		amount.position = Vector2(494,81)
		amount.size = Vector2(158,52)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		amount.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		amount.text = Menu.money(row.threshold)
		host.add_child(amount)
	if window:
		var claim := "/../Button Get" if first else "/Button Get All"
		window.arrange(tab,[["",host],["",host.get_child(0)],[claim,button],["/../Mark - Already Gotten" if first else "/Mark - Already Gotten",stamp]]
			+([["/Text Require Amount",amount]] if amount else []))
		if inked():
			host.get_child(0).add_theme_stylebox_override("panel",window.kit.box("chung/dong_ds",0.9))
			window.kit.button(button,"chung/nut_chinh",30)
			button.flat = false
			stamp.texture = window.kit.image("hoat-dong/dau_da_nhan")
			stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if amount:                                       # không đè lên mốc tiền ở dưới nút
				stamp.size = Vector2(84,84)
				stamp.position = button.position+(button.size-stamp.size)/2-Vector2(0,6)
		window.arrange((tab+claim).simplify_path(),[["",art]])
	cards.append({"claim":button,"goods":goods,"id":row.id,"activity":row.activity,"art":art,
		"stamp":stamp,"amount":amount,"strip":strip,"can_bind":first or row.state==1})

func populate(activity:int,rows:Array,items:Dictionary,icons:Dictionary,textures:Dictionary):
	clear()
	first = activity==1
	sheet = textures.get("recharge")
	if not Card.supported(sheet) or inked():
		sheet = null
	if not window:
		position = Vector2(185,80 if sheet else 132)
		size = Vector2(685,450-position.y)
	if first and (sheet or inked()):
		picture(column,Rect2(0,0,656,145),Rect2(0,664,689,153)).custom_minimum_size = Vector2(656,145)
		if window:
			window.arrange(tab,[["/../Banner",column.get_child(0)]])
		if inked():
			window.banner(column.get_child(0),["Nạp lần đầu bất kỳ","có thể nhận quà hậu hĩnh!"])
	for row in rows:
		var goods := Rewards.entries(row.goods,items,{},{})
		for entry in goods:
			var item:Dictionary = items[str(entry.id)]
			var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
			var region:Array = icons.get(key,[])
			entry.icon = region if region.size()==5 else []
			entry.name = item.Name
			entry.unbound = false
		add_reward(row,goods,textures)
	update_states(rows)

func update_states(rows:Array):
	for i in mini(cards.size(),rows.size()):
		var state:int = rows[i].state
		var card:Dictionary = cards[i]
		card.claim.disabled = state!=1
		card.claim.tooltip_text = "Đã nhận" if state==2 else "Nhận thưởng"
		card.claim.text = ("" if state==2 else "Nhận") if inked() else ("" if sheet else card.claim.tooltip_text)
		card.art.visible = sheet!=null
		card.art.self_modulate = Color.WHITE if state==1 else Color(0.55,0.55,0.55)
		card.stamp.visible = (sheet!=null or inked()) and state==2

func clear():
	previews.clear()
	cards.clear()
	scroll_vertical = 0
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
