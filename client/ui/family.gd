extends Control

var launch := Button.new()
var summary := Label.new()
var roster := {}
var controls := HBoxContainer.new()
var authority := 0
var actor := 0
var page := ""
var decision := {}
var panel := Panel.new()
var rows := ItemList.new()
var message := Label.new()
var title := LineEdit.new()
var submit := Button.new()
var cancel := Button.new()
var events := []
var selected := {}
var confirming := false

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(670,180)
	launch.size = Vector2(126,45)
	launch.text = "Gia tộc"
	launch.pressed.connect(func(): events.append({"op":"family","action":"open"}))
	panel.add_child(controls)
	controls.position = Vector2(204,410)
	panel.add_child(summary)
	summary.position = Vector2(20,10)
	summary.size = Vector2(760,48)
	add_child(panel)
	panel.hide()
	panel.size = Vector2(800,480)
	for child in [rows,message,title,submit,cancel]:
		panel.add_child(child)
	rows.position = Vector2(20,62)
	rows.size = Vector2(760,240)
	rows.item_selected.connect(select)
	message.position = Vector2(20,310)
	message.size = Vector2(760,90)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.position = Vector2(60,180)
	title.size = Vector2(680,55)
	title.placeholder_text = "Tên gia tộc"
	submit.position = Vector2(580,410)
	submit.size = Vector2(200,50)
	submit.pressed.connect(apply)
	cancel.position = Vector2(20,410)
	cancel.size = Vector2(180,50)
	cancel.text = "Hủy"
	cancel.pressed.connect(func():
		if roster and page!="members":
			display_team()
			return
		if confirming:
			select(rows.get_selected_items()[0])
		else:
			if roster:
				events.append({"op":"family","action":"close"})
				roster = {}
			panel.hide())

func layout(view:Vector2):
	panel.position = (view-panel.size)/2

func select(index:int):
	if roster:
		selected = rows.get_item_metadata(index)
		if page=="members":
			member_actions()
		return
	selected = rows.get_item_metadata(index)
	confirming = false
	message.text = selected[5]
	submit.text = "Xin gia nhập"

func apply():
	if roster:
		if page in ["notice","condition"]:
			if title.text.is_empty():
				message.text = "Chưa nhập tôn chỉ!"
				return
			decision = {"action":page,"title":title.text}
		if decision:
			events.append(decision.merged({"op":"family","confirmed":true}))
			display_team()
		return
	if title.visible:
		events.append({"op":"family","action":"create","title":title.text})
	elif selected and selected[7]<30 and not confirming:
		confirming = true
		message.text = "Xác nhận xin vào gia tộc [%s] không?"%selected[2]
		submit.text = "Đồng ý"
	else:
		events.append({"op":"family","action":"join","id":selected.get(1,-1)})
		if confirming:
			select(rows.get_selected_items()[0])

func receive(state:Dictionary):
	if state.mode=="close":
		if title.visible:
			panel.hide()
		return
	panel.show()
	roster = state.get("data",{})
	controls.visible = not roster.is_empty()
	authority = state.get("rank",0)
	actor = state.get("role",0)
	summary.visible = not roster.is_empty()
	selected = {}
	confirming = false
	message.text = ""
	title.clear()
	title.placeholder_text = "Tên gia tộc"
	title.visible = state.mode=="create"
	rows.visible = not title.visible
	rows.clear()
	if roster:
		display_team()
		return
	submit.visible = title.visible or not state.member
	submit.text = "Tạo gia tộc" if title.visible else "Xin gia nhập"
	if title.visible:
		return
	for row in state.rows:
		var index := rows.add_item("%s   •   %s   •   %d/30   •   %d   •   %s"%[row[2],row[3],row[7],row[4],row[8]])
		rows.set_item_metadata(index,row)
	if rows.item_count:
		rows.select(0)
		select(0)

func display_team():
	page = "members"
	selected = {}
	decision = {}
	title.hide()
	rows.show()
	rows.clear()
	member_actions()
	submit.hide()
	var master := ""
	var vice := ""
	for row in roster[7]:
		if row[4]==1:
			master = row[2]
		elif row[4]==2:
			vice = row[2]
		var rank:String = {0:"Thành viên",1:"Tộc trưởng",2:"Tộc phó"}.get(row[4],"Không rõ")
		var index := rows.add_item("%s   •   %s   •   Cấp %d   •   %s"%[row[2],rank,row[5],"ONLINE" if row[7]==1 else "OFFLINE"])
		rows.set_item_metadata(index,row)
	summary.text = "%s      Tộc trưởng %s      Tộc phó %s"%[roster[2],master,vice]
	message.text = "%s\nĐiểm %d      Quỹ %d      Vượt ải %d/2"%[roster[5],roster[4],roster[10],roster[11]]

func reset_actions():
	for child in controls.get_children():
		controls.remove_child(child)
		child.queue_free()

func option(caption:String,action:String,rank:=0):
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(91,50)
	controls.add_child(button)
	button.pressed.connect(func(): choose(action,rank))

func member_actions():
	reset_actions()
	if authority in [1,2]:
		option("Đơn xin","requests")
		option("Tôn chỉ","notice")
		option("Yêu cầu","condition")
		if selected and selected[1]!=actor and (authority==2 or selected[4]!=1):
			option("Bổ nhiệm","ranks")
			option("Trục xuất","kick")
	if authority!=1 and roster[7]:
		option("Rời tộc","quit")

func choose(action:String,rank:=0):
	page = action
	reset_actions()
	match action:
		"requests":
			rows.clear()
			selected = {}
			message.text = "Không có dữ liệu!" if not roster[9] else "Đơn xin gia nhập"
			for row in roster[9]:
				var index := rows.add_item("%s     Cấp %d     Uy danh %d"%[row[3],row[6],row[7]])
				rows.set_item_metadata(index,row)
			if rows.item_count:
				rows.select(0)
				select(0)
				option("Duyệt","admit")
				option("Từ chối","deny")
		"notice","condition":
			rows.hide()
			title.show()
			title.placeholder_text = "Tôn chỉ" if page=="notice" else "Yêu cầu gia nhập"
			title.text = roster[5 if page=="notice" else 6]
			message.text = title.placeholder_text
			submit.text = "Lưu"
			submit.show()
		"ranks":
			rows.hide()
			message.text = "Bổ nhiệm %s"%selected[2]
			if authority==1:
				option("Tộc trưởng","appoint",1)
				option("Tộc phó","appoint",2)
			option("Thành viên","appoint")
		_:
			rows.hide()
			decision = {"action":action,"rank":rank}
			if action=="quit":
				message.text = "Xác nhận thoát khỏi gia tộc?"
			elif action in ["admit","deny"]:
				decision.id = selected[2]
				message.text = "Xác nhận %s đơn của %s?"%["duyệt" if action=="admit" else "từ chối",selected[3]]
			else:
				decision.id = selected[1]
				var label:String = ["Thành viên","Tộc trưởng","Tộc phó"][rank]
				message.text = "Xác nhận trục xuất %s?"%selected[2] if action=="kick" else "Xác nhận bổ nhiệm %s thành %s?"%[selected[2],label]
			submit.text = "Đồng ý"
			submit.show()
