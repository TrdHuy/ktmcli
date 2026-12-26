extends Node
# Phản hồi khi chạm nút, một chỗ cho mọi nút trong `screen` (KiemTheMobile#300). Nút mới không cần khai báo gì.
#
# Chạm xuống: nút thu lại và sáng lên ngay ở khung hình đó, chỗ ngón tay có quầng sáng. Nhả đúng nút: nút bật nhẹ quá cỡ
# rồi về, một vòng sáng lan ra. Kéo ra ngoài hoặc vuốt danh sách: trả về êm, không có vòng sáng.
#
# Chỉ đổi hình vẽ: offset_transform_visual_only không đổi chỗ, cỡ hay vùng chạm, và màu đi thẳng xuống RenderingServer
# nên không đụng `modulate`, `scale` mà từng bảng tự quản. Không giữ sự kiện nào, thao tác chạy như khi không có file này.
# Nút co chừng này điểm ở cạnh dài, để nút nhỏ thấy rõ mà nút dài không xô mạnh.
const SHRINK := 12.0
const LEAST := 0.035
const MOST := 0.14
const LIFT := Color(1.4,1.36,1.22)
const FLASH := Color(1.75,1.65,1.35)
const RELEASE := 0.24
const RING := 0.32
# Lớp trong suốt phủ màn hình để bắt chạm ra ngoài không phải là nút người chơi thấy.
const SHIELD := 0.5

# Một nút đang được vẽ khác đi. `shown` là Control nhìn thấy, có khi là cha của nút.
class Press:
	var button:BaseButton
	var shown:Control
	var scrolls := []
	var start := Vector2.ZERO
	var at := Vector2.ZERO
	var radius := 0.0
	var shrink := 0.0
	var held := true
	var inside := true
	var cancelled := false
	# Nhả bằng một cú bấm thật thì bật quá cỡ, thôi giữa chừng thì chỉ về chỗ cũ.
	var popping := false
	var age := 0.0
	# Khung vừa chạm hoặc vừa nhả vẽ nguyên điểm đầu, kể cả khi khung đó đến muộn.
	var fresh := true

var screen:Control
var presses := {}
var leaving := []
var rings := []
var sparks := preload("press_sparks.gd").new()

func _ready():
	add_child(sparks)
	set_process(false)

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			press(event.index,event.position)
		else:
			release(event.index,event.position,event.canceled)
	elif event is InputEventScreenDrag:
		drag(event.index,event.position)

func _notification(what:int):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_EXIT_TREE:
		reset()

func press(finger:int,point:Vector2):
	release(finger,point,true)
	var path := trail(screen,point)
	if path.is_empty() or path.back().disabled:
		return
	var button:BaseButton = path.back()
	var area := button.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,button.size)
	var view := button.get_viewport().get_visible_rect().size
	if area.get_area()>view.x*view.y*SHIELD:
		return
	var next := Press.new()
	next.button = button
	next.shown = shown_by(path)
	next.scrolls = path.filter(func(node): return node is ScrollContainer)
	# Bấm dồn: lần mới tiếp quản hình của lần trước.
	for old in leaving+presses.values():
		if old.shown==next.shown:
			restore(old)
			old.shown = null
	next.shrink = clampf(SHRINK/maxf(1.0,maxf(area.size.x,area.size.y)),LEAST,MOST)
	begin(finger,next,point,clampf(minf(area.size.x,area.size.y)*0.8,34,80))

# Chỗ bấm không phải là nút của Godot, như ô kỹ năng: chỉ có quầng sáng.
func hold(finger:int,center:Vector2,radius:float):
	release(finger,center,true)
	begin(finger,Press.new(),center,radius)

func begin(finger:int,next:Press,point:Vector2,radius:float):
	next.start = point
	next.at = point
	next.radius = radius
	presses[finger] = next
	paint(next)
	refresh()

func drag(finger:int,point:Vector2):
	var held:Press = presses.get(finger)
	# Danh sách dựng lại giữa lúc giữ thì nút cũ không còn, giữ nguyên hình đang có tới khi nhả.
	if not held or held.cancelled or not is_instance_valid(held.button):
		return
	held.at = point
	var inside := covers(held.button,point)
	if swiped(held,point):
		held.cancelled = true
		inside = false
	if held.inside!=inside:
		held.inside = inside
		held.fresh = true
		held.age = 0.0
	refresh()

func release(finger:int,point:Vector2,canceled:=false):
	var held:Press = presses.get(finger)
	if not held:
		return
	drag(finger,point)
	presses.erase(finger)
	held.held = false
	held.popping = held.inside and not canceled
	if held.popping:
		held.age = 0.0
		held.fresh = true
		rings.append({"at":held.at,"radius":held.radius,"age":0.0,"fresh":true})
	elif held.inside:
		held.age = 0.0
	leaving.append(held)
	refresh()

func reset():
	for old in leaving+presses.values():
		restore(old)
	leaving = []
	presses = {}
	rings = []
	refresh()

func _process(delta:float):
	for old in leaving+presses.values():
		if old.fresh:
			old.fresh = false
		else:
			old.age += delta
		paint(old)
	leaving = leaving.filter(func(old):
		if old.age<RELEASE:
			return true
		restore(old)
		return false)
	for ring in rings:
		if ring.fresh:
			ring.fresh = false
		else:
			ring.age += delta
	rings = rings.filter(func(ring): return ring.age<RING)
	refresh()

func refresh():
	var glows := []
	for held in presses.values():
		if held.inside:
			glows.append([held.at,held.radius])
	sparks.display(glows,rings.map(func(ring): return [ring.at,ring.radius,ring.age/RING]))
	set_process(not presses.is_empty() or not leaving.is_empty() or not rings.is_empty())

# Độ co và màu của một nút ở lúc này.
func paint(old:Press):
	if not is_instance_valid(old.shown):
		return
	var scale := 1.0-old.shrink
	var tint := LIFT
	if not old.held or not old.inside:
		var part := clampf(old.age/RELEASE,0.0,1.0)
		if old.popping:
			# Bật qua cỡ thật ở 40% quãng, rồi lắng về.
			var bounce:float = lerpf(-1.0,0.7,ease(part/0.4,0.5)) if part<0.4 else 0.7*(1.0-smoothstep(0.4,1.0,part))
			scale = 1.0+old.shrink*bounce
			tint = FLASH.lerp(Color.WHITE,ease(part,0.6))
		else:
			scale = 1.0-old.shrink*(1.0-ease(part,0.4))
			tint = LIFT.lerp(Color.WHITE,ease(part,0.4))
	old.shown.offset_transform_visual_only = true
	old.shown.offset_transform_pivot = Vector2.ZERO
	old.shown.offset_transform_pivot_ratio = Vector2(0.5,0.5)
	old.shown.offset_transform_scale = Vector2.ONE*scale
	old.shown.offset_transform_enabled = true
	RenderingServer.canvas_item_set_modulate(old.shown.get_canvas_item(),old.shown.modulate*tint)

func restore(old:Press):
	if not is_instance_valid(old.shown):
		return
	old.shown.offset_transform_scale = Vector2.ONE
	old.shown.offset_transform_enabled = false
	RenderingServer.canvas_item_set_modulate(old.shown.get_canvas_item(),old.shown.modulate)

# ScrollContainer bỏ cú bấm khi ngón tay đi quá vùng chết của nó, theo trục nó cho cuộn. Nút bỏ hiệu ứng cùng lúc.
static func swiped(held:Press,point:Vector2) -> bool:
	for scroll in held.scrolls:
		if not is_instance_valid(scroll):
			continue
		var local:Transform2D = scroll.get_global_transform_with_canvas().affine_inverse()
		var moved := (local*point-local*held.start).abs()
		if scroll.horizontal_scroll_mode!=ScrollContainer.SCROLL_MODE_DISABLED and moved.x>scroll.scroll_deadzone:
			return true
		if scroll.vertical_scroll_mode!=ScrollContainer.SCROLL_MODE_DISABLED and moved.y>scroll.scroll_deadzone:
			return true
	return false

# Đường từ `node` xuống nút sẽ nhận cú chạm này, nút ở cuối; rỗng khi không phải nút. Theo đúng cách Godot tìm: Control
# trên cùng không nhường chạm, rồi ngược lên khi nó cho qua.
static func trail(node:Node,point:Vector2) -> Array:
	var path := []
	descend(node,point,path)
	while path and not path.back() is BaseButton:
		var last = path.pop_back()
		if last is Control and last.get_mouse_filter_with_override()==Control.MOUSE_FILTER_STOP:
			return []
	return path

static func descend(node:Node,point:Vector2,path:Array) -> bool:
	if node is Window or ((node is CanvasItem or node is CanvasLayer) and not node.visible):
		return false
	if node is Control and node.clip_contents and not covers(node,point):
		return false
	path.append(node)
	for i in range(node.get_child_count()-1,-1,-1):
		if descend(node.get_child(i),point,path):
			return true
	if node is Control and node.get_mouse_filter_with_override()!=Control.MOUSE_FILTER_IGNORE and covers(node,point):
		return true
	path.pop_back()
	return false

static func covers(node:Control,point:Vector2) -> bool:
	var transform := node.get_global_transform_with_canvas()
	return transform.determinant()!=0 and Rect2(Vector2.ZERO,node.size).has_point(transform.affine_inverse()*point)

# Bảng dựng từ prefab đặt một nút trong suốt phủ lên hình. Khi đó hình mới là thứ phải nhúc nhích.
static func shown_by(path:Array) -> Control:
	var button:BaseButton = path.back()
	var under = path[-2] if path.size()>1 else null
	if button is Button and button.flat and not button.text and not button.icon and button.get_child_count()==0 \
			and under is Control and not under is Container and under.size.is_equal_approx(button.size):
		return under
	return button
