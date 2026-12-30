extends Control

const Spans = preload("name_spans.gd")
const Applicant = preload("team_applicant.gd")
const Member = preload("team_member.gd")
const SpriteButton = preload("sprite_button.gd")
var mini = preload("mini_team.gd").new()
var launcher := Button.new()
var available := true                                        # không có cửa sổ nào che màn chính
const SEAT := Rect2(266,219,166,80)                          # nút Đội ngũ, khung 2230x1080. Hình thấp hơn vùng chạm, xem hud_dress.gd
var panel := Panel.new()
var list := GridContainer.new()
var roster := HBoxContainer.new()
var previews := []
var tabs := []
var pages := preload("tab_panel.gd").new()
var controls := {}
var actions := HBoxContainer.new()
var members := ScrollContainer.new()
var requests := ScrollContainer.new()
var areas := {}
var cards := {}
var art := TextureRect.new()
var display_order := []
var invitation := CanvasLayer.new()
var dialog := preload("message_box.gd").new()
var shown := {}
var events := []
var state := {}
var me := 0
var selected := -1
var initial_mark := -1
var factions := {}
var faces := {}
var images := {}

# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const ART := ["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_chinh","chung/nut_phu",
	"chung/nut_khoa","chung/nut_nguy_hiem","chung/tab_ngang","chung/tab_ngang_chon","chung/dong_ds","hud/khung_chan_dung","hud/vuong_mien",
	"xa-hoi/the_thanh_vien","xa-hoi/the_thanh_vien_chon","xa-hoi/the_trong"]
var kit = null

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	panel.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	art.hide()
	kit.backdrop(panel,"Tổ Đội",Rect2(0,10,1588,1000))
	kit.symbol(controls.close,"chung/nut_dong",64)
	controls.promote.text = "Nhường đội"                     # chữ in trên nút cũ
	for row in [["create","nut_chinh",32],["leave","nut_nguy_hiem",32],["promote","nut_phu",32],["kick","nut_nguy_hiem",32]]:
		kit.button(controls[row[0]],"chung/"+row[1],row[2],kit.INK if row[1]=="nut_phu" else kit.CREAM)
	for tab in tabs:
		kit.write(tab,kit.TITLE,30)
		tab.colors(kit.INK,kit.ACCENT)
		tab.wear([kit.box("chung/tab_ngang"),kit.box("chung/tab_ngang_chon")])
	for cell in roster.get_children():
		cell.dress(kit)

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(launcher)
	launcher.size = SEAT.size
	launcher.text = "Đội ngũ"
	launcher.pressed.connect(choose.bind("info",-1))
	add_child(mini)
	mini.manage.pressed.connect(choose.bind("info",-1))
	add_child(panel)
	panel.size = Vector2(1588,999)
	panel.hide()
	panel.hidden.connect(clear_roster)
	panel.add_child(art)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = MOUSE_FILTER_IGNORE
	art.size = panel.size
	var close = button(panel,"Đóng","Btn_Close","close")
	close.position = Vector2(1506,18)
	close.size = Vector2(64,64)
	for entry in [["Thành viên","Btn_ThanhVien","Btn_ThanhVien_Active"],["Xin vào đội","Btn_xinvaodoi","Btn_xinvaodoi_active"]]:
		var tab := SpriteButton.new()
		tab.configure("team_"+entry[1],"team_"+entry[2],pages)
		tab.text = entry[0]
		tab.position = Vector2(68+230*tabs.size(),100)
		tab.size = Vector2(210,65)
		tab.pressed.connect(select_tab.bind(tabs.size()))
		tab.toggled.connect(tab_changed.bind(tabs.size()))
		panel.add_child(tab)
		tabs.append(tab)
	panel.add_child(members)
	panel.add_child(requests)
	members.position = Vector2(68,182)
	members.size = Vector2(1448,666)
	members.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	members.add_child(roster)
	roster.add_theme_constant_override("separation",20)
	roster.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in 6:
		var cell := Member.new()
		roster.add_child(cell)
		previews.append(cell.preview)
		cell.pressed.connect(pick.bind(cell))
	requests.position = Vector2(68,217)
	requests.size = Vector2(1448,596)
	requests.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	requests.add_child(list)
	list.columns = 2
	list.add_theme_constant_override("h_separation",45)
	list.add_theme_constant_override("v_separation",45)
	panel.add_child(actions)
	actions.position = Vector2(68,891)
	actions.size = Vector2(1448,65)
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation",50)
	button(actions,"Tạo nhóm","Btn_TaoNhom","create")
	button(actions,"Rời nhóm","Btn_RoiNhom","leave")
	button(actions,"Nhường đội trưởng","Btn_NhuongDoi","promote")
	button(actions,"Trục xuất","Btn_TrucXuat","kick")
	select_tab(0)
	invitation.layer = 2
	add_child(invitation)
	invitation.add_child(dialog)
	invitation.visible = is_visible_in_tree()
	visibility_changed.connect(func(): invitation.visible = is_visible_in_tree())
	dialog.accept.pressed.connect(answer)
	dialog.cancel.pressed.connect(answer)

func display_invitation(row:Dictionary):
	if shown==row:
		return
	dialog.dismiss()
	dialog.events.clear()
	shown = row.duplicate()
	if shown:
		var who := "[%s]"%Spans.plain(shown.name)
		dialog.present({1:0,2:0,3:"Mời vào đội",4:"Người chơi %s mời bạn vào nhóm, đồng ý không?"%who,
			5:["1"],"highlights":[[who,"66daf4"]]},true)

func answer():
	if dialog.events:
		choose("accept" if dialog.events.pop_front().accepted else "decline",-1)

func layout(view:Vector2):
	size = view
	launcher.scale = Vector2.ONE*minf(view.x/2230,view.y/1080)
	launcher.position = SEAT.position*launcher.scale
	panel.scale = Vector2.ONE*minf(view.x/1920.0,view.y/1080.0)
	panel.position = (view-panel.size*panel.scale)/2
	dialog.layout(view)

func button(parent:Control,caption:String,key:String,op:String) -> Button:
	var command := SpriteButton.new()
	command.text = caption
	command.configure("team_"+key,"team_"+key)
	command.custom_minimum_size = Vector2(64,64) if op=="close" else Vector2(210,65)
	command.pressed.connect(choose.bind(op,-1))
	parent.add_child(command)
	controls[op] = command
	return command

func clear_roster():
	cards = {}
	selected = -1
	initial_mark = -1
	display_order.clear()
	for cell in roster.get_children():
		cell.clear()

func tab_changed(active:bool,index:int):
	if active:
		select_tab(index)

func select_tab(index:int):
	pages.select(tabs,[members,requests],index)

func pick(cell:Member):
	if not cell.disabled:
		choose("select",cell.role)

func open():
	select_tab(0)
	members.scroll_horizontal = 0
	requests.scroll_vertical = 0
	# The initial toggles are set before the member callbacks are wired.
	# A highlighted card alone does not authorize kick or promotion.
	selected = -1
	initial_mark = state.members.keys()[-1] if state.get("members") else -1
	panel.show()
	refresh(true)
	print("TEAM_PANEL_OPEN")

func choose(op:String,id:int):
	if op=="close":
		panel.hide()
		print("TEAM_PANEL_CLOSED")
		events.append({"op":"team","action":"close","other":-1})
		return
	if op in ["accept","decline"]:
		if not shown:
			return
		events.append({"op":"team","action":op,"other":shown.from,"invitation":shown.serial})
		display_invitation({})
		return
	if op in ["approve","reject"]:
		if not panel.visible or state.is_empty() or state.id==-1 or state.leader!=me:
			return
		if not state.requests.has(id) or state.members.has(id):
			return
	if op=="select":
		if not panel.visible or not display_order.has(id):
			return
		selected = id
		refresh_actions()
		return
	if op in ["promote","kick"]:
		if not panel.visible or selected==me or not display_order.has(selected) or state.leader!=me:
			return
		id = selected
	events.append({"op":"team","action":op,"other":id})

func mini_active(margin:float,board_active:bool) -> bool:
	launcher.position.x = margin+SEAT.position.x*launcher.scale.x
	return mini.layout(margin,visible and available and not board_active and not panel.visible and not dialog.visible,size)

func receive(data:Dictionary,schools:Dictionary={},portraits:Dictionary={},textures:Dictionary={},maps:Dictionary={},looks:Dictionary={}):
	var decorate := not is_same(images,textures)
	factions = schools
	faces = portraits
	images = textures
	areas = maps
	cards = looks
	mini.apply({"id":data.id,"leader":data.leader,"members":data.get("live",data.members)},me,schools,portraits,textures)
	var previous := state
	state = data
	display_invitation(state.invite)
	if data.get("show_team",false) and not panel.visible:
		open()
	elif panel.visible:
		if previous.get("leader")!=state.leader or previous.get("members",{}).size()>state.members.size():
			selected = state.leader
		else:
			for id in state.members:
				if not previous.get("members",{}).has(id):
					selected = id
		refresh(decorate)

func refresh_actions():
	if selected!=-1 or not display_order.has(initial_mark):
		initial_mark = -1
	var marked := selected if selected!=-1 else initial_mark
	for cell in roster.get_children():
		cell.button_pressed = not cell.disabled and cell.role==marked
	var grouped:bool = state.get("id",-1)!=-1
	controls.create.visible = not grouped
	controls.leave.visible = grouped
	var manage:bool = grouped and state.leader==me and selected!=me and display_order.has(selected)
	controls.promote.visible = manage
	controls.kick.visible = manage

func refresh(decorate:=false):
	decorate = decorate and not kit
	if decorate:
		art.texture = images.get("team_Background")
		for button_view in controls.values()+tabs:
			button_view.bind_images(images)
	var people:Dictionary = state.get("members",{})
	display_order = display_order.filter(func(id):return people.has(id))
	for id in people:
		if not display_order.has(id) and display_order.size()<6:
			display_order.append(id)
	if state.get("leader") in display_order:
		display_order.erase(state.leader)
		display_order.push_front(state.leader)
	if not display_order.has(selected):
		selected = -1
	for i in 6:
		var cell:Member = roster.get_child(i)
		if decorate:
			cell.decorate(images)
		if i>=display_order.size():
			if not cell.disabled:
				cell.clear()
			continue
		var id:int = display_order[i]
		var person:Dictionary = people[id]
		var school:Dictionary = factions.get(str(person.faction),{})
		var area:Dictionary = areas.get(str(person.map),{})
		cell.display(id,person,id==state.leader,school,area.get("Name",""),cards.get(id,{}))
	refresh_actions()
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
	if can_review:
		for id in state.requests:
			if state.members.has(id):
				continue
			var applicant:Applicant = waiting.get(id)
			if applicant:
				list.move_child(applicant,-1)
			else:
				applicant = Applicant.new()
				applicant.role = id
				if kit:
					applicant.dress(kit)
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
	cards = {}
	areas = {}
	display_invitation({})
	panel.hide()
	state = {}
	events = []
	selected = -1
