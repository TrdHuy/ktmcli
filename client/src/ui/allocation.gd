extends Panel

var events := []
var stats := {}
var base := {}
var available := 0
var popup := preload("decision_popup.gd").new()
var delta := [0,0,0,0]
var remaining := Label.new()
var rows := []
var accept:Button
var reset:Button
const Hover = preload("hover.gd")
var presses := {}
# Khung dựng từ prefab. null khi gói nội dung chưa có bảng này, lúc đó dùng các nút và chữ vẽ bằng code.
var window:Control

func button(title:String,x:int,y:int,width:int=120) -> Button:
	var b := Button.new()
	b.text = title
	b.position = Vector2(x,y)
	b.size = Vector2(width,48)
	add_child(b)
	return b

func _ready():
	hide()
	size = Vector2(638,465)
	add_child(popup)
	popup.dialog.accept.pressed.connect(resolve)
	popup.dialog.cancel.pressed.connect(refresh)
	hidden.connect(popup.close)
	remaining.position = Vector2(28,24)
	add_child(remaining)
	for i in 4:
		var y := 78+i*72
		var label := Label.new()
		label.position = Vector2(28,y+12)
		add_child(label)
		var row := [label]
		for sign in [-1,1]:
			var b := button("+" if sign>0 else "−",425+sign*65,y,100)
			link(b,i,sign)
			row.append(b)
		rows.append(row)
	accept = button("Đồng ý",460,391)
	accept.pressed.connect(ask.bind("save"))
	reset = button("Làm mới",260,391)
	reset.pressed.connect(ask.bind("reset"))
	button("Đóng",50,391).pressed.connect(ask.bind("close"))
	hidden.connect(stop)
	set_process(false)

# Đổi sang khung dựng từ prefab: nút của khung thay nút cũ, phần tính điểm giữ nguyên.
func dress(layout:Dictionary,kit=null):
	if window or layout.is_empty():
		return
	var next := preload("allocation_window.gd").new()
	next.ink(kit)
	if not next.build(layout):
		push_warning("Bố cục bảng Tiềm Năng trong gói nội dung thiếu phần cần dùng, giữ bảng cũ")
		next.free()
		return
	window = next
	for node in get_children():
		if node is Control:
			node.hide()
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	add_child(window)
	move_child(window,0)
	for i in rows.size():
		for side in [[1,window.LESS[i],-1],[2,window.MORE[i],1]]:
			var b:Button = window.press(side[1])
			link(b,i,side[2])
			rows[i][side[0]] = b
	accept = window.press(window.ACCEPT)
	accept.pressed.connect(ask.bind("save"))
	reset = window.press(window.RESET)
	reset.pressed.connect(ask.bind("reset"))
	window.press(window.CLOSE).pressed.connect(ask.bind("close"))

func link(b:Button,index:int,step:int):
	b.pressed.connect(change.bind(index,step))
	b.button_down.connect(start.bind(index,step))
	b.button_up.connect(release.bind(index,step))

func layout(view:Vector2):
	if window:
		size = view
		window.layout(view)
	position = (view-size)/2

# Chế độ khán giả: xem điểm đã cộng và còn dư, không cộng thêm.
func read_only():
	if window:
		window.read_only()
	for row in rows:
		row[1].hide()
		row[2].hide()
	accept.hide()
	reset.hide()

func start(index:int,step:int):
	var key := Vector2i(index,step)
	var gesture := Hover.new(0.2,true,0.05)
	gesture.press()
	presses[key] = {"gesture":gesture,"multiplier":1.0}
	set_process(true)

func release(index:int,step:int):
	var key := Vector2i(index,step)
	if presses.has(key):
		presses[key].gesture.release()
		presses.erase(key)
	set_process(not presses.is_empty())

func stop():
	presses.clear()
	set_process(false)

func _process(dt:float):
	# Each of the eight +/- controls has its own repeat counter.
	for key in presses.keys():
		if not presses.has(key):
			continue
		var button_state:Dictionary = presses[key]
		if button_state.gesture.advance(dt) & Hover.TICK:
			if button_state.multiplier<512:
				button_state.multiplier *= 1.2
			change(key.x,key.y*int(button_state.multiplier))

func open():
	if stats.is_empty():
		return
	stop()
	popup.close()
	base = stats.duplicate()
	available = base[1]
	delta.fill(0)
	show()
	refresh()

func left() -> int:
	return available-delta[0]-delta[1]-delta[2]-delta[3]

func change(i:int,step:int):
	if popup.dialog.visible or not visible:
		return
	delta[i] += clampi(step,-delta[i],maxi(0,left()))
	refresh()

func refresh():
	var count := left()
	remaining.text = "Điểm tiềm năng còn lại  %d"%count
	var names := ["Sức mạnh","Thân pháp","Ngoại công","Nội công"]
	for i in 4:
		rows[i][0].text = "%s   %d (+%d)"%[names[i],base[13+i]+delta[i],delta[i]]
		rows[i][1].disabled = delta[i]==0
		rows[i][2].disabled = count<=0
	accept.disabled = count==available
	reset.disabled = accept.disabled
	show_window()

# Unity chỉ hiện giá trị sau khi cộng, không ghi phần cộng thêm bên cạnh.
func show_window():
	if window:
		window.show_points([0,1,2,3].map(func(i): return base[13+i]+delta[i]),left())
		for path in window.LESS+window.MORE+[window.ACCEPT,window.RESET]:
			window.rest(path)

func ask(action:String):
	if popup.dialog.visible or not visible or (action!="close" and accept.disabled):
		return
	if action=="close" and accept.disabled:
		hide()
		return
	stop()
	var questions := {"save":"Xác nhận cộng điểm vào các thuộc tính này?","reset":"Sau khi làm mới dữ liệu, các giá trị đã được phân phối sẽ mất, bạn phải tiến hành nhập lại. Xác nhận làm mới dữ liệu lại từ đầu?","close":"Điểm tiềm năng cộng vào vẫn chưa được lưu lại, nếu đóng khung lúc này, các giá trị đã được phân phối sẽ mất, và bạn phải bắt đầu lại từ lần kế tiếp mở khung. Xác nhận đóng khung?"}
	popup.confirm("Thông báo",questions[action],{"action":action})
	for row in rows:
		row[1].disabled = true
		row[2].disabled = true
	show_window()

func resolve():
	var decision := popup.confirmed()
	if not visible or decision.is_empty():
		return
	refresh()
	match decision.action:
		"save":
			if delta.min()<0:
				remaining.text = "Có sai sót trong thao tác dữ liệu, hãy thử mở lại khung!"
				if window:
					popup.notice(remaining.text)
				return
			events.append({"op":"attributes","points":[delta[0],delta[3],delta[1],delta[2]]})
		"reset":
			# Unity keeps tmpRemainPoint until the allocation panel is reopened.
			available = left()
			delta.fill(0)
			refresh()
		"close":
			hide()
