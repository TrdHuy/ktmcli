extends Control

const Contact = preload("contact_row.gd")
const SpriteButton = preload("sprite_button.gd")
const TAB_IMAGES := [["Btn_Haohuu","Btn_Haohuu_Active"],["Btn_Chan","Btn_Chan_Active"],["btn_kethu","btn_kethu_active"]]
var portraits := {}
var textures := {}
var pending = preload("friend_requests.gd").new()
var total := 0
var popup = preload("contact_menu.gd").new()
var launch := Button.new()
var panel := Panel.new()
var lines := VBoxContainer.new()
var heading := Label.new()
var tabs := []
var events := []
var kind := 0
var page := 1
var data := {}
var shown := []                                             # các liên hệ của trang đang mở
var factions := {}
var back := SpriteButton.new()
var forward := SpriteButton.new()
# Khung dựng từ prefab. null khi gói nội dung chưa có bảng này, lúc đó dùng bảng vẽ bằng code.
var window:Control

func button(parent:Control,caption:String,node:Button=Button.new()) -> Button:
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
	var group := ButtonGroup.new()
	for text in ["Hảo hữu","Chặn","Kẻ thù"]:
		var tab := SpriteButton.new()
		var pair:Array = TAB_IMAGES[tabs.size()]
		button(panel,text,tab)
		tab.configure(pair[0],pair[1],group)
		tab.toggled.connect(tab_changed.bind(tabs.size()))
		tab.position = Vector2(26+152*tabs.size(),22)
		tabs.append(tab)
	var requests := button(panel,"Lời mời")
	requests.pressed.connect(select.bind(3))
	requests.position = Vector2(26+152*tabs.size(),22)
	tabs.append(requests)
	var close := button(panel,"Đóng")
	close.pressed.connect(panel.hide)
	close.position = Vector2(727,22)
	panel.add_child(lines)
	lines.position = Vector2(27,97)
	lines.add_theme_constant_override("separation",11)
	button(panel,"Trang trước",back)
	back.configure("Btn_Prev","Btn_Prev_Disable")
	back.pressed.connect(turn.bind(-1))
	button(panel,"Trang sau",forward)
	forward.configure("Btn_Next","Btn_Next_Disable")
	forward.pressed.connect(turn.bind(1))
	back.position = Vector2(27,492)
	forward.position = Vector2(727,492)
	panel.add_child(heading)
	heading.position = Vector2(422,505)
	panel.add_child(pending)
	panel.visibility_changed.connect(pending.hide)
	pending.accept.pressed.connect(answer.bind(true))
	pending.reject.pressed.connect(answer.bind(false))

# Đổi sang khung dựng từ prefab. Bảng cũ thôi hiện, chỉ giữ trạng thái. Tab "Lời mời" của bảng cũ là khung mà bản Unity
# mở bằng nút "Kết Bạn Nhanh".
func dress(layout:Dictionary,kit=null):
	if window or layout.is_empty():
		return
	var next := preload("friends_window.gd").new()
	next.ink(kit)
	if not next.build(layout):
		push_warning("Bố cục bảng Hảo Hữu trong gói nội dung thiếu phần cần dùng, giữ bảng cũ")
		next.free()
		return
	window = next
	for node in panel.get_children():
		node.hide()
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	panel.add_child(window)
	for i in window.TABS.size():
		window.press(window.TABS[i]).pressed.connect(select.bind(i))
	window.press(window.CLOSE).pressed.connect(panel.hide)
	window.press(window.QUICK).pressed.connect(select.bind(3))
	window.press(window.BACK).pressed.connect(turn.bind(-1))
	window.press(window.FORWARD).pressed.connect(turn.bind(1))
	window.tapped.connect(func(slot,point): popup.open(point,window.size,shown[slot]))
	pending.dress(window)
	pending.accept.pressed.connect(answer.bind(true))
	pending.reject.pressed.connect(answer.bind(false))
	popup.dress(window)
	if size:
		layout(size)

func layout(view:Vector2):
	size = view
	if window:
		panel.size = view
		window.layout(view)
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
		for i in TAB_IMAGES.size():
			tabs[i].bind_images(images)
		setup_pager(back,images,27)
		setup_pager(forward,images,727)
		panel.show()
		select(0)
	elif panel.visible:
		if update_contacts:
			refresh()
		if pending.visible and update_pending:
			pending.show_list(data.requests,factions)

func setup_pager(command:SpriteButton,images:Dictionary,left:float):
	command.bind_images(images)
	# The atlas has compact arrows, the text fallback needs the full slot.
	var compact := command.normal_image!=null and command.alternate_image!=null
	command.clip_text = compact
	command.custom_minimum_size = Vector2(52,48) if compact else Vector2(135,48)
	command.size = command.custom_minimum_size
	command.position.x = left+(135-command.size.x)/2

func answer(allow:bool):
	if not panel.visible or not pending.visible:
		return
	var event:Dictionary = pending.reply(allow)
	if event and data.requests.has(pending.selected):
		dispatch(event)

func tab_changed(active:bool,index:int):
	if active:
		select(index)

func select(index:int):
	if index==3:
		popup.hide()
		pending.show_list(data.requests,factions)
		return
	if not tabs[index].button_pressed:
		tabs[index].button_pressed = true                    # gọi lại select() qua tab_changed()
		return
	kind = index
	page = 1
	if window:
		window.show_tab(kind)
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
	page = mini(maxi(1,page),total)
	heading.text = "%d/%d"%[page,total]
	back.disabled = page<=1
	forward.disabled = page==total
	shown = page_rows(rows,page).slice(0,6)
	for row in shown:
		var bar := HBoxContainer.new()
		lines.add_child(bar)
		var contact := Contact.new()
		bar.add_child(contact)
		contact.display(row,factions,photo(row.get(14,0)))
		contact.pressed.connect(tap.bind(row,contact))
	if window:
		window.show_page(lines.get_children().map(func(bar):
			var entry:Contact = bar.get_child(0)
			return {"name":entry.title.text,"school":entry.school.text,"color":entry.school.get_theme_color("font_color"),
				"level":entry.level.text,"online":shown[bar.get_index()].get(6,0)==1,"face":entry.face.texture}),
			heading.text,not back.disabled,not forward.disabled)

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
				if window:
					window.show_face(line.get_index(),image)

func tap(row:Dictionary,person:Contact):
	var position_in_panel := panel.get_global_transform().affine_inverse() * (person.get_global_transform() * person.point)
	popup.open(position_in_panel,panel.size,row)
