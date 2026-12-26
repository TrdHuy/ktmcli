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
	if window:
		window.arrange(spot,[["",face],["/Fake Button",action]])
		if amount:
			var label:String = "/Input Background"+window.child(spot+"/Input Background",1)
			window.arrange(spot,[[label,total]])
			window.fit(spot+label,total)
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
