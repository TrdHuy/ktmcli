extends Control

const COLORS := [Color("b2bac9"),Color("ffd869"),Color("88e8b2")]
const ListPanel = preload("slot_list.gd")
const Card = preload("recharge_card.gd")
var cells := []
var sheet:Texture2D
var opened := false
var banner := TextureRect.new()
var title := Label.new()
var background := TextureRect.new()
var bottom := TextureRect.new()
var footer := RichTextLabel.new()
var scroll := ScrollContainer.new()
var strip := HBoxContainer.new()
var popup := ListPanel.new()
var artwork := {}

static func duration(seconds:int) -> String:
	var parts := PackedStringArray()
	for unit in [[3600,"giờ"],[60,"phút"],[1,"giây"]]:
		var count := int(seconds/unit[0])
		if count>0:
			parts.append("%d %s"%[count,unit[1]])
		seconds %= unit[0]
	return " ".join(parts) if parts else "0 giây"

static func percent(seconds:int,threshold:int) -> int:
	return clampi(int(seconds*100.0/threshold),0,100) if threshold>0 else 0

static func entries(goods:String,items:Dictionary,icons:Dictionary,textures:Dictionary) -> Array:
	var result := []
	for entry in goods.split("|"):
		var pair := entry.split(",")
		if pair.size()<2 or not pair[0].is_valid_int() or not pair[1].is_valid_int():
			continue
		var id := pair[0].to_int()
		var count := pair[1].to_int()
		var item:Dictionary = items.get(str(id),{})
		if item.is_empty():
			continue
		var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
		var box:Array = icons.get(key,[])
		var texture:AtlasTexture
		if box.size()==5 and textures.has("items%d"%int(box[0])):
			texture = AtlasTexture.new()
			texture.atlas = textures["items%d"%int(box[0])]
			texture.region = Rect2(box[1],box[2],box[3],box[4])
		var reward := preload("item_box.gd").reward(id,count,item)
		reward.label = "%s ×%d"%[item.Name,count]
		reward.icon = texture
		result.append(reward)
	return result

func _ready():
	hide()
	position = Vector2(15,70)
	size = Vector2(855,396)
	mouse_filter = MOUSE_FILTER_IGNORE
	for node in [banner,background,bottom,title,footer,scroll]:
		add_child(node)
	for art in [banner,background,bottom]:
		art.mouse_filter = MOUSE_FILTER_IGNORE
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.size = Vector2(855,104)
	title.size = banner.size
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",24)
	background.position = Vector2(9,106)
	background.size = Vector2(837,229)
	bottom.position = Vector2(0,340)
	bottom.size = Vector2(855,56)
	footer.position = Vector2(12,345)
	footer.size = Vector2(831,46)
	footer.bbcode_enabled = true
	footer.scroll_active = false
	footer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scroll.position = Vector2(30,110)
	scroll.size = Vector2(796,163)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 8
	scroll.add_child(strip)
	strip.add_theme_constant_override("separation",6)
	visibility_changed.connect(close_list)

var window:Control                                       # khung dựng từ prefab, null thì trang giữ số đo của bảng cũ
var tab := ""
const LIST := "/Item List Box/Scroll View/Viewport"

func dress(frame:Control,path:String):
	window = frame
	tab = path
	window.arrange(tab,[["",self],["/Banner",banner],["/Banner",title],["/Item List Box",background],["/Bottom Panel",bottom],
		["/Bottom Panel"+window.child(tab+"/Bottom Panel",0),footer],[LIST,scroll],[LIST+"/Content",strip]])

func close_list():
	if not is_visible_in_tree():
		popup.dismiss()

func show_list(cell):
	if cell in cells:
		popup.display(cell.prizes,artwork,ListPanel.WELFARE)

func display(view:Dictionary,items:Dictionary,icons:Dictionary,textures:Dictionary):
	clear()
	artwork = textures
	var online:bool = view.kind==541
	sheet = textures.get("daily")
	var inked:bool = window!=null and window.kit!=null
	if inked or (sheet and sheet.get_size()!=Vector2(1024,492)):
		sheet = null
	banner.texture = Card.region(sheet,Rect2(0,0 if online else 200,1022,198)) if sheet else null
	title.visible = not sheet
	title.text = "Online" if online else "7 ngày"
	var atlas:Texture2D = textures.get("milestones")
	if inked or (atlas and (atlas.get_width()<1024 or atlas.get_height()<1520)):
		atlas = null
	background.texture = Card.region(atlas,Rect2(0,400,938,170)) if atlas else null
	if not window:
		background.size.y = 229 if online else 154
	bottom.texture = Card.region(atlas,Rect2(0,572,1022,111)) if atlas else null
	if inked:
		title.hide()
		window.banner(banner,["Online mỗi ngày","Nhận quà ngẫu nhiên"] if online else ["Đăng nhập nhận thưởng ngẫu nhiên","Số ngày liên tục càng nhiều, thưởng càng nhiều"],
			"hoat-dong/dong_ho" if online else "hoat-dong/lich")
		if background.get_child_count()==0:
			background.add_child(window.kit.panel("chung/khung_sang",Rect2(Vector2.ZERO,background.size),0.6))
	show()
	opened = view.get("open",true)
	if not opened:
		footer.text = "[center]Phúc lợi này chưa được mở![/center]"
		return
	for row in view.rows:
		var cell := preload("daily_slot.gd").new()
		strip.add_child(cell)
		var options := entries(row.goods,items,{},{})
		for option in options:
			var item:Dictionary = items[str(option.id)]
			var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
			var region:Array = icons.get(key,icons.get("Icon/EquipIcon1.unity3d/hoicham",[]))
			option.icon = region if region.size()==5 else []
		if window:
			cell.dress(window,tab+LIST+"/Content/Award Day Prefab")
		cell.setup(row,options,duration(row.threshold) if online else "Ngày %d"%row.id,online,textures)
		cell.preview.pressed.connect(show_list.bind(cell))
		cells.append(cell)

func update(online:bool,seconds:int,step:int,hint:bool):
	if not opened:
		return
	var note:String
	if online:
		note = "Bạn đã Online tổng cộng [color=green]%s[/color]."%duration(seconds)
		if hint:
			note += " Nhấn [color=yellow]Nhận[/color] để nhận phần thưởng mốc hiện tại."
	else:
		# Máy chủ gửi số ngày thật cộng 1, điều kiện mở nút Nhận dựa vào số đó (KiemTheMobile#353).
		note = "Bạn đã đăng nhập liên tiếp [color=green]%d ngày[/color]."%maxi(seconds-1,0)
		if hint:
			note += "Ấn [color=green]Nhận[/color] để nhận quà."
	footer.text = "[center]"+(window.kit.on_paper(note) if window and window.kit else note)+"[/center]"
	for cell in cells:
		var ready:bool = seconds>=cell.row.threshold if online else cell.row.id==step+1
		cell.set_state(2 if cell.row.id<=step else int(ready))
		if online:
			cell.progress.set_progress(percent(seconds,cell.row.threshold))

func clear():
	hide()
	opened = false
	scroll.scroll_horizontal = 0
	cells.clear()
	for child in strip.get_children():
		strip.remove_child(child)
		child.queue_free()
	popup.dismiss()
	artwork = {}
