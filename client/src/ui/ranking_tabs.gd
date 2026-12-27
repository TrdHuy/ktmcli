extends ScrollContainer

const HEADINGS := {0:["Cấp độ","Kinh nghiệm"],1:["Tài phú","Tài phú"],3:["Võ Lâm","Vinh dự"],4:["Liên đấu","Điểm"],5:["Uy danh","Uy danh"],-1:["Môn phái","Điểm"]}
const SCHOOLS := {12:"Thiên Vương",11:"Thiếu Lâm",17:"Cái Bang",18:"Thiên Nhẫn",15:"Nga My",16:"Thúy Yên",
	22:"Đoàn Thị",19:"Võ Đang",20:"Côn Lôn",14:"Ngũ Độc",21:"Minh Giáo",13:"Đường Môn"}
var buttons := {}
var group := ButtonGroup.new()
var schools := ButtonGroup.new()
var branches := VBoxContainer.new()

func _init():
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(list)
	for id in HEADINGS:
		add_tab(list,group,id,HEADINGS[id][0])
	list.add_child(branches)
	for id in SCHOOLS:
		add_tab(branches,schools,id,SCHOOLS[id])
	reset()

func add_tab(parent:Control,section:ButtonGroup,id:int,caption:String):
	var button := Button.new()
	button.toggle_mode = true
	button.button_group = section
	button.custom_minimum_size.y = 46
	button.text = caption
	button.clip_text = true
	if section==schools:
		button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	parent.add_child(button)
	buttons[id] = button

func dress(kit):
	for id in buttons:
		var branch := SCHOOLS.has(id)
		if branch:
			kit.button(buttons[id],"chung/dong_ds",18,kit.INK)
			for state in ["pressed","hover_pressed"]:
				buttons[id].add_theme_stylebox_override(state,kit.box("chung/dong_ds_chon"))
			for state in kit.STATES:
				buttons[id].get_theme_stylebox(state).content_margin_right = 16
		else:
			kit.side_tab(buttons[id],21)
	kit.scrollbar(get_v_scroll_bar())

func reset():
	for button in buttons.values():
		button.set_pressed_no_signal(false)
	branches.hide()
	scroll_vertical = 0

func select(id:int):
	branches.visible = id==-1 or SCHOOLS.has(id)
	buttons[-1 if branches.visible else id].button_pressed = true
	if SCHOOLS.has(id):
		buttons[id].button_pressed = true
