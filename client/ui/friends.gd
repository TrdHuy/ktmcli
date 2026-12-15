extends Control

const Contact = preload("res://ui/contact_row.gd")
var portraits := {}
var textures := {}
var pending = preload("res://ui/friend_requests.gd").new()
var total := 0
var popup = preload("res://ui/contact_menu.gd").new()
var launch := Button.new()
var panel := Panel.new()
var lines := VBoxContainer.new()
var heading := Label.new()
var tabs := []
var events := []
var kind := 0
var page := 1
var data := {}
var factions := {}
var back:Button
var forward:Button

func button(parent:Control,caption:String) -> Button:
	var node := Button.new()
	parent.add_child(node)
	node.text = caption
	node.custom_minimum_size = Vector2(135,48)
	return node

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	add_child(launch)
	launch.position = Vector2(930,130)
	launch.size = Vector2(126,45)
	launch.text = "Hảo hữu"
	launch.pressed.connect(func(): events.append({"op":"friends","action":"list"}))
	add_child(panel)
	panel.add_child(popup)
	panel.visibility_changed.connect(popup.hide)
	panel.hide()
	panel.size = Vector2(890,564)
	for text in ["Hảo hữu","Chặn","Kẻ thù","Lời mời"]:
		var tab := button(panel,text)
		tab.pressed.connect(select.bind(tabs.size()))
		tab.position = Vector2(26+152*tabs.size(),22)
		tabs.append(tab)
	var close := button(panel,"Đóng")
	close.pressed.connect(panel.hide)
	close.position = Vector2(727,22)
	panel.add_child(lines)
	lines.position = Vector2(27,97)
	lines.add_theme_constant_override("separation",11)
	back = button(panel,"Trang trước")
	back.pressed.connect(turn.bind(-1))
	forward = button(panel,"Trang sau")
	forward.pressed.connect(turn.bind(1))
	back.position = Vector2(27,492)
	forward.position = Vector2(727,492)
	panel.add_child(heading)
	heading.position = Vector2(422,505)
	panel.add_child(pending)
	panel.visibility_changed.connect(pending.hide)
	pending.accept.pressed.connect(answer.bind(true))
	pending.reject.pressed.connect(answer.bind(false))

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func receive(view:Dictionary,schools:Dictionary,faces:Dictionary={},images:Dictionary={}):
	portraits = faces
	textures = images
	var update_contacts:bool = data.get("contacts",[]) != view.contacts
	var update_pending:bool = data.get("requests",[]) != view.requests
	data = view
	factions = schools
	tabs[3].text = "Lời mời (%d)"%data.requests.size()
	if data.open and not panel.visible:
		panel.show()
		select(0)
	elif panel.visible:
		if update_contacts:
			refresh()
		if pending.visible and update_pending:
			pending.show_list(data.requests,factions)

func answer(allow:bool):
	if not panel.visible or not pending.visible:
		return
	var event:Dictionary = pending.reply(allow)
	if event and data.requests.has(pending.selected):
		dispatch(event)

func select(index:int):
	if index==3:
		popup.hide()
		pending.show_list(data.requests,factions)
		return
	kind = index
	page = 1
	refresh(true)

func turn(step:int):
	page += step
	draw_page(filtered())

func dispatch(event:Dictionary):
	events.append(event)

static func page_rows(rows:Array,number:int) -> Array:
	var start := (number-1)*6
	if start<0:
		return []
	# Unity uses GetRange(start, count), including the -1 in its count.
	var count := mini(rows.size(),number*6-1)
	if start+count>rows.size():
		return []
	return rows.slice(start,start+count)

func filtered() -> Array:
	return data.contacts.filter(func(r): return r[10]==kind)

func refresh(changing_tab:bool=false):
	var rows := filtered()
	# Unity only subtracts the empty last page on tab selection.
	total = ceili(rows.size()/6.0) if changing_tab else floori(rows.size()/6.0)+1
	draw_page(rows)

func draw_page(rows:Array):
	popup.hide()
	for child in lines.get_children():
		lines.remove_child(child)
		child.queue_free()
	for i in tabs.size():
		tabs[i].disabled = i==kind
	page = mini(maxi(1,page),total)
	heading.text = "%d/%d"%[page,total]
	back.disabled = page<=1
	forward.disabled = page==total
	for row in page_rows(rows,page).slice(0,6):
		var bar := HBoxContainer.new()
		lines.add_child(bar)
		var contact := Contact.new()
		bar.add_child(contact)
		contact.display(row,factions,photo(row.get(14,0)))
		contact.pressed.connect(tap.bind(row,contact))

func photo(id:int) -> Texture2D:
	var key:String = portraits.get(str(id),{}).get("SpriteName","")
	return textures.get(key)

func portrait(id:int,avatar:int):
	if not panel.visible:
		return
	var image := photo(avatar)
	if image:
		for line in lines.get_children():
			var contact:Contact = line.get_child(0)
			if contact.role==id:
				contact.face.texture = image

func tap(row:Dictionary,person:Contact):
	var position_in_panel := panel.get_global_transform().affine_inverse() * (person.get_global_transform() * person.point)
	popup.open(position_in_panel,panel.size,row)
