extends ColorRect

const SECONDS := 30
var picture := TextureRect.new()
var time_left := Label.new()
var choices := HBoxContainer.new()
var submit := Button.new()
var events := []
var remaining := 0.0
var selected := -1
var options := []
var panel := Panel.new()
var heading := Label.new()
var help := RichTextLabel.new()
const Kit = preload("kit.gd")
const ART := ["chung/khung_hop_thoai","chung/bien_tieu_de","chung/tab_ngang","chung/tab_ngang_chon","chung/nut_chinh","chung/nut_khoa","chung/khung_noi_dung"]
const PLATE := Rect2(155,-28,300,56)
var kit = null

func _ready():
	hide()
	color = Color("000000a8")
	add_child(panel)
	panel.size = Vector2(610,430)
	var title := heading
	title.text = "Kiểm tra BOT!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",24)
	help.bbcode_enabled = true
	help.scroll_active = false
	help.text = "[center][color=orange]Nhìn[/color] [color=green]hình[/color] bên dưới và [color=orange]chọn[/color] [color=green]đáp án[/color] phù hợp, sau đó ấn [color=orange]Xác nhận[/color].\n[color=yellow]Trả lời sai[/color] sẽ ngay lập tức bị tống vào [color=green]nhà lao[/color].[/center]"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var scroll := ScrollContainer.new()
	scroll.add_child(choices)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	submit.text = "Xác nhận"
	submit.pressed.connect(confirm)
	for row in [[title,0,15,610,38],[time_left,521,15,80,38],[help,0,60,610,60],
			[picture,65,126,480,136],[scroll,25,280,560,65],[submit,205,354,200,55]]:
		panel.add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.dialog(panel,0.4,PLATE)
	kit.write(heading,Kit.TITLE,30,Kit.CREAM)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kit.place(heading,PLATE)
	kit.write(time_left,Kit.TEXT,24,Kit.ACCENT)
	kit.write(help,Kit.TEXT,21)
	help.add_theme_constant_override("line_separation",-4)
	help.text = Kit.on_paper(help.text)
	var mat:Panel = kit.panel("chung/khung_noi_dung",picture.get_rect().grow(8))
	panel.add_child(mat)
	panel.move_child(mat,picture.get_index())
	kit.button(submit,"chung/nut_chinh",26)

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func dismiss():
	hide()
	remaining = 0
	submit.disabled = true
	time_left.text = ""
	picture.texture = null
	options = []
	selected = -1
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()

func present(data:Dictionary):
	dismiss()
	var image := Image.new()
	var raw:PackedByteArray = data[1]
	if raw.is_empty():
		return
	var status := image.load_jpg_from_buffer(raw) if raw[0]==255 else image.load_png_from_buffer(raw)
	if status!=OK:
		return
	picture.texture = ImageTexture.create_from_image(image)
	var group := ButtonGroup.new()
	options = data[2]
	for i in options.size():
		var button := Button.new()
		button.text = options[i]
		button.button_group = group
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(126,50)
		button.pressed.connect(choose.bind(i))
		if kit:
			kit.tab(button,24)
		choices.add_child(button)
	remaining = SECONDS
	time_left.text = clock(remaining)
	show()
	if OS.is_debug_build():
		print("CHALLENGE_OPEN")

func choose(index:int):
	if visible and index>=0 and index<options.size():
		selected = index
		submit.disabled = false

func confirm():
	if visible and selected>=0:
		events.append({"op":"challenge","answer":options[selected]})
		dismiss()

func _process(dt:float):
	if not visible:
		return
	remaining -= dt
	if remaining<=0:
		dismiss()
	else:
		if selected<0 and not options.is_empty():
			choices.get_child(0).button_pressed = true
			choose(0)
		time_left.text = clock(remaining)

static func clock(left:float) -> String:
	return "0:%02d"%maxi(0,ceili(left)-1)
