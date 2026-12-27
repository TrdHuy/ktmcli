extends ColorRect

const Spans = preload("name_spans.gd")
const Markup = preload("markup.gd")
const CHANNELS := {5:"Lân cận",6:"Môn phái",2:"Bang hội",8:"Thế giới"}
const FRAME := Vector2(477,578)
const CANVAS := Vector2(2230,1080)
const INVALID := "Thông tin kênh Chat bị lỗi, hãy đóng khung và thử lại!"
var frame := Panel.new()
var preview = preload("item_box.gd").new()
var content := LineEdit.new()
var channel := OptionButton.new()
var ok := Button.new()
var close := Button.new()
var separator := TextureRect.new()
var title := Label.new()
var help := RichTextLabel.new()
var pending := {}
var inspection := {}
var recipient := ""
var warning := ""
var sheet:Texture2D
var tags := RegEx.create_from_string("<[a-zA-Z/].*?>")

# Hình của bộ Thủy Mặc khung này cần, xem kit.gd.
const Kit = preload("kit.gd")
const ART := Kit.RIMS+["chung/khung_hop_thoai","chung/nut_dong","chung/nut_chinh","chung/nut_khoa","chung/nut_mui_ten_xuong","chung/o_nhap",
	"chung/khung_menu","chung/o_tron","chung/o_tron_co","chung/duong_ke","chung/quang_ba"]
var kit = null

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.add_theme_stylebox_override("panel",kit.box("chung/khung_hop_thoai",0.5))
	kit.write(title,kit.TITLE,36,kit.ACCENT)
	title.position += Vector2(22,8)
	kit.write(help,kit.TEXT,27)
	help.text = kit.on_paper(help.text)
	frame.add_child(kit.picture("chung/quang_ba",Rect2(36,20,42,38)))
	separator.hide()
	kit.rule(frame,Rect2(60,284,360,18))
	kit.cell(preview)
	kit.entry(content,30)
	kit.menu(channel,28)
	kit.button(ok,"chung/nut_chinh",32)
	kit.symbol(close,"chung/nut_dong",60)

func _ready():
	hide()
	top_level = true
	mouse_filter = MOUSE_FILTER_STOP
	color = Color(0,0,0,0.254902)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(layout)
	add_child(frame)
	frame.size = FRAME
	place(title,Rect2(22,9,358,52))
	title.text = "Quảng bá vật phẩm"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",34)
	title.add_theme_color_override("font_color",Color("ffdf88"))
	place(help,Rect2(26,76,425,96))
	help.bbcode_enabled = true
	help.scroll_active = false
	Markup.resize(help,23)
	help.text = "[center]Nhập [color=green]nội dung quảng bá[/color] và chọn [color=green]kênh[/color] tương ứng để tiến hành [color=orange]quảng bá[/color].[/center]"
	place(preview,Rect2(188,179,100,100))
	preview.pressed.connect(inspect)
	place(separator,Rect2(88,294,300,2))
	place(content,Rect2(30,314,419,144))
	var input_style := StyleBoxFlat.new()
	input_style.bg_color = Color.BLACK
	input_style.content_margin_left = 20
	input_style.content_margin_right = 20
	content.add_theme_stylebox_override("normal",input_style)
	content.max_length = 100
	content.placeholder_text = "Nhập nội dung quảng bá..."
	content.add_theme_font_size_override("font_size",26)
	place(channel,Rect2(30,478,200,70))
	channel.fit_to_longest_item = false
	channel.clip_text = true
	channel.add_theme_font_size_override("font_size",24)
	channel.item_selected.connect(update_caption)
	place(ok,Rect2(250,478,200,70))
	ok.text = "Gửi"
	ok.accessibility_name = "Gửi"
	place(close,Rect2(391,-14,100,100))
	close.text = "Đóng"
	close.accessibility_name = "Đóng"
	close.pressed.connect(dismiss)
	layout()

func place(node:Control,area:Rect2):
	frame.add_child(node)
	node.position = area.position
	node.size = area.size

func layout():
	var factor := minf(size.x/CANVAS.x,size.y/CANVAS.y)
	frame.scale = Vector2.ONE*factor
	frame.position = (size-FRAME*factor)/2

func sprite(region:Rect2) -> AtlasTexture:
	var part := AtlasTexture.new()
	part.atlas = sheet
	part.region = region
	part.filter_clip = true
	return part

func skin(node,area:Rect2,states:Array):
	var style := StyleBoxTexture.new()
	style.texture = sprite(area)
	for state in states:
		node.add_theme_stylebox_override(state,style)

func artwork(texture:Texture2D):
	if kit or not texture or texture==sheet or texture.get_size()!=Vector2(526,654):
		return
	sheet = texture
	skin(frame,Rect2(0,0,477,578),["panel"])
	var states := ["normal","hover","pressed","hover_pressed"]
	skin(ok,Rect2(202,584,200,70),states)
	skin(channel,Rect2(0,584,200,70),states)
	skin(channel.get_popup(),Rect2(404,584,100,70),["panel"])
	ok.text = ""
	close.text = ""
	close.flat = true
	close.icon = sprite(Rect2(480,0,45,51))
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	separator.texture = sprite(Rect2(0,580,300,2))

func inspect():
	if visible and pending:
		inspection = preview.preview()

func present(intent:Dictionary,item:Dictionary,textures:Dictionary,whisper:String):
	var rebind:bool = visible and not pending.is_empty()
	if not rebind:
		dismiss()
	warning = ""
	pending = intent.duplicate(true)
	inspection = {}
	artwork(textures.get("advertise"))
	preview.display(item.duplicate(),textures,false)
	if rebind:
		refresh_private(whisper)
		return
	recipient = whisper
	for id in CHANNELS:
		channel.add_item(CHANNELS[id],id)
	if recipient:
		channel.add_item("Mật - [%s]"%Spans.plain(recipient),7)
	channel.select(0)
	update_caption(0)
	show()
	layout()

func update_caption(index:int):
	channel.tooltip_text = channel.get_item_text(index)
	if channel.get_item_id(index)==7:
		channel.add_theme_color_override("font_color",kit.shade(Color("6bc4ff")) if kit else Color("6bc4ff"))
	elif kit:
		channel.add_theme_color_override("font_color",Kit.INK)
	else:
		channel.remove_theme_color_override("font_color")

func refresh_private(whisper:String):
	if not visible or recipient==whisper:
		return
	recipient = whisper
	# Existing private option resolves against the latest conversation on send.
	if channel.item_count==5:
		channel.set_item_text(4,"Mật - [%s]"%Spans.plain(recipient))
		if channel.selected==4:
			update_caption(4)

func dismiss():
	inspection = {}
	hide()
	channel.get_popup().hide()
	channel.clear()
	content.clear()
	preview.display({},{},false)
	pending = {}
	recipient = ""

func result() -> Dictionary:
	if not visible or not pending:
		return {}
	if content.text.is_empty():
		warning = "Hãy nhập vào nội dung quảng bá!"
		return {}
	var id := channel.get_selected_id()
	if not CHANNELS.has(id) and (id!=7 or recipient.is_empty()):
		warning = INVALID
		dismiss()
		return {}
	var intent := pending.duplicate()
	intent.confirmed = true
	intent.channel = id
	intent.to = recipient if id==7 else ""
	# Empty input is rejected before removing markup in the pinned client.
	intent.content = tags.sub(content.text,"",true)
	warning = ""
	dismiss()
	return intent
