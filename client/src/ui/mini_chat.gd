extends Control

const CAPACITY := 20
const CANVAS := Vector2(2230,1080)
var launcher := Button.new()
var background := TextureRect.new()
var scroll := ScrollContainer.new()
var contents := VBoxContainer.new()
var rows := []
var text := "Trò chuyện"

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(background)
	background.mouse_filter = MOUSE_FILTER_IGNORE
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.size = Vector2(602,132)
	add_child(scroll)
	scroll.size = Vector2(556.5756,114.7872)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.add_child(contents)
	contents.size_flags_horizontal = SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation",5)
	contents.resized.connect(follow)
	visibility_changed.connect(follow)
	add_child(launcher)
	launcher.tooltip_text = text
	launcher.focus_mode = FOCUS_NONE
	launcher.size = Vector2(112,112)
	launcher.expand_icon = true
	launcher.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	launcher.clip_text = true
	artwork({})
	set_process(false)

func artwork(images:Dictionary):
	background.texture = null if paper else images.get("Background_Chat")
	launcher.icon = images.get("Icon_chat")
	launcher.flat = launcher.icon!=null
	launcher.text = "" if launcher.icon else "Chat"
	queue_redraw()

const ART := ["chung/o_nhap_toi"]
var face:Font                                                # font của bộ Thủy Mặc
var paper:Panel
var spare := [0,0,0,0]                                       # hình rộng hơn bảng về bốn phía
var head := 34.0                                             # chừa bên trái
var tail := 34.0                                             # chừa bên phải. Hình riêng có lầu các ở đó, chữ không đè lên

func dress(kit):
	face = kit.font(kit.TEXT)
	# Khung cuộn thấy trọn ba dòng: phần bị cắt ở mép trên chỉ là khoảng trống trên dấu của dòng đầu.
	gap = floori(scroll.size.y/VISIBLE-face.get_height(LETTERS))
	contents.add_theme_constant_override("separation",gap)
	for line in rows:
		letters(line)
	var drawn:bool = kit.ready(["hud/bang_chat"])
	paper = kit.panel("hud/bang_chat" if drawn else "chung/o_nhap_toi",Rect2())
	if drawn:
		head = 48.0
		tail = 190.0
		spare = [16,2,8,10]                                  # mây ở hai góc dưới nằm ngoài vùng chữ
	else:
		spare = [0,4,0,7]                                    # viền rời khỏi dấu của dòng đầu và chân chữ của dòng cuối
		paper.self_modulate.a = 0.9
	add_child(paper)
	move_child(paper,0)

const LETTERS := 30
const VISIBLE := 3                                           # số dòng thấy cùng lúc
var gap := 0

func letters(line:RichTextLabel):
	line.add_theme_font_override("normal_font",face)
	line.add_theme_font_size_override("normal_font_size",LETTERS)
	line.add_theme_constant_override("line_separation",gap)

func _draw():
	if not paper and not background.texture:
		draw_rect(background.get_rect(),Color("101923a8"))

# Giữa nút trò chuyện và hai ô vật phẩm nhanh, trên thanh kinh nghiệm.
const HEIGHT := 134.0
const WIDEST := 830.0
const LEFT := 750.0
const RIGHT := 726.0
func layout(view:Vector2,margin:=0.0):
	var factor := minf(view.x/CANVAS.x,view.y/CANVAS.y)
	scale = Vector2.ONE*factor
	size = view/factor
	var from := LEFT+margin/factor
	var width := minf(WIDEST,size.x-RIGHT-margin/factor-from)
	var frame := Vector2(maxf(from,(size.x-width)/2),size.y-HEIGHT-20)
	background.position = frame
	background.size = Vector2(width,HEIGHT)
	if paper:
		var sheet := Rect2(frame,background.size).grow_individual(spare[0],spare[1],spare[2],spare[3])
		paper.position = sheet.position
		paper.size = sheet.size
	scroll.position = frame+Vector2(head,(HEIGHT-scroll.size.y)/2)
	scroll.size.x = width-head-tail
	launcher.position = Vector2(690+margin/factor,size.y-87)-launcher.size/2

func add_line(label:String):
	if rows.size()>=CAPACITY:
		var first = rows.pop_front()
		contents.remove_child(first)
		first.queue_free()
	var line := preload("rich_text.gd").new()
	line.fit_content = true
	line.scroll_active = false
	line.mouse_filter = MOUSE_FILTER_PASS
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_theme_font_size_override("normal_font_size",30)
	line.add_theme_constant_override("outline_size",3)
	if face:
		letters(line)
	contents.add_child(line)
	rows.append(line)
	text = label
	follow()
	return line

func quest_path(names:PackedStringArray):
	var prefix := "Tự tìm đường: "
	var line = add_line(prefix+" -> ".join(names))
	line.push_color(Color.RED)
	line.add_text(prefix)
	for i in names.size():
		if i:
			line.add_text(" -> ")
		line.push_color(Color.YELLOW)
		line.add_text(names[i])
		line.pop()
	line.pop()

func follow():
	set_process(is_visible_in_tree() and not rows.is_empty())

func _process(_delta:float):
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	set_process(false)

func clear():
	for row in rows:
		contents.remove_child(row)
		row.queue_free()
	rows.clear()
	set_process(false)
	text = launcher.tooltip_text
	scroll.scroll_vertical = 0
