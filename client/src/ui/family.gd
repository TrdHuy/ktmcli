extends Control

const Spans = preload("name_spans.gd")
const Rows = preload("family_rows.gd")
var launch := Button.new()
var summary := Label.new()
var roster := {}
var factions := {}
var controls := Control.new()
var info = preload("family_frame.gd").new()
var drafts := {}
var view_size := Vector2(1280,720)
var authority := 0
var actor := 0
var page := ""
var popup := preload("decision_popup.gd").new()
var panel := Panel.new()
var rows := Rows.new()
var entries := []
var message := Label.new()
var creator := LineEdit.new()
var editor := preload("family_editor.gd").new()
var title:
	get: return editor if editor.visible else creator
var submit := Button.new()
var cancel := Button.new()
var close := Button.new()
var events := []
var selected := {}
var joined := false
var request_state := ""
var member_id := -1
var applicant_id := -1

# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd. Khung lớn là bảng của gia tộc mình, khung nhỏ để tạo và xin vào.
const ART := ["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/khung_noi_dung","chung/dau_muc","chung/dong_ds",
	"chung/dong_ds_chon","chung/o_nhap","chung/nut_dong","chung/nut_chinh","chung/nut_phu","chung/nut_khoa","chung/nut_nguy_hiem",
	"xa-hoi/gia_huy","xa-hoi/ton_chi"]
var kit = null
var small:Control                                           # nền của khung nhỏ

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	small = Control.new()
	panel.add_child(small)
	panel.move_child(small,0)
	small.mouse_filter = MOUSE_FILTER_IGNORE
	kit.ground(small,"Gia Tộc",Rect2(-20,-62,840,562))
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	panel.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	info.dress(kit)
	rows.kit = kit
	kit.entry(creator,27)
	kit.write(summary,kit.TITLE,28,kit.ACCENT)
	for state in ["normal","focus","read_only"]:
		editor.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	editor.add_theme_font_override("font",kit.font(kit.TEXT))
	editor.add_theme_font_size_override("font_size",33)
	for key in ["font_color","caret_color"]:
		editor.add_theme_color_override(key,kit.INK)
	editor.add_theme_color_override("font_placeholder_color",Color(kit.INK,0.5))
	configure(info.visible)

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(670,180)
	launch.size = Vector2(126,45)
	launch.text = "Gia tộc"
	launch.pressed.connect(func(): events.append({"op":"family","action":"open"}))
	add_child(panel)
	add_child(popup)
	popup.dialog.accept.pressed.connect(accept_decision)
	panel.hidden.connect(popup.close)
	panel.hide()
	panel.add_child(info)
	info.hide()
	for key in ["notice","condition","requests"]:
		info.commands[key].pressed.connect(choose.bind(key))
	info.commands.cancel.pressed.connect(back)
	controls.mouse_filter = MOUSE_FILTER_IGNORE
	for child in [rows,message,creator,editor,submit,cancel,summary,controls,close]:
		panel.add_child(child)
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
	editor.position = Vector2(548,211)
	editor.size = Vector2(964,554)
	editor.add_theme_font_size_override("font_size",27)
	editor.hide()
	submit.position = Vector2(580,410)
	submit.size = Vector2(200,50)
	submit.pressed.connect(apply)
	cancel.position = Vector2(20,410)
	cancel.size = Vector2(180,50)
	cancel.pressed.connect(back)
	layout(view_size)

func layout(view:Vector2):
	view_size = view
	panel.size = info.size if info.visible else Vector2(800,480)
	panel.scale = Vector2.ONE*minf(view.x/1920.0,view.y/1080.0) if info.visible else Vector2.ONE
	panel.position = (view-panel.size*panel.scale)/2

func configure(active:bool):
	info.visible = active
	summary.visible = not active
	cancel.show()
	message.show()
	layout(view_size)
	if kit:
		close.icon = null                                    # hình cũ không giữ nút cao hơn cỡ mới
	close.position = Vector2(1505,16) if active else Vector2(680,10)
	close.size = Vector2(64,64) if active else Vector2(100,46)
	rows.position = Vector2(509,241) if active else Vector2(20,62)
	rows.scale = Vector2.ONE*1.36 if active else Vector2.ONE
	rows.size = Vector2(766,433) if active else Vector2(760,240)
	message.position = Vector2(548,405) if active else Vector2(20,310)
	message.size = Vector2(960,150) if active else Vector2(760,90)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if active else HORIZONTAL_ALIGNMENT_LEFT
	message.add_theme_font_size_override("font_size",27 if active else 16)
	cancel.position = Vector2(525,865) if active else Vector2(20,410)
	cancel.size = Vector2(170,60) if active else Vector2(180,50)
	submit.position = Vector2(1366,865) if active else Vector2(580,410)
	submit.size = Vector2(170,60) if active else Vector2(200,50)
	if kit:
		small.visible = not active
		kit.write(message,kit.TEXT,32 if active else 22,kit.INK)
		if not active:
			for pair in [[close,"close"],[cancel,"back"],[submit,"save"]]:
				info.skin(pair[0],pair[1])
	elif not active:
		for button in [close,cancel,submit]:
			info.skin(button,"")

func remember():
	if editor.visible and page in ["notice","condition"]:
		drafts[page] = editor.text

func section(mode:String):
	page = mode
	info.show_page(mode)
	cancel.visible = mode!="members"
	message.visible = mode not in ["members","notice","condition","requests"]
	message.position.y = 775 if mode in ["notice","condition"] else 405
	message.size.y = 60 if mode in ["notice","condition"] else 150
	submit.text = "Lưu" if mode in ["notice","condition"] else "Đồng ý"
	info.skin(submit,"save" if mode in ["notice","condition"] else "admit")


func dismiss():
	if roster or page=="list":
		events.append({"op":"family","action":"close"})
	roster = {}
	drafts.clear()
	selected = {}
	panel.hide()

func back():
	if popup.dialog.visible:
		popup.close()
		return
	remember()
	if roster and page!="members":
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
		if mode!="list" and info.sheet:
			var current := StyleBoxTexture.new()
			current.texture = info.part(Rect2(0,1680,1041,55))
			row.add_theme_stylebox_override("pressed",current)
			row.add_theme_stylebox_override("hover_pressed",current)
		row.pressed.connect(select.bind(i))

func select(index:int):
	if popup.dialog.visible or index<0 or index>=entries.size() or not rows.visible:
		return
	var entry:Dictionary = entries[index]
	if page=="members" and not can_manage(entry):
		return
	rows.select(index)
	selected = entry
	match page:
		"members":
			member_id = entry[1]
			member_actions()
		"requests":
			applicant_id = entry[2]
			if request_state=="deny":
				request_state = ""
				request_actions()
		"list":
			message.text = selected[5]

func apply():
	if popup.dialog.visible or not panel.visible:
		return
	match page:
		"notice","condition":
			var normalized := editor.normalized()
			if normalized.is_empty():
				message.show()
				message.text = "Chưa nhập tôn chỉ!"
				return
			message.hide()
			events.append({"op":"family","action":page,"title":normalized,"confirmed":true})
		"create":
			events.append({"op":"family","action":"create","title":creator.text})
		"list":
			if joined or selected.is_empty():
				return
			var order := {"op":"family","action":"join","id":selected[1]}
			if selected[7]>=30:
				# The driver emits the full-family notice without sending a request.
				events.append(order)
				return
			var tag := "[%s]"%selected[2]
			popup.confirm("Thông báo","Xác nhận xin vào gia tộc %s không?"%tag,order,[[tag,"ffff00"]])

func accept_decision():
	var order := popup.confirmed()
	if not order or not panel.visible:
		return
	match order.action:
		"join":
			if page=="list" and not joined and selected.get(1)==order.id:
				events.append(order)
		"quit":
			if authority!=1 and roster and roster[7]:
				events.append(order)
				dismiss()
		"admit","deny":
			if page=="requests" and authority in [1,2] and not request_state and selected.get(2)==order.id:
				events.append(order)
				request_state = order.action
				show_requests(order.id)
		"kick","appoint":
			if can_manage(selected) and selected[1]==order.id:
				events.append(order)
				display_team()

func receive(state:Dictionary,schools:Dictionary={},sheet:Texture2D=null):
	if state.mode=="close":
		if page=="create":
			dismiss()
		return
	if state.mode=="create" and page=="create" and panel.visible:
		return
	var incoming:Dictionary = state.get("data",{})
	var update:bool = panel.visible and roster and incoming and roster[1]==incoming[1]
	var previous := page
	if update:
		remember()
	var old_notice:String = roster.get(5,"")
	factions = schools
	roster = incoming
	authority = state.get("rank",0)
	actor = state.get("role",0)
	joined = state.get("member",false)
	panel.show()
	controls.visible = not roster.is_empty()
	configure(controls.visible)
	popup.close()
	message.text = ""
	creator.visible = state.mode=="create"
	if roster:
		if not update:
			member_id = -1
			applicant_id = -1
			drafts = {"notice":roster[5],"condition":roster[6]}
			request_state = ""
		display_summary(sheet)
		if update and authority in [1,2]:
			if request_state=="deny" and state.get("update")==50090:
				request_state = ""
			if previous=="requests":
				show_requests(applicant_id)
				return
			if previous in ["notice","condition"]:
				if previous=="notice" and (old_notice!=roster[5] or state.get("update")==50087):
					editor.text = roster[5]
					drafts.notice = editor.text
				section(previous)
				return
		display_team()
		return
	cancel.text = "Hủy" if creator.visible else "Quay lại"
	editor.hide()
	submit.text = "Tạo gia tộc" if creator.visible else "Xin gia nhập"
	if kit:
		info.skin(submit,"save")
		info.skin(cancel,"back")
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

func display_summary(sheet:Texture2D):
	var master := ""
	var vice := ""
	for row in roster[7]:
		if row[4]==1:
			master = row[2]
		elif row[4]==2:
			vice = row[2]
	info.populate(sheet,[roster[2],master,vice,roster[4],money(roster[10]),"%d/2"%roster[11]],roster[5],authority in [1,2])
	cancel.text = "Quay lại"
	info.skin(close,"close")
	info.skin(cancel,"back")

func display_team():
	selected = {}
	editor.hide()
	submit.hide()
	fill("members",roster[7])
	for i in entries.size():
		if entries[i][1]==member_id and can_manage(entries[i]):
			selected = entries[i]
			rows.select(i)
			break
	member_id = selected.get(1,-1)
	member_actions()
	section("members")

func reset_actions():
	for child in controls.get_children():
		controls.remove_child(child)
		child.queue_free()

func option(caption:String,action:String,rank:=0) -> Button:
	var button := Button.new()
	button.text = caption
	button.size = Vector2(170,60)
	button.add_theme_font_size_override("font_size",25)
	var x:int = {"kick":972,"ranks":1169,"quit":1365,"admit":1365,"deny":1169}.get(action,760+controls.get_child_count()*195)
	button.position = Vector2(x,865)
	info.skin(button,action)
	controls.add_child(button)
	button.pressed.connect(choose.bind(action,rank))
	return button

func can_manage(entry:Dictionary) -> bool:
	# The reference checks inequality with ViceMaster when targeting the master.
	return authority in [1,2] and entry and entry[1]!=actor and (authority==2 or entry[4]!=1)

func member_actions():
	reset_actions()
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
	editor.hide()
	submit.hide()
	fill("requests",roster[9])
	section("requests")
	message.visible = entries.is_empty()
	message.text = "Không có dữ liệu!" if not entries else "Đơn xin gia nhập"
	if entries:
		var index := entries.find_custom(func(entry): return entry[2]==preferred)
		index = maxi(0,index)
		rows.select(index)
		selected = entries[index]
	applicant_id = selected.get(2,-1)
	request_actions()

func choose(action:String,rank:=0):
	if popup.dialog.visible or not panel.visible or not roster or (authority not in [1,2] and action!="quit"):
		return
	if action in ["kick","ranks","appoint"] and not can_manage(selected):
		return
	if action=="appoint" and (page!="ranks" or (rank!=0 and (authority!=1 or rank not in [1,2]))):
		return
	if action in ["admit","deny"]:
		if page!="requests" or request_state:
			return
		if not selected:
			message.show()
			message.text = "Hãy chọn người chơi!" if entries else "Không có dữ liệu!"
			return
	if action=="quit":
		if authority==1:
			return
		if not roster[7]:
			message.show()
			message.text = "Không có dữ liệu!"
			return
	if action in ["quit","admit","deny","kick","appoint"]:
		confirm_action(action,rank)
		return
	remember()
	section(action)
	reset_actions()
	editor.hide()
	rows.hide()
	submit.hide()
	match action:
		"requests":
			show_requests(applicant_id)
		"notice","condition":
			editor.show()
			editor.placeholder_text = "Tôn chỉ" if page=="notice" else "Yêu cầu gia nhập"
			editor.text = drafts[page]
			message.text = editor.placeholder_text
			submit.show()
		"ranks":
			message.text = "Bổ nhiệm %s"%Spans.plain(selected[2])
			if authority==1:
				option(Rows.rank_name(1),"appoint",1)
				option(Rows.rank_name(2),"appoint",2)
			option(Rows.rank_name(0),"appoint")

func confirm_action(action:String,rank:int):
	var order := {"op":"family","action":action,"rank":rank}
	if action=="quit":
		popup.confirm("Thông báo","Xác nhận thoát khỏi gia tộc?",order)
		return
	var applicant := action in ["admit","deny"]
	order.id = selected[2] if applicant else selected[1]
	var tag := "[%s]"%(selected[3] if applicant else selected[2])
	var spans := [[tag,"0ac6ff"]]
	var text:String
	match action:
		"admit","deny":
			text = "Xác nhận %s người chơi %s gia nhập gia tộc?"%["cho" if action=="admit" else "từ chối",tag]
		"kick":
			text = "Xác nhận trục xuất %s khỏi gia tộc?"%tag
		"appoint":
			var title_name := Rows.rank_name(rank)
			text = "Xác nhận bổ nhiệm %s thành %s?"%[tag,title_name]
			spans.append([title_name,"ffa500"])
	popup.confirm("Thông báo",text,order,spans)
