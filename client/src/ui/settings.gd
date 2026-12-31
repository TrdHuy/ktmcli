extends Control

signal felt(vibration,calm)

const Markup = preload("markup.gd")
const Fit = preload("fit_text.gd")
const BuildName = preload("build_name.gd")
const TITLES := ["Nhạc nền:","Âm hiệu:","Tầm nhìn","Ẩn tên đối tượng khác","Ẩn thanh máu đối tượng khác",
	"Ẩn nhân vật","Ẩn người chơi khác","Ẩn quái và NPC","Ẩn hiệu ứng xuất chiêu","Ẩn hiệu ứng nổ","Ẩn hiệu ứng đạn",
	"Ẩn hiệu ứng Buff","Ẩn hiệu ứng đổ bóng","Ẩn hiệu ứng cường hóa vũ khí","Chất lượng hiệu ứng:"]
const QUALITY := ["Vô hiệu hóa","Trung bình","Vừa","Cao"]
# Display order differs from the two serialized effect flags.
const OPTIONS := [3,4,5,6,7,8,9,11,10,12,13]
const FRAME := Vector2(1588,999)
const CANVAS := Vector2(2230,1080)
# Ba cột tùy chọn nằm trọn giữa chữ đầu mục và cuối đường kẻ, không phải vuốt.
const OPTION_AREA := Rect2(117,486,1363,362)
const OPTION_ROWS := 4
const CAPTION_AT := 84
const COLUMN_GAP := 24
# Hai cài đặt chỉ nhớ trên máy này: có hiệu lực ngay khi bấm, không chờ nút Lưu, không nằm trong 15 số gửi server (KiemTheMobile#416).
const FEEL := {"vibration":["Rung",182],"calm":["Giảm chuyển động",258]}
var events := []
var launch := Button.new()
var panel := Panel.new()
var leave := Button.new()
var outfit := Button.new()
var plates := Button.new()                                   # nhãn trên đầu kiểu mới, bật sẵn; người thử tắt để so với nhãn cũ (KiemTheMobile#335)
var save := Button.new()
var close := Button.new()
var quit_game := Button.new()
var guide := Button.new()                                    # bỏ qua hoặc bật lại hướng dẫn người mới (KiemTheMobile#437)
var guide_words:Label
var guide_off := true
var controls := []
var feels := {}
var readouts := {}
var decorations := []
var sheet:Texture2D
var tip := RichTextLabel.new()
var build:Label                                              # số bản, ở ô trống cuối lưới tùy chọn
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const ART := ["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_chinh","chung/nut_phu",
	"chung/nut_khoa","chung/dau_muc","chung/duong_ke","chung/nhac","chung/loa","chung/truot_nen","chung/truot_ruot","chung/truot_num",
	"chung/o_tick","chung/o_tick_co","hoat-dong/thoat_game"]
const GUIDE_ART := ["huong-dan/hd_tay"]
const HEADINGS := {"Âm thanh":128,"Tầm nhìn":334,"Hiển thị":457}
var kit = null

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	add_child(launch)
	launch.position = Vector2(540,130)
	launch.size = Vector2(126,45)
	launch.text = "Cài đặt"
	launch.pressed.connect(func(): events.append({"op":"settings"}))
	add_child(panel)
	panel.hide()
	panel.size = FRAME
	image(Rect2(Vector2.ZERO,FRAME),Rect2(0,0,1588,999))
	for title in HEADINGS:
		var y:int = HEADINGS[title]
		image(Rect2(73,y-13,25,25),Rect2(165,1034,25,25))
		label(panel,title,Rect2(117,y-29,190,58),36)
		image(Rect2(312,y,1168,4),Rect2(110,1034,49,4))
	image(Rect2(314,160,42,45),Rect2(200,1034,42,45))
	image(Rect2(310,238,48,39),Rect2(250,1034,48,39))
	controls.resize(TITLES.size())
	for i in [0,1,2,14]:
		add_slider(i)
	for name in FEEL:
		var row:Array = FEEL[name]
		feels[name] = tick(panel,Rect2(1090,row[1]-35,390,70),row[0])
		feels[name].toggled.connect(func(_on): change_feel())
	add_options()
	build = label(panel,BuildName.text(),Rect2(1040,800,440,44),24)
	build.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tip.bbcode_enabled = true
	tip.scroll_active = false
	tip.mouse_filter = MOUSE_FILTER_IGNORE
	tip.position = Vector2(82,907)
	tip.size = Vector2(1184,78)
	Markup.resize(tip,22)
	tip.text = "[color=yellow][u]Khuyến nghị:[/u][/color] Vì lý do [color=#1af4ff]hiệu năng[/color], với thiết bị [color=green]Android[/color] tầm trung, nên chọn mức thiết lập [color=orange]Trung bình[/color], trong khi với thiết bị [color=green]iOS[/color] có thể chọn mức thiết lập [color=orange]Chất lượng cao[/color] để nâng cao trải nghiệm."
	panel.add_child(tip)
	make_button(close,Rect2(1464,0,124,109),"Đóng")
	make_button(save,Rect2(1286,883,250,70),"Lưu")
	make_button(quit_game,Rect2(1489,247,198,192),"Thoát\nGame")
	close.pressed.connect(finish.bind(false))
	save.pressed.connect(finish.bind(true))
	quit_game.pressed.connect(func(): events.append({"op":"confirm_quit"}))
	make_button(guide,Rect2(1489,470,198,192),"")
	guide.hide()
	guide.pressed.connect(func():
		finish(false)
		events.append({"op":"guide_restart" if guide_off else "guide_skip"}))
	# QA shortcuts sit outside the game frame. See qa_shortcuts().
	make_button(leave,Rect2(-278,700,242,76),"Thoát QA")
	make_button(outfit,Rect2(-278,790,242,76),"Trang phục")
	make_button(plates,Rect2(-278,610,242,76),"")
	plates.toggle_mode = true
	plates.button_pressed = true
	plates.clip_text = true                                 # chữ đổi theo trạng thái, nút giữ nguyên cỡ
	note_plates("chờ")
	leave.pressed.connect(request.bind("leave"))
	outfit.pressed.connect(request.bind("outfit"))

# Players use release builds. Testers keep both shortcuts in a debug build or in an
# export whose preset adds the qa_shortcuts feature.
static func qa_shortcuts(debug:=OS.is_debug_build(),tagged:=OS.has_feature("qa_shortcuts")) -> bool:
	return debug or tagged

func show_shortcuts(signed_in:bool,ready_to_play:bool,allowed:=qa_shortcuts()):
	leave.visible = allowed and signed_in
	outfit.visible = allowed and ready_to_play
	plates.visible = outfit.visible

# Chỉ nhớ trong lần chạy này, không nằm trong 15 số thiết lập gửi server.
func note_plates(text:String):
	plates.text = "Nhãn mới: "+text
	plates.tooltip_text = plates.text

func make_button(button:Button,area:Rect2,caption:String):
	panel.add_child(button)
	button.focus_mode = FOCUS_NONE
	button.position = area.position
	button.size = area.size
	button.text = caption
	button.tooltip_text = caption
	button.add_theme_font_size_override("font_size",32)

func image(area:Rect2,region:Rect2):
	var node := TextureRect.new()
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.position = area.position
	node.size = area.size
	panel.add_child(node)
	decorations.append([node,region])

func label(container:Control,caption:String,area:Rect2,font_size:=30) -> Label:
	var node := Label.new()
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_constant_override("outline_size",3)
	node.text = caption
	node.position = area.position
	node.size = area.size
	container.add_child(node)
	return node

func add_slider(index:int):
	var y:int = {0:182,1:258,2:389,14:880}[index]
	var area := Rect2(382,y-26,560,52)
	if index==2:
		area = Rect2(173,y-26,1133,52)
	elif index==14:
		area = Rect2(404,y-26,405,52)
	if index!=2:
		label(panel,TITLES[index],Rect2(82 if index==14 else 163,y-24,317,48))
	var value := label(panel,"",Rect2({2:1324,14:839}.get(index,960),y-24,120 if index<2 else 290,48))
	var slider := HSlider.new()
	panel.add_child(slider)
	slider.position = area.position
	slider.size = area.size
	slider.min_value = 150 if index==2 else 0
	slider.max_value = 450 if index==2 else (3 if index==14 else 1)
	slider.step = 0 if index<2 else 1
	slider.value_changed.connect(update_text.bind(index))
	readouts[index] = value
	controls[index] = slider

func add_options():
	var contents := Control.new()
	contents.mouse_filter = MOUSE_FILTER_IGNORE
	contents.position = OPTION_AREA.position
	contents.size = OPTION_AREA.size
	panel.add_child(contents)
	# Cỡ chữ lớn nhất, chung cho mọi ô, mà ba cột vẫn vừa khung.
	var font := get_theme_font("font","Label")
	var font_size := 30
	var columns := option_columns(font,font_size)
	while font_size>22 and spare(columns)<COLUMN_GAP:
		font_size -= 1
		columns = option_columns(font,font_size)
	var gap := spare(columns)
	var x := 0.0
	for cell in OPTIONS.size():
		var index:int = OPTIONS[cell]
		var column := floori(cell/float(OPTION_ROWS))
		if cell and cell%OPTION_ROWS==0:
			x += columns[column-1]+gap
		controls[index] = tick(contents,Rect2(x,(cell%OPTION_ROWS)*95,columns[column],70),TITLES[index],font_size)

func tick(container:Control,area:Rect2,caption:String,font_size:=30) -> CheckBox:
	var box := CheckBox.new()
	container.add_child(box)
	box.position = area.position
	box.size = area.size
	box.accessibility_name = caption
	box.focus_mode = FOCUS_NONE
	for style_name in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		box.add_theme_stylebox_override(style_name,StyleBoxEmpty.new())
	label(box,caption,Rect2(CAPTION_AT,0,area.size.x-CAPTION_AT,area.size.y),font_size)
	return box

func ticks() -> Array:
	return OPTIONS.map(func(index): return controls[index])+feels.values()

func feel(vibration:bool,calm:bool):
	feels.vibration.set_pressed_no_signal(vibration)
	feels.calm.set_pressed_no_signal(calm)

func change_feel():
	var data := {"vibration":feels.vibration.button_pressed,"calm":feels.calm.button_pressed}
	events.append({"op":"save_feel"}.merged(data))
	felt.emit(data.vibration,data.calm)

# Bề rộng từng cột: ô chọn cộng tên dài nhất của cột.
func option_columns(font:Font,font_size:int) -> Array:
	var widths := []
	for cell in OPTIONS.size():
		if cell%OPTION_ROWS==0:
			widths.append(0.0)
		var span := font.get_string_size(TITLES[OPTIONS[cell]],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
		widths[-1] = maxf(widths[-1],CAPTION_AT+ceilf(span))
	return widths

# Khoảng trống giữa hai cột khi các cột trải hết khung.
func spare(columns:Array) -> float:
	return floorf((OPTION_AREA.size.x-columns.reduce(func(sum,width): return sum+width,0.0))/(columns.size()-1))

func region(rect:Rect2) -> AtlasTexture:
	var result := AtlasTexture.new()
	result.atlas = sheet
	result.region = rect
	result.filter_clip = true
	return result

func style(rect:Rect2) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = region(rect)
	return box

func artwork(texture:Texture2D):
	if kit or not texture or texture==sheet or texture.get_size()!=Vector2(1588,1080):
		return
	sheet = texture
	for icon in decorations:
		icon[0].texture = region(icon[1])
	for box in ticks():
		box.add_theme_icon_override("checked",region(Rect2(1330,1000,70,70)))
		box.add_theme_icon_override("unchecked",region(Rect2(1250,1000,70,70)))
	for index in readouts:
		var slider:HSlider = controls[index]
		var track := style(Rect2(0,1000,912,32))
		track.texture_margin_top = 16
		track.texture_margin_bottom = 16
		slider.add_theme_stylebox_override("slider",track)
		for suffix in ["","_highlight"]:
			slider.add_theme_icon_override("grabber"+suffix,region(Rect2(60,1034,45,45)))
			slider.add_theme_stylebox_override("grabber_area"+suffix,style(Rect2(0,1034,49,24)))
	for key in [save,close,quit_game]:
		var rect := Rect2(920,1000,250,70) if key==save else (Rect2(1180,1000,64,64) if key==close else Rect2(1410,1000,49,60))
		if key!=quit_game:
			key.text = ""
		for state in ["normal","hover","pressed","hover_pressed"]:
			key.add_theme_stylebox_override(state,style(rect))

# Thay hình và font, không đổi chỗ hay cỡ của nút và ô. Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	for icon in decorations:
		icon[0].hide()
	for title in HEADINGS:
		var y:int = HEADINGS[title]
		var stroke:Panel = kit.panel("chung/dau_muc",Rect2(62,y-30,420,60))
		panel.add_child(stroke)
		panel.move_child(stroke,0)
		kit.rule(panel,Rect2(440,y-8,1040,20))
	panel.add_child(kit.picture("chung/nhac",Rect2(310,158,50,50)))
	panel.add_child(kit.picture("chung/loa",Rect2(310,233,50,50)))
	for line in panel.get_children():
		if line is Label:
			line.add_theme_constant_override("outline_size",0)
			if HEADINGS.has(line.text):
				kit.write(line,kit.TITLE,36,kit.CREAM)
				line.position.y -= 6
			else:
				kit.write(line,kit.TEXT,26 if line==build else 34)
	for index in readouts:
		var slider:HSlider = controls[index]
		slider.add_theme_stylebox_override("slider",bar("chung/truot_nen",38))
		for suffix in ["","_highlight"]:
			slider.add_theme_icon_override("grabber"+suffix,kit.icon("chung/truot_num",54))
			slider.add_theme_stylebox_override("grabber_area"+suffix,bar("chung/truot_ruot",20))
	# Cỡ chữ lớn nhất, chung cho mọi ô, mà tên dài nhất của cột vẫn nằm trên một dòng.
	var boxes := ticks()
	var points:int = boxes.reduce(func(least,box): return mini(least,
		Fit.points(kit.font(kit.TEXT),box.accessibility_name,Vector2(box.size.x-CAPTION_AT,INF),36,22,false)),36)
	for box in boxes:
		kit.choice(box,points,64,kit.INK,["chung/o_tick","chung/o_tick_co"])
		kit.write(box.get_child(0),kit.TEXT,points)
		box.get_child(0).add_theme_constant_override("outline_size",0)
	kit.write(tip,kit.TEXT,25)
	tip.text = kit.on_paper(tip.text)
	kit.button(save,"chung/nut_chinh",32)
	save.text = "Lưu thiết lập"
	kit.symbol(close,"chung/nut_dong",76)
	kit.symbol(quit_game,"hoat-dong/thoat_game",112)
	quit_game.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	var words := label(quit_game,"Thoát Game",Rect2(0,136,198,50))
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kit.caption(words,34,kit.CREAM,kit.TITLE)
	if kit.ready(GUIDE_ART):
		kit.symbol(guide,GUIDE_ART[0],104)
		guide.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		guide_words = label(guide,"",Rect2(-20,118,238,80))
		guide_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kit.caption(guide_words,30,kit.CREAM,kit.TITLE)
	for button in [leave,outfit,plates]:
		kit.button(button,"chung/nut_phu",32,kit.INK)
	kit.backdrop(panel,"Thiết Lập Hệ Thống",Rect2(0,0,1588,1026),560.0)

# Gói chưa có hình hướng dẫn thì cũng chưa có kịch bản, không hiện nút.
func note_guide(off:bool,available:bool):
	guide.visible = available and guide_words!=null
	if guide_words and (guide_off!=off or not guide_words.text):
		guide_off = off
		guide_words.text = "Bật lại\nhướng dẫn" if off else "Bỏ qua\nhướng dẫn"

# Khung hoặc ruột của thanh trượt, thick là bề dày hiện.
func bar(key:String,thick:float) -> StyleBox:
	var result:StyleBox = kit.box(key,thick/kit.image(key).get_height())
	result.set_content_margin_all(thick/2)
	return result

func percent(amount:float) -> int:
	# Match the two single-precision operations before the integer cast.
	return int(PackedFloat32Array([PackedFloat32Array([amount])[0]*100.0])[0])

func update_text(amount:float,index:int):
	var text := str(int(amount))
	if index<2:
		text = "%d%%"%percent(amount)
	elif index==14:
		text = QUALITY[int(amount)]
	readouts[index].text = text

func layout(view:Vector2):
	size = view
	var factor := minf(view.x/CANVAS.x,view.y/CANVAS.y)
	panel.scale = Vector2.ONE*factor
	panel.position = (view-FRAME*factor)/2

func open(values:Array):
	if panel.visible:
		return
	for i in controls.size():
		if i in OPTIONS:
			controls[i].button_pressed = values[i]==1
		else:
			controls[i].value = values[i]/100.0 if i<2 else values[i]
			update_text(controls[i].value,i)
	panel.show()

func request(op:String):
	events.append({"op":op})
	panel.hide()

func finish(commit:bool):
	if not panel.visible:
		return
	if commit:
		var values := []
		for i in controls.size():
			if i in OPTIONS:
				values.append(int(controls[i].button_pressed))
			else:
				values.append(percent(controls[i].value) if i<2 else int(controls[i].value))
		events.append({"op":"save_settings","values":values})
	panel.hide()
