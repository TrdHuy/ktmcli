extends ColorRect

const Markup = preload("markup.gd")
const Countdown = preload("countdown.gd")

# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const CHOICES := ["hoat-dong/ve_thanh","hoat-dong/hoi_sinh","hoat-dong/thuoc_hoi_sinh"]
const ART := CHOICES+["chung/khung_hop_thoai","chung/bien_tieu_de","chung/khung_sang","chung/cuon_nen","chung/cuon_num","hoat-dong/trong_thuong"]
const PLATE := Rect2(175,-34,300,52)
var kit = null
var panel := Panel.new()
var notice := RichTextLabel.new()
var clock := Label.new()
var buttons := []
var events := []
var last_second := -1
var elapsed := 0.0
var expired := false

func _ready():
	hide()
	color = Color("0a0c1180")
	add_child(panel)
	panel.size = Vector2(650,310)
	panel.add_child(notice)
	notice.bbcode_enabled = true
	notice.position = Vector2(30,24)
	notice.size = Vector2(590,115)
	notice.add_theme_font_size_override("normal_font_size",22)
	panel.add_child(clock)
	clock.position = Vector2(0,150)
	clock.size = Vector2(650,50)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.add_theme_font_size_override("font_size",25)
	for i in 3:
		var choice := Button.new()
		choice.text = ["Về thành","Hồi sinh tại chỗ","Dùng thuốc hồi sinh"][i]
		choice.position = Vector2(19+i*207,222)
		choice.size = Vector2(198,60)
		choice.pressed.connect(choose.bind(i+1))
		panel.add_child(choice)
		buttons.append(choice)

# Thay hình và font, thêm tiêu đề. Ba nút giữ nguyên chỗ và cỡ, hình nhỏ nằm trong nút.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var title := Label.new()
	title.text = "Trọng Thương"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(kit.place(title,PLATE))
	kit.headline(kit.dialog(panel,0.37,PLATE),title,PLATE.size.x,30)
	panel.add_child(kit.picture("hoat-dong/trong_thuong",Rect2(104,140,60,72)))
	kit.write(notice,kit.TEXT,26)
	notice.add_theme_constant_override("line_separation",-4)
	kit.scrollbar(notice.get_v_scroll_bar())
	kit.write(clock,kit.TEXT,29)
	for i in buttons.size():
		var choice:Button = buttons[i]
		kit.button(choice,"chung/khung_sang",21,kit.INK)
		for state in kit.STATES+["disabled"]:
			var ground = kit.box("chung/khung_sang",0.3)
			ground.set_content_margin_all(2)
			ground.content_margin_left = 8
			ground.content_margin_right = 8
			choice.add_theme_stylebox_override(state,ground)
		choice.icon = kit.image(CHOICES[i])
		choice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		choice.clip_text = true                                  # hai dòng chữ không đẩy nút cao thêm
		choice.add_theme_constant_override("icon_max_width",roundi(48*minf(1,choice.icon.get_size().aspect())))
		choice.add_theme_constant_override("line_spacing",-6)
		choice.add_theme_color_override("font_disabled_color",Color(kit.INK,0.45))
		choice.add_theme_color_override("icon_disabled_color",Color(1,1,1,0.4))

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

# The life update can arrive before the server identifies the attacker.
# Keep the same countdown when that message subsequently updates this prompt.
func sync_health(alive:bool,maps:Dictionary,map_id:int,point:Vector2) -> bool:
	if alive:
		if visible:
			update_prompt({"close":true})
		return false
	if visible or not maps.has(str(map_id)):
		return false
	var cell := Vector2i(point/20.0)
	var location := "Địa điểm trọng thương: <color=green>%s</color>, vị trí <color=#42efff>(%d, %d)</color>." % [maps[str(map_id)].Name,cell.x,cell.y]
	update_prompt({"message":location+"\nĐối tượng đả thương: <color=yellow>Chưa rõ</color>.","allowed":false})
	return true

func update_prompt(change:Dictionary):
	if change.is_empty():
		return
	if change.has("close"):
		if visible and OS.is_debug_build():
			print("REVIVAL_CLOSED")
		hide()
		events.clear()
		return
	if not visible:
		elapsed = 0
		expired = false
		show()
	var message := RegEx.create_from_string("</?(?:size|b|i)(?:=[^>]+)?>").sub(change.message,"",true)
	var words := Markup.colors(message)
	notice.text = kit.on_paper(words) if kit else words
	buttons[1].disabled = not change.allowed
	_process(0)
	if OS.is_debug_build():
		print("REVIVAL_OPEN ",change.allowed)

func choose(method:int):
	if visible and method in [1,2,3] and not buttons[method-1].disabled:
		events.append({"op":"revive","method":method})

func _process(dt:float):
	if not visible or expired:
		return
	elapsed += dt
	var left := maxi(0,300-floori(elapsed))
	if left!=last_second:
		last_second = left
		clock.text = "Tự động về thành sau %s"%Countdown.display(left)
	if elapsed>=301:
		expired = true
		choose(1)
