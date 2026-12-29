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
var avoid := []                                               # những chỗ bảng không được che: khung mục tiêu, cửa sổ đang mở, nút chức năng
var slim := false                                             # không còn chỗ trống đủ cao: mỗi lúc chỉ hiện một câu, trên một dòng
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

# Bảng nằm ở chỗ trống. Chỗ trống không đủ cao cho mọi câu thì dùng dạng gọn, hiện lần lượt từng câu.
func arrange():
	var standing:bool = board.visible and board.position.y<size.y/2
	board.visible = not messages.is_empty()
	if messages.is_empty():
		slim = false
		return
	for thin in [false,true]:
		slim = thin
		wrap_lines(size.x if slim else 0.0)
		if place(standing):
			return
	if place_beside():
		return
	wrap_lines(size.x)
	board.position.x = (size.x-board.size.x)/2
	# Không còn chỗ trống nào: nằm sát mép trên hoặc mép dưới, bên nào che ít hơn.
	var edges := [size.y-board.size.y,0.0].map(func(y): return Rect2(Vector2(board.position.x,y),board.size))
	var hidden := edges.map(func(rect): return blocked().reduce(func(sum,area): return sum+area.intersection(rect).get_area(),0.0))
	board.position = edges[0 if hidden[0]<=hidden[1] else 1].position

# Bảng ôm vừa các dòng. Dòng cũ mờ riêng, dòng cuối cùng thì cả bảng mờ theo.
# Dạng gọn được rộng tới room, câu dài hơn thì xuống dòng.
func wrap_lines(room:float):
	var shown := messages.slice(0,1) if slim else messages
	var tall := 0.0
	var wide := 0.0
	for entry in messages:
		entry.node.visible = entry in shown
	var edge := Vector2.ZERO
	var below := 0.0
	if kit:
		var ratio:float = board.get_theme_stylebox("panel").ratio
		var line:float = ratio*board.get_theme_stylebox("panel").picture.get_height()
		edge = Vector2(TOAST_ENDS*ratio+POINTS*tip_scale*kit.TAIL,TOAST_LINING[0]*line)
		below = TOAST_LINING[1]*line
	var limit := room-2*edge.x if slim else WIDTH*tip_scale
	for entry in shown:
		if not is_equal_approx(entry.node.size.x,limit):
			entry.node.size = Vector2(limit,0)
			entry.node.size.y = entry.node.get_content_height()
		tall += entry.node.size.y
		wide = maxf(wide,entry.node.get_content_width())
	board.size = Vector2(wide+2*edge.x,tall+edge.y+below)
	var brightest:float = shown.map(func(entry): return opacity(entry)).max()
	board.modulate.a = brightest
	var y := edge.y
	for entry in shown:
		entry.node.modulate.a = opacity(entry)/maxf(brightest,0.001)
		entry.node.position = Vector2((board.size.x-entry.node.size.x)/2,y)
		y += entry.node.size.y

func blocked() -> Array:
	return avoid+([marquee.get_rect()] if marquee.visible else [])

# Ưu tiên sát mép trên màn hình, rồi ngay dưới hoặc ngay trên một chỗ phải tránh. Đứng yên tới khi lại vướng.
func place(standing:bool) -> bool:
	var areas := blocked()
	var free := areas.map(func(area): return area.end.y+GAP)+areas.map(func(area): return area.position.y-GAP-board.size.y)
	free.sort()
	var edges := [0.0,size.y-board.size.y] if slim else []
	for y in ([board.position.y] if standing else [])+[GAP]+free+edges:
		board.position = Vector2((size.x-board.size.x)/2,y)
		if y>=0 and board.get_rect().end.y<=size.y and not areas.any(func(area): return area.intersects(board.get_rect())):
			return true
	return false

# Cửa sổ cao kín màn hình: nằm ở góc dưới bên trái cửa sổ, bên trái hẹp quá thì sang bên phải.
func place_beside() -> bool:
	var band := Rect2(0,size.y-board.size.y*2,size.x,board.size.y*2)
	var areas := blocked().filter(func(area): return area.intersects(band))
	var left:float = areas.map(func(area): return area.position.x).min()-GAP
	var right:float = areas.map(func(area): return area.end.x).max()+GAP
	for side in [[0.0,left],[right,size.x]]:
		var room:float = side[1]-side[0]
		if room<WIDTH*tip_scale*0.6:
			continue
		wrap_lines(room)
		board.position = Vector2(side[0]+(room-board.size.x)/2,size.y-GAP-board.size.y)
		if not blocked().any(func(area): return area.intersects(board.get_rect())):
			return true
	return false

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
	slim = false
	waiting.clear()
	marquee.hide()
	caption.text = ""
	gap = 0
	set_process(false)

func _process(dt:float):
	# Dạng gọn: câu chưa tới lượt thì chưa tính giờ.
	for entry in messages.slice(0,1) if slim else messages:
		entry.age += dt
	while messages and messages[0].age>=(LINGER if slim and messages.size()>1 else HOLD+FADE):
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
