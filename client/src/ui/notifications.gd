extends Control

const CAPACITY := 3                                           # số câu cùng nằm trong bảng
const LINGER := 1.5                                           # bảng đầy mà còn câu chờ thì câu cũ nhất cũng ở lại bấy nhiêu giây
const WIDTH := 700.0                                          # câu dài hơn thì xuống dòng, để bảng lọt giữa thanh máu và hàng nút chức năng
const GAP := 8.0
const HOLD := 5.0
const FADE := 2.0
const SPEED := 200.0
const PAUSE := 2.0
const BACKLOG := 3                                            # số tin giữ lại lúc dải phải chờ, tin cũ hơn thì bỏ
const Markup = preload("markup.gd")
# Hình của bộ Thủy Mặc cần cho dòng báo và dải chạy ngang, xem kit.gd.
const ART := ["chung/toast","chung/marquee"]
const TOAST_LINING := [0.04,0.13]                             # phần trên và dưới lòng dải mực dành cho viền vàng, so với chiều cao dải
const TOAST_ENDS := 240.0                                     # đầu bút lông và mây ở mỗi đầu hình, chữ không đè lên
const TOAST_CUT := [20,73]                                    # bảng nhiều dòng chỉ kéo cao đoạn giữa hai mức này của hình, đám mây giữ nguyên
const POINTS := 34
var kit = null
var board := Panel.new()                                      # một bảng cho mọi câu, mỗi câu một dòng
var messages := []
var pending := []                                             # câu tới khi bảng đầy, chờ tới lượt
var avoid := []                                               # những chỗ bảng không được che: khung mục tiêu, tiêu đề cửa sổ, nút chức năng
var tip_scale := 1.0
var waiting := []
var marquee := TextureRect.new()
var window := Control.new()
var caption := RichTextLabel.new()
var distance := 0.0
var gap := 0.0
var held := false                                             # đang mở bảng, dải chạy ngang chờ để không che

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	board.mouse_filter = MOUSE_FILTER_IGNORE
	board.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	board.hide()
	add_child(board)
	marquee.mouse_filter = MOUSE_FILTER_IGNORE
	marquee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	marquee.size = Vector2(1175,84)
	marquee.hide()
	add_child(marquee)
	window.mouse_filter = MOUSE_FILTER_IGNORE
	window.clip_contents = true
	window.size = Vector2(1100.1202,100)
	window.position = (marquee.size-window.size)/2
	marquee.add_child(window)
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	caption.bbcode_enabled = true
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.scroll_active = false
	caption.fit_content = true
	Markup.resize(caption,36)
	caption.add_theme_color_override("default_color",Color.WHITE)
	window.add_child(caption)
	set_process(false)

# Dải chạy ngang rộng thêm hai đầu mây, khoảng chữ chạy giữ nguyên.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	marquee.texture = null
	var band:Panel = kit.panel("chung/marquee",Rect2(-75,8,1325,68))
	marquee.add_child(band)
	marquee.move_child(band,0)
	kit.write(caption,kit.TEXT,42,kit.CREAM)
	var ground = kit.box("chung/toast")
	ground.sides = [ground.sides[0],TOAST_CUT[0],ground.sides[2],TOAST_CUT[1]]
	board.add_theme_stylebox_override("panel",ground)
	resize_board()

func layout(view:Vector2):
	size = view
	var factor := minf(view.x/2230,view.y/1080)
	marquee.scale = Vector2.ONE*factor
	marquee.position = Vector2(view.x/2,0)+Vector2(-587.5,216+97.13379/2-42)*factor

	if not is_equal_approx(factor,tip_scale):
		tip_scale = factor
		resize_board()

# Hai đầu và viền của dải mực giữ cỡ của bảng một dòng, thêm dòng thì chỉ phần giữa cao lên.
func resize_board():
	if kit:
		var ground = board.get_theme_stylebox("panel")
		var line:float = kit.font(kit.TEXT).get_height(maxi(1,roundi(POINTS*tip_scale)))/(1-TOAST_LINING[0]-TOAST_LINING[1])
		ground.ratio = line/(ground.picture.get_height()-ground.glow[1]-ground.glow[3])
	for entry in messages:
		resize_tip(entry)

# Mỗi câu dài vừa chữ, quá WIDTH thì xuống dòng.
func resize_tip(entry:Dictionary):
	var node:RichTextLabel = entry.node
	node.text = Markup.colors(entry.text)+(" x%d"%entry.count if entry.count>1 else "")
	if kit:
		kit.write(node,kit.TEXT,maxi(1,roundi(POINTS*tip_scale)),kit.CREAM)
		node.add_theme_constant_override("outline_size",0)
	else:
		Markup.resize(node,maxi(1,roundi(30*tip_scale)))
	node.size = Vector2(WIDTH*tip_scale,0)
	node.size.y = node.get_content_height()

# Câu trùng câu vừa báo thì chỉ tăng số lần. Bảng đầy thì câu mới chờ, không câu nào bị bỏ.
func push(message:String):
	if message.is_empty():
		return
	var same := pending.filter(func(entry): return entry.text==message)
	if same:
		same[0].count += 1
	elif pending.is_empty() and messages and messages[-1].text==message:
		messages[-1].count += 1
		messages[-1].age = 0.0
		resize_tip(messages[-1])
	else:
		pending.append({"text":message,"count":1,"age":0.0})
	admit()
	set_process(true)

func admit():
	while pending and (messages.size()<CAPACITY or messages[0].age>=LINGER):
		if messages.size()>=CAPACITY:
			messages.pop_front().node.free()
		var entry:Dictionary = pending.pop_front()
		var node := RichTextLabel.new()
		node.mouse_filter = MOUSE_FILTER_IGNORE
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		node.scroll_active = false
		node.bbcode_enabled = true
		node.add_theme_color_override("default_color",Color(0.4669811,1,0.980357))
		node.add_theme_constant_override("outline_size",5)
		board.add_child(node)
		entry.node = node
		resize_tip(entry)
		messages.append(entry)

# Bảng ôm vừa các dòng. Dòng cũ mờ riêng, dòng cuối cùng thì cả bảng mờ theo.
func arrange():
	var standing := board.visible
	board.visible = not messages.is_empty()
	if messages.is_empty():
		return
	var tall := 0.0
	var wide := 0.0
	for entry in messages:
		tall += entry.node.size.y
		wide = maxf(wide,entry.node.get_content_width())
	var edge := Vector2.ZERO
	var below := 0.0
	if kit:
		var ratio:float = board.get_theme_stylebox("panel").ratio
		var line:float = ratio*board.get_theme_stylebox("panel").picture.get_height()
		edge = Vector2(TOAST_ENDS*ratio+POINTS*tip_scale*kit.TAIL,TOAST_LINING[0]*line)
		below = TOAST_LINING[1]*line
	board.size = Vector2(wide+2*edge.x,tall+edge.y+below)
	var brightest:float = messages.map(func(entry): return opacity(entry)).max()
	board.modulate.a = brightest
	var y := edge.y
	for entry in messages:
		entry.node.modulate.a = opacity(entry)/maxf(brightest,0.001)
		entry.node.position = Vector2((board.size.x-entry.node.size.x)/2,y)
		y += entry.node.size.y
	place(standing)

# Bảng nằm sát mép trên màn hình. Vướng chỗ không được che thì xuống ngay dưới chỗ đó, và đứng yên tới khi lại vướng.
func place(standing:bool):
	var blocked := avoid+([marquee.get_rect()] if marquee.visible else [])
	var below := blocked.map(func(area): return area.end.y+GAP)
	below.sort()
	for y in ([board.position.y] if standing else [])+[GAP]+below:
		board.position = Vector2((size.x-board.size.x)/2,y)
		if board.get_rect().end.y<=size.y and not blocked.any(func(area): return area.intersects(board.get_rect())):
			return
	board.position.y = GAP

func opacity(entry:Dictionary) -> float:
	return clampf((HOLD+FADE-entry.age)/FADE,0,1)

func broadcast(message:String):
	waiting.append(Markup.colors(message))
	if held:
		trim()
	set_process(true)

func trim():
	waiting = waiting.slice(-BACKLOG)

# Mở bảng thì dải nhường chỗ. Đóng bảng thì tin đang chạy dở chạy lại từ đầu, rồi tới các tin đang chờ.
func hold(on:bool):
	if held==on:
		return
	held = on
	if held:
		if marquee.visible and gap==0 and caption.text:
			waiting.push_front(caption.text)
		trim()
		marquee.hide()
		gap = 0
	set_process(true)

func reset():
	for entry in messages:
		entry.node.free()
	messages.clear()
	pending.clear()
	board.hide()
	waiting.clear()
	marquee.hide()
	caption.text = ""
	gap = 0
	set_process(false)

func _process(dt:float):
	for entry in messages:
		entry.age += dt
	while messages and messages[0].age>=HOLD+FADE:
		messages.pop_front().node.free()
	admit()
	arrange()
	if gap>0:
		gap = maxf(0.0,gap-dt)
		if gap==0:
			marquee.hide()
	if not held and not marquee.visible and not waiting.is_empty():
		caption.text = waiting.pop_front()
		caption.reset_size()
		distance = 1137
		marquee.show()
	if marquee.visible and gap==0:
		distance -= dt*SPEED
		if distance < -caption.get_content_width():
			distance = 1137
			gap = PAUSE
		caption.position = Vector2(distance,(window.size.y-caption.size.y)*0.5)
	set_process(not messages.is_empty() or marquee.visible or not held and not waiting.is_empty())
