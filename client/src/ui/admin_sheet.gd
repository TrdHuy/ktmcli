extends ColorRect

# Pending requests belong to the role that opened this sheet.
const ArtButton = preload("sprite_button.gd")
const SIZE := Vector2(1588,999)
const UNAVAILABLE := "Phiên bản này chưa hỗ trợ lệnh GM."
const EMPTY := "Chưa nhập lệnh GM!!!"

var frame := Panel.new()
var command := LineEdit.new()
var submit := ArtButton.new()
var close := ArtButton.new()
var scroll := ScrollContainer.new()
var entries := VBoxContainer.new()
var icons := {}
var pending:Array[String] = []
var owner_role := 0
var submissions := []
var reflow := 0
const Kit = preload("kit.gd")
const ART := ["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_chinh","chung/nut_khoa","chung/o_nhap",
	"chung/khung_noi_dung","chung/cuon_nen","chung/cuon_num"]
var kit = null
var guide := RichTextLabel.new()
var prompt:Label

func _init(textures:Dictionary={}):
	for name in ["Background","Input","Btn_close","Btn_xacnhan","chep-do"]:
		var image = textures.get("editor_"+name)
		if image:
			icons[name] = image
	hide()
	color = Color(0,0,0,0.58)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(frame)
	frame.size = SIZE
	if icons.has("Background"):
		var style := StyleBoxTexture.new()
		style.texture = icons.Background
		frame.add_theme_stylebox_override("panel",style)
	if icons.has("Input"):
		var style := StyleBoxTexture.new()
		style.texture = icons.Input
		style.content_margin_left = 30
		style.content_margin_right = 30
		command.add_theme_stylebox_override("normal",style)
	prompt = text_at(frame,"Nhập lệnh:",Vector2(145,123),Vector2(200,50),36,Color("faff00"))
	command.placeholder_text = "Nhập lệnh vào đây, sau đó ấn Xác nhận..."
	command.add_theme_font_size_override("font_size",30)
	command.max_length = 0
	command.virtual_keyboard_show_on_focus = true
	command.context_menu_enabled = false
	command.drag_and_drop_selection_enabled = false
	place(frame,command,Vector2(345,108),Vector2(796,80))
	key(frame,submit,"Btn_xacnhan","Xác nhận",Vector2(1171,108),Vector2(270,80))
	key(frame,close,"Btn_close","×",Vector2(1503,17),Vector2(64,64))
	submit.pressed.connect(request)
	close.pressed.connect(dismiss)
	guide.mouse_filter = MOUSE_FILTER_IGNORE
	guide.bbcode_enabled = true
	guide.scroll_active = false
	for style in ["normal_font_size","italics_font_size"]:
		guide.add_theme_font_size_override(style,30)
	guide.text = ("[fill][color=#52ffee][u]Chú ý:[/u][/color]   Lệnh nhập vào có "
		+"[color=#ffb452][i]phân biệt[/i][/color] chữ hoa, chữ thường. Giữa "
		+"[color=#52ceff]câu lệnh[/color] và [color=#52ceff]các tham biến[/color] "
		+"được ngăn cách nhau bởi [color=#ffb452]ký tự khoảng trống[/color].[/fill]")
	place(frame,guide,Vector2(60,242),Vector2(1467,92))
	place(frame,scroll,Vector2(121,340),Vector2(1346,604))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(entries)
	entries.size_flags_horizontal = SIZE_EXPAND_FILL
	entries.add_theme_constant_override("separation",30)
	set_process(false)

# Gọi ngay sau khi dựng, trước populate().
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	for button in [submit,close]:
		button.bind_images({})
	var shelf:Panel = kit.panel("chung/khung_noi_dung",scroll.get_rect().grow_individual(30,10,40,10))
	frame.add_child(shelf)
	frame.move_child(shelf,0)
	kit.backdrop(frame,"Lệnh GM",Rect2(14,24,SIZE.x-28,SIZE.y-40))
	kit.write(prompt,Kit.TITLE,40)
	kit.entry(command,32)
	kit.button(submit,"chung/nut_chinh",36)
	kit.symbol(close,"chung/nut_dong",64)
	for style in ["normal_font","italics_font"]:
		guide.add_theme_font_override(style,kit.font(Kit.TEXT))
		guide.add_theme_font_size_override(style+"_size",33)
	guide.add_theme_color_override("default_color",Kit.INK)
	guide.add_theme_constant_override("line_separation",-6)
	guide.text = Kit.on_paper(guide.text)
	kit.scrollbar(scroll.get_v_scroll_bar())

static func place(host:Control,node:Control,point:Vector2,extent:Vector2):
	host.add_child(node)
	node.position = point
	node.size = extent

func key(host:Control,node:ArtButton,skin:String,caption:String,point:Vector2,extent:Vector2):
	node.configure(skin,skin)
	node.bind_images(icons)
	node.text = caption
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_size_override("font_size",32)
	place(host,node,point,extent)

static func text_at(host:Control,caption:String,point:Vector2,extent:Vector2,font_size:int,tint:Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.add_theme_color_override("font_color",tint)
	label.add_theme_font_size_override("font_size",font_size)
	place(host,label,point,extent)
	return label

func layout(view:Vector2):
	var factor := minf(view.x/SIZE.x,view.y/SIZE.y)
	frame.scale = Vector2.ONE*factor
	frame.position = (view-SIZE*factor)*0.5

func populate(rows:Array):
	for row in entries.get_children():
		entries.remove_child(row)
		row.queue_free()
	for pair in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",20)
		row.mouse_filter = MOUSE_FILTER_PASS
		entries.add_child(row)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation",10)
		column.custom_minimum_size = Vector2(1150,90)
		column.mouse_filter = MOUSE_FILTER_PASS
		row.add_child(column)
		var lines := [help(column,36,Color("05ff00")),help(column,30,Color("bebebe"))]
		for i in 2:
			lines[i].text = pair[i]
			if kit:
				# Dòng giữ nguyên chiều cao thì nút Chép không xê dịch.
				var room:float = ThemeDB.fallback_font.get_height([36,30][i])/kit.font(Kit.TEXT).get_height(100)*100
				kit.write(lines[i],Kit.TEXT,floori(room),[Kit.shade(Color("05ff00")),Kit.INK][i])
				lines[i].custom_minimum_size.y = ThemeDB.fallback_font.get_height([36,30][i])
		var copy := ArtButton.new()
		key(row,copy,"chep-do","Chép",Vector2.ZERO,Vector2(170,90))
		if kit:
			copy.bind_images({})
			kit.button(copy,"chung/nut_chinh",34)
		copy.custom_minimum_size = Vector2(170,90)
		copy.size_flags_vertical = SIZE_SHRINK_CENTER
		copy.mouse_filter = MOUSE_FILTER_PASS
		copy.pressed.connect(paste.bind(pair[0]))
	reflow = 2
	set_process(true)

# Both lines wrap inside the 1150 px column and grow the row.
static func help(host:Control,font_size:int,tint:Color) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.scroll_active = false
	label.fit_content = true
	label.bbcode_enabled = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("normal_font_size",font_size)
	label.add_theme_color_override("default_color",tint)
	host.add_child(label)
	return label

func _process(_delta):
	reflow -= 1
	if reflow<=0:
		entries.queue_sort()
		set_process(false)

func paste(template:String):
	if is_visible_in_tree():
		command.text = template.get_slice(" ",0)

func request():
	if is_visible_in_tree():
		pending.append(command.text)

func dismiss():
	hide()
	owner_role = 0
	submissions.clear()
	command.release_focus()
	command.clear()
	pending.clear()

func refresh(data:Dictionary,opening:bool) -> Array:
	if data.get("phase")!="playing" or data.get("gm_auth",0)!=1:
		dismiss()
		return []
	if visible and owner_role!=data.get("role",0):
		dismiss()
		return []
	if opening and not visible:
		owner_role = data.get("role",0)
		command.clear()
		show()
	var notices := []
	for text in pending:
		if text.is_empty():
			notices.append(EMPTY)
		if owner_role>0 and data.get("editor_ready",false):
			submissions.append({"op":"submit_editor","text":text,"role":owner_role})
		elif not text.is_empty():
			notices.append(UNAVAILABLE)
	pending.clear()
	return notices
