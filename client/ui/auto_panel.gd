extends Control

const GROUPS := [
	["Hỗ trợ và PK",1,[
		[1,"Tự dùng thuốc"],[4,"Tự ăn thức ăn"],[2,"Sinh lực (%)",0,100],[3,"Nội lực (%)",0,100],
		[5,"Nga My tự hỗ trợ"],[6,"Ngưỡng hỗ trợ (%)",0,100],[7,"Tự hồi sinh đồng đội"],[8,"Tự phản kích"],
		[9,"Ưu tiên ít sinh lực"],[10,"Ưu tiên ngũ hành tương khắc"],[14,"Tự mời tổ đội"],[15,"Tự nhận lời mời"],
		[16,"Hiện địch gần đây"],[17,"Dùng chiêu cơ bản"],[18,"Đuổi theo mục tiêu"],[19,"Dùng chiêu theo thứ tự"]]],
	["Nhặt đồ",2,[
		[1,"Tự nhặt vật phẩm"],[2,"Phạm vi nhặt",0,1000],[3,"Nhặt Huyền Tinh"],[4,"Cấp Huyền Tinh",1,12],
		[5,"Nhặt trang bị"],[6,"Số sao trang bị",1,10],[7,"Tự sắp xếp túi"],[10,"Nhặt vật phẩm khác"],
		[8,"Tự về bán đồ"],[9,"Bán dưới số sao",1,10]]],
	["Luyện công",3,[
		[1,"Luyện quanh điểm"],[2,"Phạm vi tìm",0,1000],[3,"Đơn mục tiêu"],[5,"Tự đốt lửa trại"],
		[6,"Bỏ qua thủ lĩnh"],[7,"Ưu tiên ít sinh lực"],[8,"Tự uống rượu"],[9,"Dùng chiêu cơ bản"],[10,"Dùng chiêu theo thứ tự"]]]
]
var events := []
var launch := Button.new()
var panel := Panel.new()
var pages := []
var buttons := []
var fields := []
var draft := {}

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	add_child(launch)
	launch.position = Vector2(670,130)
	launch.size = Vector2(126,45)
	launch.text = "Tự đánh"
	launch.pressed.connect(func(): events.append({"op":"auto_panel"}))
	add_child(panel)
	panel.hide()
	panel.size = Vector2(940,620)
	for i in GROUPS.size():
		var group:Array = GROUPS[i]
		var page := Control.new()
		panel.add_child(page)
		pages.append(page)
		var tab := Button.new()
		panel.add_child(tab)
		buttons.append(tab)
		tab.text = group[0]
		tab.size = Vector2(274,47)
		tab.position = Vector2(47+i*286,20)
		tab.pressed.connect(select.bind(i))
		for j in group[2].size():
			var spec:Array = group[2][j]
			var pos := Vector2(32+446*(j%2),82+54*floori(j/2.0))
			var widget
			if spec.size()==2:
				widget = CheckButton.new()
				widget.text = spec[1]
				widget.size = Vector2(404,45)
				widget.position = pos
			else:
				var caption := Label.new()
				page.add_child(caption)
				caption.position = pos+Vector2(0,11)
				caption.text = spec[1]
				widget = SpinBox.new()
				widget.min_value = spec[2]
				widget.max_value = spec[3]
				widget.size = Vector2(158,44)
				widget.position = pos+Vector2(244,0)
			page.add_child(widget)
			fields.append([group[1],spec[0],widget])
	for save in [false,true]:
		var button := Button.new()
		panel.add_child(button)
		button.text = "Lưu" if save else "Đóng"
		button.position = Vector2(498 if save else 252,538)
		button.size = Vector2(190,52)
		button.pressed.connect(finish.bind(save))

func select(index:int):
	for i in pages.size():
		pages[i].visible = index==i
		buttons[i].disabled = index==i

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func open(data:Dictionary):
	if not data:
		return
	draft = data.duplicate(true)
	for slot in fields:
		var value = draft[slot[0]][slot[1]]
		if slot[2] is CheckButton:
			slot[2].button_pressed = value==1 if slot[0]==3 and slot[1]==3 else bool(value)
		else:
			slot[2].value = value
	select(0)
	panel.show()

func finish(save:bool):
	if save:
		for slot in fields:
			var widget = slot[2]
			if widget is CheckButton:
				var toggle:bool = widget.button_pressed
				if slot[0]==3 and slot[1]==3:
					draft[3][3] = 1 if toggle else 2
				else:
					draft[slot[0]][slot[1]] = toggle
			else:
				if widget.get_line_edit().has_focus():
					widget.apply()
				draft[slot[0]][slot[1]] = int(widget.value)
		events.append({"op":"save_auto","values":draft})
	panel.hide()
