extends Panel

var events := []
var stats := {}
var delta := [0,0,0,0]
var remaining := Label.new()
var rows := []
var accept:Button
var reset:Button
var confirm := []
var prompt := ""
var held := -1
var direction := 0
var delay := 0.0
var multiplier := 1.0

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
			b.button_up.connect(stop)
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

func start(index:int,step:int):
	held = index
	direction = step
	multiplier = 1.0
	delay = 0.2

func stop():
	held = -1

func _process(dt:float):
	if held<0:
		return
	delay -= dt
	while held>=0 and delay<=0:
		delay += 0.05
		if multiplier<512:
			multiplier *= 1.2
		change(held,direction*int(multiplier))

func open():
	if stats.is_empty():
		return
	if prompt:
		answer(false)
	stop()
	delta.fill(0)
	prompt = ""
	show()
	refresh()

func left() -> int:
	return stats[1]-delta[0]-delta[1]-delta[2]-delta[3]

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
		rows[i][0].text = "%s   %d (+%d)"%[names[i],stats[13+i]+delta[i],delta[i]]
		rows[i][1].disabled = delta[i]==0
		rows[i][2].disabled = count<=0
	accept.disabled = count==stats[1]
	reset.disabled = accept.disabled

func ask(action:String):
	if action=="close" and accept.disabled:
		hide()
		return
	stop()
	prompt = action
	var questions := {"save":"Xác nhận cộng điểm vào các thuộc tính này?","reset":"Làm mới sẽ xóa điểm vừa phân phối. Xác nhận làm mới?","close":"Điểm vừa phân phối chưa được lưu. Xác nhận đóng khung?"}
	remaining.text = questions[action]
	for row in rows:
		row[1].disabled = true
		row[2].disabled = true
	show_question(true)

func show_question(active:bool):
	for b in get_children():
		if b is Button:
			b.visible = (b in confirm)==active

func answer(yes:bool):
	var action := prompt
	prompt = ""
	show_question(false)
	refresh()
	if yes:
		match action:
			"save":
				events.append({"op":"attributes","points":[delta[0],delta[3],delta[1],delta[2]]})
			"reset":
				open()
			"close":
				hide()
