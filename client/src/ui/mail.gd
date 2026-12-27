extends Control

const Spans = preload("name_spans.gd")
var launch := Button.new()
var panel := Panel.new()
var rows = preload("mail_rows.gd").new()
const ItemBox = preload("item_box.gd")
const Markup = preload("markup.gd")
const Family = preload("family.gd")
var subject := Label.new()
var sender := Label.new()
var message := RichTextLabel.new()
var funds := Label.new()
var attachments := ScrollContainer.new()
var slots := HBoxContainer.new()
var textures := {}
var close := Button.new()
var claim := Button.new()
var remove := Button.new()
var selected := 0
var events := []
# Khung dựng từ prefab. null khi gói nội dung chưa có bảng này, lúc đó dùng bảng vẽ bằng code.
var window:Control

func button(node:Button,caption:String,point:Vector2,action:String):
	panel.add_child(node)
	node.position = point
	node.size = Vector2(150,50)
	node.text = caption
	node.pressed.connect(ask.bind(action))

func ask(action:String):
	var node := claim if action=="claim" else remove
	if panel.visible and selected and not node.disabled:
		events.append({"op":"mail","action":action,"id":selected})

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	add_child(launch)
	launch.position = Vector2(1060,180)
	launch.size = Vector2(126,45)
	launch.text = "Thư"
	launch.pressed.connect(func(): events.append({"op":"mail","action":"list","refresh":panel.visible}))
	add_child(panel)
	panel.hide()
	panel.size = Vector2(800,480)
	panel.add_child(close)
	close.position = Vector2(654,12)
	close.size = Vector2(126,45)
	close.text = "Đóng"
	close.pressed.connect(dismiss)
	var heading := Label.new()
	panel.add_child(heading)
	heading.position = Vector2(24,20)
	heading.text = "Hộp thư"
	panel.add_child(rows)
	rows.position = Vector2(20,70)
	rows.size = Vector2(280,385)
	for row in [[subject,70],[sender,101],[funds,260]]:
		var label:Label = row[0]
		panel.add_child(label)
		label.position = Vector2(320,row[1])
		label.size = Vector2(460,30)
		label.clip_text = true
	subject.add_theme_font_size_override("font_size",20)
	sender.add_theme_color_override("font_color",Color("70fffd"))
	funds.add_theme_font_size_override("font_size",14)
	funds.add_theme_color_override("font_color",Color("ffda72"))
	panel.add_child(message)
	message.bbcode_enabled = true
	message.position = Vector2(320,140)
	message.size = Vector2(460,252)
	panel.add_child(attachments)
	attachments.position = Vector2(320,294)
	attachments.size = Vector2(460,100)
	attachments.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	attachments.add_child(slots)
	attachments.hide()
	button(claim,"Nhận tất cả",Vector2(320,408),"claim")
	button(remove,"Xóa thư",Vector2(630,408),"delete")

# Đổi sang khung dựng từ prefab. Danh sách và chữ cũ thôi hiện, chỉ giữ trạng thái.
func dress(layout:Dictionary,kit=null):
	if window or layout.is_empty():
		return
	var next := preload("mail_window.gd").new()
	next.ink(kit)
	if not next.build(layout):
		push_warning("Bố cục bảng Hộp Thư trong gói nội dung thiếu phần cần dùng, giữ bảng cũ")
		next.free()
		return
	window = next
	for node in panel.get_children():
		node.hide()
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	panel.add_child(window)
	window.seat_message(message)
	window.seat_goods(attachments,slots)
	claim = window.press(window.CLAIM)
	claim.pressed.connect(ask.bind("claim"))
	remove = window.press(window.REMOVE)
	remove.pressed.connect(ask.bind("delete"))
	window.press(window.CLOSE).pressed.connect(dismiss)
	window.picked.connect(func(id): read(id,rows.entries[id].card))
	clear_detail()
	if size:
		layout(size)

func layout(view:Vector2):
	size = view
	if window:
		panel.size = view
		window.layout(view)
	panel.position = (view-panel.size)/2

func read(id:int,card:Button):
	if panel.visible and rows.entries.has(id) and rows.entries[id].card==card:
		events.append({"op":"mail","action":"read","id":id})

func dismiss():
	panel.hide()
	selected = 0
	rows.display([],0)
	show_rows([])
	clear_detail()

func receive(state:Dictionary):
	# Only a list packet can create a mailbox. Late detail or claim packets
	# still update the network records after the player closes this window.
	var opening:bool = not panel.visible
	if opening:
		if not state.open:
			return
		rows.scroll_vertical = 0
		if window:
			window.scroller(window.LIST).scroll_vertical = 0
		panel.show()
	selected = 0 if opening and not state.get("detail",true) else state.selected
	for row in state.letters:
		if not rows.entries.has(row[1]):
			var entry:Dictionary = rows.make_entry(row[1])
			entry.card.pressed.connect(read.bind(row[1],entry.card))
	rows.display(state.letters,selected)
	show_rows(state.letters)
	clear_detail()
	# Rebuilding the list restores its highlight, but only a read or
	# attachment reply populates the detail pane again.
	if not state.get("detail",true):
		return
	for row in state.letters:
		if row[1]!=selected:
			continue
		subject.text = row[11]
		sender.text = "Người gửi: "+Spans.plain(row[3])
		message.text = Markup.colors(row[12])
		if window and window.kit:
			message.text = window.kit.on_paper(message.text)
		remove.disabled = false
		if not window:
			message.scroll_to_line(0)
			message.size.y = 114 if row[10]==1 else 252
		if row[10]==1:
			funds.text = state.get("money","")
			claim.disabled = row[13]<=0 and row[14]<=0 and not row[15]
			for goods in state.get("attachments",[]):
				add_attachment(goods)
		if window:
			var paid:bool = row[10]==1
			window.show_letter(row[11],row[3],Family.money(row[13]) if paid else "",Family.money(row[14]) if paid else "")
		break

# Danh sách thư trên khung mới lấy từ các dòng đã dựng của mail_rows.gd để ngày giờ chỉ đọc một lần.
func show_rows(letters:Array):
	if not window:
		return
	window.show_letters(letters.map(func(row):
		var entry:Dictionary = rows.entries[row[1]]
		return {"id":row[1],"title":row[11],"sender":Spans.plain(row[3]),"date":entry.date.text.trim_suffix(" -"),"clock":entry.clock.text,"read":row[8]==1}),selected)

func clear_detail():
	subject.text = ""
	sender.text = ""
	message.text = ""
	funds.text = ""
	for cell in slots.get_children():
		slots.remove_child(cell)
		cell.queue_free()
	attachments.scroll_horizontal = 0
	attachments.hide()
	claim.disabled = true
	remove.disabled = true
	if window:
		window.show_letter("","","","")

func add_attachment(goods:Dictionary):
	var cell:ItemBox = window.make_item() if window else ItemBox.new()
	slots.add_child(cell)
	cell.display(goods,textures,false)
	cell.tooltip_text = "%s × %d"%[goods.name,goods.count]
	cell.add_theme_color_override("font_color",goods.color)
	cell.pressed.connect(inspect.bind(cell))
	attachments.show()

func inspect(cell:ItemBox):
	if panel.visible and cell in slots.get_children() and cell.entry.has("source"):
		events.append({"op":"inspect_item","row":cell.entry.source})
