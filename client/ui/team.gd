extends Control

const Applicant = preload("res://ui/team_applicant.gd")
var mini = preload("res://ui/mini_team.gd").new()
var launcher := Button.new()
var panel := Panel.new()
var list := VBoxContainer.new()
var header := Label.new()
var dialog := Panel.new()
var question := Label.new()
var events := []
var state := {}
var me := 0
var selected := -1
var factions := {}
var faces := {}
var images := {}

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(launcher)
	launcher.size = Vector2(126,42)
	launcher.text = "Đội ngũ"
	launcher.pressed.connect(open)
	add_child(mini)
	for b in [mini.quests,mini.tab,mini.manage,mini.collapse,mini.expand]:
		add_child(b)
	mini.manage.pressed.connect(open)
	add_child(panel)
	panel.size = Vector2(770,480)
	panel.hide()
	header.position = Vector2(28,20)
	header.size = Vector2(580,52)
	header.add_theme_font_size_override("font_size",23)
	panel.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(28,85)
	scroll.size = Vector2(718,366)
	scroll.add_child(list)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	var close := action(panel,"Đóng","close")
	close.position = Vector2(596,15)
	add_child(dialog)
	dialog.size = Vector2(520,212)
	dialog.hide()
	dialog.add_child(question)
	question.position = Vector2(16,18)
	question.size = Vector2(488,104)
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action(dialog,"Đồng ý","accept").position = Vector2(64,136)
	action(dialog,"Từ chối","decline").position = Vector2(302,136)

func layout(view:Vector2):
	size = view
	launcher.position = Vector2(22,130)
	panel.position = (view-panel.size)/2
	dialog.position = (view-dialog.size)/2

func action(parent:Control,text:String,op:String,id:=-1) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(140,50)
	button.pressed.connect(choose.bind(op,id))
	parent.add_child(button)
	return button

func open():
	refresh()
	panel.show()

func choose(op:String,id:int):
	if op=="close":
		panel.hide()
		return
	if op in ["accept","decline"]:
		if state.invite.is_empty():
			return
		id = state.invite.from
		dialog.hide()
	if op in ["approve","reject"]:
		if not panel.visible or state.is_empty() or state.id==-1 or state.leader!=me:
			return
		if not state.requests.has(id) or state.members.has(id):
			return
	if op=="select":
		selected = id
		refresh()
		return
	events.append({"op":"team","action":op,"other":id})

func mini_active(margin:float,board_active:bool) -> bool:
	return mini.layout(margin,visible and launcher.visible and not board_active and not panel.visible and not dialog.visible)

func receive(data:Dictionary,schools:Dictionary={},portraits:Dictionary={},textures:Dictionary={}):
	factions = schools
	faces = portraits
	images = textures
	mini.apply(data,me,schools,portraits,textures)
	state = data
	if not state.members.has(selected):
		selected = -1
	dialog.visible = not state.invite.is_empty()
	if dialog.visible:
		question.text = "%s mời bạn gia nhập tổ đội."%state.invite.name
	if panel.visible:
		refresh()

func refresh():
	# A regular update of member health must not destroy a button that
	# the leader is holding in the separate list of waiting players.
	var waiting := {}
	var can_review:bool = not state.is_empty() and state.id!=-1 and state.leader==me
	for row in list.get_children():
		if row is Applicant and can_review and state.requests.has(row.role) and not state.members.has(row.role):
			waiting[row.role] = row
		else:
			list.remove_child(row)
			row.queue_free()
	header.text = "Tổ đội"
	if state.is_empty() or state.id==-1:
		action(list,"Tạo nhóm","create")
		return
	var bar := HBoxContainer.new()
	list.add_child(bar)
	action(bar,"Rời nhóm","leave")
	if state.leader==me and selected!=me and state.members.has(selected):
		action(bar,"Trục xuất","kick",selected)
		action(bar,"Nhường đội trưởng","promote",selected)
	for id in state.members:
		var person:Dictionary = state.members[id]
		var name := "%s%s · Cấp %d · %d/%d"%["Đội trưởng · " if id==state.leader else "",person.name,person.level,person.hp,person.max_hp]
		var entry := action(list,name,"select",id)
		entry.toggle_mode = true
		entry.button_pressed = id==selected
	if state.leader==me:
		for id in state.requests:
			if state.members.has(id):
				continue
			var applicant:Applicant = waiting.get(id)
			if applicant:
				list.move_child(applicant,-1)
			else:
				applicant = Applicant.new()
				applicant.role = id
				list.add_child(applicant)
				applicant.approve.pressed.connect(choose.bind("approve",id))
				applicant.reject.pressed.connect(choose.bind("reject",id))
			applicant.display(state.requests[id],factions,faces,images)

func reset():
	for row in list.get_children():
		list.remove_child(row)
		row.queue_free()
	mini.reset()
	factions = {}
	faces = {}
	images = {}
	dialog.hide()
	panel.hide()
	state = {}
	events = []
	selected = -1
