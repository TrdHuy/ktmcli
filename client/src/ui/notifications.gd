extends Control

signal appeared(board:Control)                                # bảng vừa hiện, sau khi đã xếp chỗ
signal placing                                                # view khai lại avoid, spare, faint, bed nếu có gì đổi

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
const TIGHT := 0.5                                            # bảng thu hẹp thì hai đầu hình nhỏ lại bấy nhiêu, nhường bề ngang cho chữ
const NARROW := 0.6                                           # bảng thu hẹp nhất, so với WIDTH
# Câu đếm ngược: số giây đứng sau "chờ", "sau", "còn", hoặc trước "nữa", "sau mới".
static var countdown := RegEx.create_from_string("(?<=\\d) giây (nữa|sau mới)|(chờ|sau|còn)\\D{0,20}(\\d+ phút )?\\d+ giây")
static var seconds := RegEx.create_from_string("(\\d+ phút )?\\d+ giây")
var kit = null
var board := Panel.new()                                      # một bảng cho mọi câu, mỗi câu một dòng
var messages := []
var pending := []                                             # câu tới khi bảng đầy, chờ tới lượt
var avoid := []                                               # những chỗ bảng không được che: nhân vật mình, khung mục tiêu, cửa sổ đang mở, nút chức năng
var spare := []                                               # các mảnh khác của màn chính, chỉ che khi không còn chỗ nào
var faint := []                                               # dòng "Tự động đánh", "Tự tìm đường": hết chỗ thì che dòng này trước
var bed := Rect2()                                            # khung chat nhỏ. Đỉnh màn không đủ chỗ thì bảng nằm ngay trên khung này
var ends := 1.0                                               # hai đầu hình đang thu còn bấy nhiêu, xem TIGHT
var drawn := []                                               # chữ và chỗ phải tránh của lần xếp trước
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
	fit_ends()
	for entry in messages:
		resize_tip(entry)

func fit_ends():
	if kit:
		var ground = board.get_theme_stylebox("panel")
		var line:float = kit.font(kit.TEXT).get_height(maxi(1,roundi(POINTS*tip_scale)))/(1-TOAST_LINING[0]-TOAST_LINING[1])
		ground.ratio = ends*line/(ground.picture.get_height()-ground.glow[1]-ground.glow[3])
		board.queue_redraw()

# Mỗi câu dài vừa chữ, quá WIDTH thì xuống dòng. Dòng vừa đo lại chưa khớp với bảng đang đứng, nên lần tới arrange() phải xếp lại
# dù chữ vẫn thế: bấm nhiều lần trong cùng một giây thì câu đếm ngược tới lại y nguyên (KiemTheMobile#405).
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
	drawn = []

# Câu đếm ngược bỏ số giây đi thì còn lại phần này. Câu khác thì rỗng.
static func stem(message:String) -> String:
	return seconds.sub(message,"…",true) if countdown.search(message) else ""

# Câu trùng câu vừa báo thì chỉ tăng số lần, câu đếm ngược thì chỉ đổi số giây ngay trên dòng cũ. Bảng đầy thì câu mới chờ, không câu nào bị bỏ.
func push(message:String):
	if message.is_empty():
		return
	var same := pending.filter(func(entry): return entry.text==message)
	var clock := stem(message)
	var ticking := (messages+pending).filter(func(entry): return clock and stem(entry.text)==clock)
	if ticking:
		ticking[0].text = message
		ticking[0].age = 0.0
		if ticking[0].has("node"):
			resize_tip(ticking[0])
	elif same:
		same[0].count += 1
	elif pending.is_empty() and messages and messages[-1].text==message:
		messages[-1].count += 1
		messages[-1].age = 0.0
		messages[-1].seen = 0.0
		resize_tip(messages[-1])
	else:
		pending.append({"text":message,"count":1,"age":0.0,"seen":0.0})
	admit()
	set_process(true)

func admit():
	while pending and (messages.size()<CAPACITY or messages[0].seen>=LINGER):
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
	var fresh:bool = not board.visible
	var standing:bool = board.visible and board.position.y<size.y/2
	board.visible = not messages.is_empty()
	if messages.is_empty():
		slim = false
		drawn = []
		return
	placing.emit()
	var said := messages.map(func(entry): return [entry.text,entry.count])
	var areas := blocked()+spare+faint
	var same:bool = drawn.size()==3 and drawn[0]==said and drawn[1]==size
	if not same or drawn[2]!=areas:
		if not (same and standing and is_free(areas)):
			seat(standing)
		drawn = [said,size,areas]
	fade()
	if fresh:
		appeared.emit(board)

# Thử lần lượt: đỉnh màn, ngay trên khung chat, rồi mới tới chỗ trống giữa các cửa sổ (được che các mảnh ở spare).
func seat(standing:bool):
	for areas in [blocked()+spare+faint,blocked()+spare]:
		for thin in [false,true]:
			slim = thin
			if settle(areas,false) or bed.has_area() and settle(areas,true):
				return
	for thin in [false,true]:
		slim = thin
		wrap_lines(size.x)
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
# Dạng gọn được rộng tới room, dạng thường tới WIDTH; câu dài hơn thì xuống dòng.
func wrap_lines(room:float,tips:=1.0):
	if ends!=tips:
		ends = tips
		fit_ends()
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
		edge = Vector2(TOAST_ENDS*ratio+kit.Fit.overhang(kit.font(kit.TEXT),POINTS*tip_scale),TOAST_LINING[0]*line)
		below = TOAST_LINING[1]*line
	var limit := room-2*edge.x if slim else minf(WIDTH*tip_scale,room-2*edge.x)
	for entry in shown:
		if not is_equal_approx(entry.node.size.x,limit):
			entry.node.size = Vector2(limit,0)
			entry.node.size.y = entry.node.get_content_height()
		tall += entry.node.size.y
		wide = maxf(wide,entry.node.get_content_width())
	board.size = Vector2(wide+2*edge.x,tall+edge.y+below)
	var y := edge.y
	for entry in shown:
		entry.node.position = Vector2((board.size.x-entry.node.size.x)/2,y)
		y += entry.node.size.y

func is_free(areas:Array) -> bool:
	return not areas.any(func(area): return area.intersects(board.get_rect()))

# Sát mép trên, hoặc ngay trên khung chat (low). Hai bên vướng thì thu bề rộng cho vừa khoảng trống ở giữa và xuống dòng.
func settle(areas:Array,low:bool) -> bool:
	var middle := size.x/2
	var room := size.x
	while room>=WIDTH*tip_scale*NARROW:
		wrap_lines(room,1.0 if room==size.x else TIGHT)
		var y:float = bed.position.y-GAP-board.size.y if low else GAP
		if y<0 or y+board.size.y>size.y:
			return false
		var row := Rect2(0,y,size.x,board.size.y)
		var left := 0.0
		var right := size.x
		for area in areas:
			if not area.intersects(row):
				continue
			if area.end.x<middle:
				left = maxf(left,area.end.x+GAP)
			elif area.position.x>middle:
				right = minf(right,area.position.x-GAP)
			else:
				return false
		if board.size.x<=right-left:
			board.position = Vector2(clampf(middle-board.size.x/2,left,right-board.size.x),y)
			return true
		if right-left>=room:
			return false
		room = right-left
	return false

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
		if y>=0 and board.get_rect().end.y<=size.y and is_free(areas):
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
		if room<WIDTH*tip_scale*NARROW:
			continue
		wrap_lines(room)
		board.position = Vector2(side[0]+(room-board.size.x)/2,size.y-GAP-board.size.y)
		if is_free(blocked()):
			return true
	return false

func fade():
	var shown := messages.filter(func(entry): return entry.node.visible)
	var brightest:float = shown.map(func(entry): return opacity(entry)).max()
	board.modulate.a = brightest
	for entry in shown:
		entry.node.modulate.a = opacity(entry)/maxf(brightest,0.001)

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
	drawn = []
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
		entry.seen += dt
	if slim and messages.size()>1 and messages[0].seen>=LINGER:
		messages.pop_front().node.free()
	for entry in messages.filter(func(row): return row.age>=HOLD+FADE):
		entry.node.free()
		messages.erase(entry)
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
