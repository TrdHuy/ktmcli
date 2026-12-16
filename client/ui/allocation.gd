extends Panel

var events := []
var stats := {}
var base := {}
var available := 0
var question := Label.new()
var delta := [0,0,0,0]
var remaining := Label.new()
var rows := []
var accept:Button
var reset:Button
var confirm := []
var prompt := ""
const Hover = preload("res://ui/hover.gd")
var presses := {}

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
	question.position = Vector2(22,8)
	question.size = Vector2(594,66)
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.add_theme_font_size_override("font_size",15)
	question.hide()
	add_child(question)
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
			b.pressed.connect(change.bind(i,sign))
			b.button_down.connect(start.bind(i,sign))
			b.button_up.connect(release.bind(i,sign))
			row.append(b)
		rows.append(row)
	accept = button("Đồng ý",460,391)
	accept.pressed.connect(ask.bind("save"))
	reset = button("Làm mới",260,391)
	reset.pressed.connect(ask.bind("reset"))
	button("Đóng",50,391).pressed.connect(ask.bind("close"))
	confirm = [button("Hủy",110,391),button("Xác nhận",390,391)]
	confirm[0].pressed.connect(answer.bind(false))
	confirm[1].pressed.connect(answer.bind(true))
	for b in confirm:
		b.hide()
	hidden.connect(stop)
	set_process(false)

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
	show_question(false)
	base = stats.duplicate()
	available = base[1]
	delta.fill(0)
	prompt = ""
	show()
	refresh()

func left() -> int:
	return available-delta[0]-delta[1]-delta[2]-delta[3]

func change(i:int,step:int):
	if prompt or not visible:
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

func ask(action:String):
	if prompt or not visible or (action!="close" and accept.disabled):
		return
	if action=="close" and accept.disabled:
		hide()
		return
	stop()
	prompt = action
	var questions := {"save":"Xác nhận cộng điểm vào các thuộc tính này?","reset":"Sau khi làm mới dữ liệu, các giá trị đã được phân phối sẽ mất, bạn phải tiến hành nhập lại. Xác nhận làm mới dữ liệu lại từ đầu?","close":"Điểm tiềm năng cộng vào vẫn chưa được lưu lại, nếu đóng khung lúc này, các giá trị đã được phân phối sẽ mất, và bạn phải bắt đầu lại từ lần kế tiếp mở khung. Xác nhận đóng khung?"}
	question.text = questions[action]
	for row in rows:
		row[1].disabled = true
		row[2].disabled = true
	show_question(true)

func show_question(active:bool):
	question.visible = active
	remaining.visible = not active
	for b in get_children():
		if b is Button:
			b.visible = (b in confirm)==active

func answer(yes:bool):
	if not visible or not prompt:
		return
	var action := prompt
	prompt = ""
	show_question(false)
	refresh()
	if yes:
		match action:
			"save":
				if delta.min()<0:
					remaining.text = "Có sai sót trong thao tác dữ liệu, hãy thử mở lại khung!"
					return
				events.append({"op":"attributes","points":[delta[0],delta[3],delta[1],delta[2]]})
			"reset":
				# Unity keeps tmpRemainPoint until the allocation panel is reopened.
				available = left()
				delta.fill(0)
				refresh()
			"close":
				hide()
