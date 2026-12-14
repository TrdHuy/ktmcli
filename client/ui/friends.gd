extends Control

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

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func receive(view:Dictionary,schools:Dictionary):
	data = view
	factions = schools
	if data.open:
		panel.show()
		select(0)
	elif panel.visible:
		refresh()

func select(index:int):
	kind = index
	page = 1
	refresh()

func turn(step:int):
	page += step
	refresh()

func dispatch(event:Dictionary):
	events.append(event)
	if event.op=="people":
		panel.hide()

static func page_rows(rows:Array,number:int) -> Array:
	var start := (number-1)*6
	if start<0:
		return []
	# Unity uses GetRange(start, count), including the -1 in its count.
	var count := mini(rows.size(),number*6-1)
	if start+count>rows.size():
		return []
	return rows.slice(start,start+count)

func refresh():
	for child in lines.get_children():
		lines.remove_child(child)
		child.queue_free()
	for i in tabs.size():
		tabs[i].disabled = i==kind
	tabs[3].text = "Lời mời (%d)"%data.requests.size()
	var incoming := kind==3
	var rows:Array = data.requests if incoming else data.contacts.filter(func(r): return r[10]==kind)
	var total := ceili(rows.size()/6.0)
	page = mini(maxi(1,page),total)
	heading.text = "%d/%d"%[page,total]
	back.disabled = page<=1
	forward.disabled = page==total
	var visible_rows:Array = rows.slice(maxi(0,(page-1)*6),page*6) if incoming else page_rows(rows,page)
	for row in visible_rows:
		var bar := HBoxContainer.new()
		lines.add_child(bar)
		var person := Label.new()
		var school:Dictionary = factions.get(str(row[5]),{})
		person.custom_minimum_size = Vector2(548,48)
		person.clip_text = true
		person.text = "%s · %s · Cấp %d"%[row[3],school.get("Name",""),row[7] if incoming else row[4]]
		bar.add_child(person)
		if incoming:
			button(bar,"Đồng ý").pressed.connect(dispatch.bind({"op":"friends","action":"add","role":row[2],"name":row[3],"kind":0}))
			button(bar,"Từ chối").pressed.connect(dispatch.bind({"op":"friends","action":"reject","role":row[2]}))
		else:
			person.text += "   [ONL]" if row[6]==1 else "   [OFF]"
			button(bar,"Thông tin").pressed.connect(dispatch.bind({"op":"people","action":"info","role":row[2]}))
			button(bar,"Xóa").pressed.connect(dispatch.bind({"op":"friends","action":"remove","db":row[1]}))
