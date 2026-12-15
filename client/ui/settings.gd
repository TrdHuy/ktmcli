extends Control

const TITLES := ["Nhạc nền","Âm thanh kỹ năng","Tầm nhìn","Ẩn tên người khác","Ẩn thanh sinh lực","Ẩn nhân vật của mình",
	"Ẩn người chơi khác","Ẩn quái và NPC","Ẩn hiệu ứng xuất chiêu","Ẩn hiệu ứng nổ","Ẩn đạn kỹ năng",
	"Ẩn hiệu ứng trạng thái","Tắt vệt di chuyển","Ẩn hiệu ứng cường hóa","Chất lượng hiệu ứng"]
var events := []
var launch := Button.new()
var panel := Panel.new()
var leave := Button.new()
var outfit := Button.new()
var controls := []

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
	panel.size = Vector2(900,600)
	for action in [leave,outfit]:
		panel.add_child(action)
		action.size = Vector2(170,52)
		action.position = Vector2(32 if action==leave else 698,528)
		action.text = "Thoát QA" if action==leave else "Trang phục"
		action.pressed.connect(request.bind("leave" if action==leave else "outfit"))
	for index in TITLES.size():
		if index>=3 and index<14:
			var box := CheckButton.new()
			box.text = TITLES[index]
			box.position = Vector2(32+426*((index-3)%2),214+48*floori((index-3)/2.0))
			box.size = Vector2(396,44)
			panel.add_child(box)
			controls.append(box)
		else:
			var slider := HSlider.new()
			var caption := Label.new()
			var value := Label.new()
			var y := 22+mini(index,3)*46
			caption.text = TITLES[index]
			caption.position = Vector2(32,y+8)
			value.position = Vector2(792,y+8)
			slider.position = Vector2(242,y)
			slider.size = Vector2(510,42)
			slider.min_value = 150 if index==2 else 0
			slider.max_value = 450 if index==2 else (3 if index==14 else 100)
			slider.step = 1
			slider.value_changed.connect(update_text.bind(value,index))
			for node in [caption,slider,value]:
				panel.add_child(node)
			controls.append(slider)
	for save in [false,true]:
		var button := Button.new()
		panel.add_child(button)
		button.text = "Lưu" if save else "Đóng"
		button.position = Vector2(478 if save else 232,528)
		button.size = Vector2(190,52)
		button.pressed.connect(finish.bind(save))

func update_text(amount:float,label:Label,index:int):
	label.text = str(int(amount))+("%" if index<2 else "")

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func open(values:Array):
	for i in controls.size():
		if controls[i] is CheckButton:
			controls[i].button_pressed = values[i]==1
		else:
			controls[i].value = values[i]
			controls[i].value_changed.emit(controls[i].value)
	panel.show()

func request(op:String):
	events.append({"op":op})
	panel.hide()

func finish(save:bool):
	if save:
		var values := []
		for control in controls:
			values.append(int(control.button_pressed) if control is CheckButton else int(control.value))
		events.append({"op":"save_settings","values":values})
	panel.hide()
