extends Button

static func supported(sheet:Texture2D) -> bool:
	return sheet!=null and sheet.get_size() in [Vector2(1024,844),Vector2(1024,1000)]

var face := TextureRect.new()
var action := TextureRect.new()
var total := Label.new()
var window:Control                                       # khung dựng từ prefab, null thì nút giữ số đo của bảng cũ
var spot := ""

func _ready():
	for child in [face,action,total]:
		child.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(child)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	action.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.size = Vector2(144,370)
	action.position = Vector2(15,318)
	action.size = Vector2(114,31)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	total.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	total.clip_text = true
	total.hide()

static func region(sheet:Texture2D,rect:Rect2) -> AtlasTexture:
	var image := AtlasTexture.new()
	image.atlas = sheet
	image.region = rect
	image.filter_clip = true
	return image

const TITLES := ["Nạp lần đầu","Nạp mỗi ngày","Tích lũy nạp","Tích lũy tiêu phí"]
const NOTES := ["Nạp lần đầu\nmức bất kỳ","0:00 mỗi ngày tính\nNạp càng nhiều,\nthưởng càng nhiều","Hiện đã tích lũy nạp","Hiện đã tích lũy tiêu phí"]
const PICTURES := ["hoat-dong/ruong_mo","hoat-dong/lich","hoat-dong/ruong_qua","hoat-dong/qua_dao"]
var parts := []

# Thẻ theo bộ Thủy Mặc: nền, hình, tên, lời giải thích, ô số tiền và nút, chỗ đặt lấy từ prefab.
func ink(index:int,amount:String,back:bool):
	var kit = window.kit
	for part in parts:
		part.free()
	var place := func(path:String) -> Rect2: return window.spot_of(spot,path)
	var tag:Panel = kit.panel("chung/nut_chinh",place.call("/Fake Button"))
	parts = [kit.panel("hoat-dong/the_hang_vip",place.call(""),0.75),kit.picture(PICTURES[index],Rect2(38,84,195,195)),tag]
	for row in [[TITLES[index],Rect2(14,392,243,56),kit.TITLE,38,Color("ffe38a")],[NOTES[index],Rect2(14,448,243,54 if amount else 124),kit.TEXT,30,kit.CREAM],
			["Nhấp thu" if back and index==0 else "Nhấp xem",tag.get_rect(),kit.TITLE,32,kit.CREAM]]:
		var line := Label.new()
		line.text = row[0]
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_theme_constant_override("line_spacing",-6)
		kit.write(line,row[2],kit.Fit.points(kit.font(row[2]),row[0],row[1].size,row[3],18,false),row[4])
		parts.append(kit.place(line,row[1]))
	if amount:
		var purse:Rect2 = place.call("/Input Background")
		parts.append_array([kit.panel("chung/o_nhap_toi",purse),kit.picture("chung/dong",Rect2(purse.position+Vector2(153,8),Vector2(44,38)))])
	for i in parts.size():
		add_child(parts[i])
		move_child(parts[i],i)

func display(sheet:Texture2D,index:int,caption:String,amount:String="",back:=false):
	var skinned := supported(sheet)
	flat = skinned
	text = "" if skinned else caption
	tooltip_text = caption
	face.visible = skinned
	action.visible = skinned
	total.visible = amount!="" and (not back or skinned)
	total.text = amount
	face.texture = region(sheet,Rect2(index*256,0,256,660)) if skinned else null
	action.texture = region(sheet,Rect2(692,724 if back and index==0 else 664,204,55)) if skinned else null
	var inked:bool = window!=null and window.kit!=null
	if inked:
		flat = true
		window.kit.hush(self)
		text = ""
		face.hide()
		action.hide()
		total.visible = amount!=""
		ink(index,amount,back)
	if window:
		window.arrange(spot,[["",face],["/Fake Button",action]])
		if amount:
			var label:String = "/Input Background"+window.child(spot+"/Input Background",1)
			window.arrange(spot,[[label,total]])
			window.fit(spot+label,total)
			if inked:
				total.autowrap_mode = TextServer.AUTOWRAP_OFF
				total.position.x += 12
				total.custom_minimum_size.x = 136
				total.size.x = 136
				window.kit.write(total,window.kit.TEXT,window.kit.Fit.points(window.kit.font(window.kit.TEXT),amount,Vector2(136,INF),32,16,false),window.kit.CREAM)
	elif skinned:
		size = face.size
		total.position = Vector2(18,267)
		total.size = Vector2(78,28)
		total.add_theme_font_size_override("font_size",12 if amount.length()<12 else 10)
	else:
		size = Vector2(150,45) if back else Vector2(201,370)
		total.position = Vector2(0,232)
		total.size = Vector2(201,60)
		total.remove_theme_font_size_override("font_size")
