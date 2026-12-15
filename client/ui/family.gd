extends Control

const Rows = preload("res://ui/family_rows.gd")
var launch := Button.new()
var summary := Label.new()
var roster := {}
var factions := {}
var controls := HBoxContainer.new()
var authority := 0
var actor := 0
var page := ""
var decision := {}
var panel := Panel.new()
var rows := Rows.new()
var entries := []
var message := Label.new()
var creator := LineEdit.new()
var editor := preload("res://ui/family_editor.gd").new()
var title:
	get: return editor if editor.visible else creator
var submit := Button.new()
var cancel := Button.new()
var close := Button.new()
var events := []
var selected := {}
var confirming := false
var joined := false
var request_state := ""

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(670,180)
	launch.size = Vector2(126,45)
	launch.text = "Gia tộc"
	launch.pressed.connect(func(): events.append({"op":"family","action":"open"}))
	add_child(panel)
	panel.hide()
	panel.size = Vector2(800,480)
	for child in [rows,message,creator,editor,submit,cancel,summary,controls,close]:
		panel.add_child(child)
	controls.position = Vector2(204,410)
	summary.position = Vector2(20,10)
	summary.size = Vector2(650,48)
	summary.clip_text = true
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	close.position = Vector2(680,10)
	close.size = Vector2(100,46)
	close.text = "Đóng"
	close.pressed.connect(dismiss)
	rows.position = Vector2(20,62)
	rows.size = Vector2(760,240)
	message.position = Vector2(20,310)
	message.size = Vector2(760,90)
	message.clip_text = true
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	creator.position = Vector2(60,180)
	creator.size = Vector2(680,55)
	creator.placeholder_text = "Tên gia tộc"
	editor.position = Vector2(60,90)
	editor.size = Vector2(680,188)
	editor.hide()
	submit.position = Vector2(580,410)
	submit.size = Vector2(200,50)
	submit.pressed.connect(apply)
	cancel.position = Vector2(20,410)
	cancel.size = Vector2(180,50)
	cancel.pressed.connect(back)

func layout(view:Vector2):
	panel.position = (view-panel.size)/2

func dismiss():
	if roster:
		events.append({"op":"family","action":"close"})
	roster = {}
	selected = {}
	decision = {}
	confirming = false
	panel.hide()

func back():
	if confirming:
		confirming = false
		rows.show()
		message.text = selected[5]
		submit.text = "Xin gia nhập"
	elif page in ["admit","deny"]:
		show_requests(selected[2])
	elif roster and page!="members":
		display_team()
	else:
		dismiss()

func fill(mode:String,data:Array):
	page = mode
	selected = {}
	entries = data
	rows.clear()
	rows.show()
	for i in entries.size():
		var row := rows.add(mode,entries[i],factions)
		row.pressed.connect(select.bind(i))

func select(index:int):
	if index<0 or index>=entries.size() or not rows.visible:
		return
	var entry:Dictionary = entries[index]
	if page=="members" and not can_manage(entry):
		return
	rows.select(index)
	selected = entry
	match page:
		"members":
			member_actions()
		"requests":
			if request_state=="deny":
				request_state = ""
				request_actions()
		"list":
			message.text = selected[5]

func apply():
	match page:
		"notice","condition":
			var normalized := editor.normalized()
			if normalized.is_empty():
				message.text = "Chưa nhập tôn chỉ!"
				return
			events.append({"op":"family","action":page,"title":normalized,"confirmed":true})
		"create":
			events.append({"op":"family","action":"create","title":creator.text})
		"list":
			if joined or selected.is_empty():
				return
			if selected[7]<30 and not confirming:
				confirming = true
				rows.hide()
				message.text = "Xác nhận xin vào gia tộc [%s] không?"%selected[2]
				submit.text = "Đồng ý"
				return
			events.append({"op":"family","action":"join","id":selected[1]})
			if confirming:
				back()
		_:
			if decision.is_empty():
				return
			events.append(decision.merged({"op":"family","confirmed":true}))
			if page in ["admit","deny"]:
				request_state = page
				show_requests(selected[2])
			else:
				display_team()

func receive(state:Dictionary,schools:Dictionary={}):
	if state.mode=="close":
		if page=="create":
			dismiss()
		return
	var incoming:Dictionary = state.get("data",{})
	var update:bool = panel.visible and roster and incoming and roster[1]==incoming[1]
	var previous := page
	var old_notice:String = roster.get(5,"")
	var old_condition:String = roster.get(6,"")
	factions = schools
	roster = incoming
	authority = state.get("rank",0)
	actor = state.get("role",0)
	joined = state.get("member",false)
	panel.show()
	controls.visible = not roster.is_empty()
	confirming = false
	decision = {}
	message.text = ""
	creator.visible = state.mode=="create"
	cancel.text = "Hủy" if creator.visible else "Quay lại"
	if roster:
		display_summary()
		if update and authority in [1,2]:
			if previous=="requests":
				if request_state=="deny":
					request_state = ""
				show_requests()
				return
			if previous in ["notice","condition"]:
				if previous=="notice" and (old_notice!=roster[5] or state.get("update")==50087):
					editor.text = roster[5]
				if previous=="condition" and old_condition!=roster[6]:
					editor.text = roster[6]
				message.text = editor.placeholder_text
				return
		display_team()
		return
	editor.hide()
	submit.text = "Tạo gia tộc" if creator.visible else "Xin gia nhập"
	if creator.visible:
		page = "create"
		summary.text = "Tạo gia tộc"
		rows.hide()
		creator.clear()
		submit.show()
	else:
		summary.text = "Danh sách gia tộc"
		fill("list",state.rows)
		submit.visible = not joined and rows.item_count>0
		if rows.item_count:
			select(0)

static func money(value:int) -> String:
	var parts := PackedStringArray()
	@warning_ignore("integer_division")
	var high := value/100000000
	@warning_ignore("integer_division")
	var middle := value%100000000/10000
	if high>0:
		parts.append("%d Ức"%high)
	if middle>0:
		parts.append("%d Vạn"%middle)
	if value%10000>0:
		parts.append(str(value%10000))
	return " ".join(parts) if parts else "0"

func display_summary():
	var master := ""
	var vice := ""
	for row in roster[7]:
		if row[4]==1:
			master = row[2]
		elif row[4]==2:
			vice = row[2]
	summary.text = "%s      Tộc trưởng %s      Tộc phó %s"%[roster[2],master,vice]

func display_team():
	decision = {}
	editor.hide()
	submit.hide()
	fill("members",roster[7])
	member_actions()
	message.text = "Điểm %d      Quỹ %s      Vượt ải %d/2\n%s"%[roster[4],money(roster[10]),roster[11],roster[5]]

func reset_actions():
	for child in controls.get_children():
		controls.remove_child(child)
		child.queue_free()

func option(caption:String,action:String,rank:=0) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(91,50)
	controls.add_child(button)
	button.pressed.connect(choose.bind(action,rank))
	return button

func can_manage(entry:Dictionary) -> bool:
	# The reference checks inequality with ViceMaster when targeting the master.
	return authority in [1,2] and entry and entry[1]!=actor and (authority==2 or entry[4]!=1)

func member_actions():
	reset_actions()
	if authority in [1,2]:
		option("Đơn xin","requests")
		option("Tôn chỉ","notice")
		option("Yêu cầu","condition")
		if can_manage(selected):
			option("Bổ nhiệm","ranks")
			option("Trục xuất","kick")
	if authority!=1:
		option("Rời tộc","quit")

func request_actions():
	reset_actions()
	if request_state!="admit":
		option("Duyệt","admit").disabled = request_state=="deny"
		option("Từ chối","deny").disabled = request_state=="deny"

func show_requests(preferred:=-1):
	decision = {}
	editor.hide()
	submit.hide()
	fill("requests",roster[9])
	message.text = "Không có dữ liệu!" if not entries else "Đơn xin gia nhập"
	if entries:
		var index := entries.find_custom(func(entry): return entry[2]==preferred)
		index = maxi(0,index)
		rows.select(index)
		selected = entries[index]
	request_actions()

func choose(action:String,rank:=0):
	if not roster or (authority not in [1,2] and action!="quit"):
		return
	if action in ["kick","ranks","appoint"] and not can_manage(selected):
		return
	if action=="appoint" and (page!="ranks" or (rank!=0 and (authority!=1 or rank not in [1,2]))):
		return
	if action in ["admit","deny"]:
		if page!="requests" or request_state:
			return
		if not selected:
			message.text = "Hãy chọn người chơi!" if entries else "Không có dữ liệu!"
			return
	if action=="quit":
		if authority==1:
			return
		if not roster[7]:
			message.text = "Không có dữ liệu!"
			return
	page = action
	reset_actions()
	editor.hide()
	rows.hide()
	submit.hide()
	match action:
		"requests":
			request_state = ""
			show_requests()
		"notice","condition":
			editor.show()
			editor.placeholder_text = "Tôn chỉ" if page=="notice" else "Yêu cầu gia nhập"
			editor.text = roster[5 if page=="notice" else 6]
			message.text = editor.placeholder_text
			submit.text = "Lưu"
			submit.show()
		"ranks":
			message.text = "Bổ nhiệm %s"%selected[2]
			if authority==1:
				option(Rows.rank_name(1),"appoint",1)
				option(Rows.rank_name(2),"appoint",2)
			option(Rows.rank_name(0),"appoint")
		_:
			decision = {"action":action,"rank":rank}
			if action=="quit":
				message.text = "Xác nhận thoát khỏi gia tộc?"
			elif action in ["admit","deny"]:
				decision.id = selected[2]
				message.text = "Xác nhận %s người chơi [%s] gia nhập gia tộc?"%["cho" if action=="admit" else "từ chối",selected[3]]
			else:
				decision.id = selected[1]
				message.text = "Xác nhận trục xuất [%s] khỏi gia tộc?"%selected[2] if action=="kick" else "Xác nhận bổ nhiệm [%s] thành %s?"%[selected[2],Rows.rank_name(rank)]
			submit.text = "Đồng ý"
			submit.show()
