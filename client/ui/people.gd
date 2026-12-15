extends Control

const RANKS := {0:"Cấp độ",1:"Tài phú",3:"Võ Lâm",4:"Liên đấu",5:"Uy danh",12:"Thiên Vương",11:"Thiếu Lâm",
	17:"Cái Bang",18:"Thiên Nhẫn",15:"Nga My",16:"Thúy Yên",22:"Đoàn Thị",19:"Võ Đang",20:"Côn Lôn",
	14:"Ngũ Độc",21:"Minh Giáo",13:"Đường Môn"}
var events := []
var panel := Panel.new()
var title := Label.new()
var name_input := LineEdit.new()
var submit := Button.new()
var filter := OptionButton.new()
var results := VBoxContainer.new()
var footer := Label.new()
var page := 1
var pages := 1
var back := Button.new()
var next := Button.new()
var me := 0
var affiliation := [0,0,0,0]
var team_id := -1
var tab := ""
var names := {}
var launch := HBoxContainer.new()

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	launch.position = Vector2(165,130)
	add_child(launch)
	action(launch,"Tìm người","search")
	action(launch,"Xếp hạng","rank")
	add_child(panel)
	panel.hide()
	panel.size = Vector2(860,568)
	var close := action(panel,"Đóng","close")
	title.add_theme_font_size_override("font_size",21)
	name_input.placeholder_text = "Tên người chơi"
	submit.text = "Tìm"
	submit.pressed.connect(choose.bind("find",{}))
	back.text = "Trang trước"
	next.text = "Trang sau"
	back.pressed.connect(turn.bind(-1))
	next.pressed.connect(turn.bind(1))
	var scroll := ScrollContainer.new()
	scroll.add_child(results)
	results.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for row in [[title,20,20,170,44],[name_input,202,20,312,48],[filter,202,20,312,48],
			[submit,530,20,110,48],[close,712,20,126,48],[scroll,20,86,820,392],
			[footer,168,491,524,50],[back,20,491,144,50],[next,696,491,144,50]]:
		if row[0]!=close:
			panel.add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	for key in RANKS:
		filter.add_item(RANKS[key],key)
	filter.item_selected.connect(change_rank)

func action(parent:Control,text:String,op:String,data:Dictionary={}) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(116,45)
	parent.add_child(b)
	b.pressed.connect(choose.bind(op,data))
	return b

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func clear():
	for node in results.get_children():
		results.remove_child(node)
		node.queue_free()
	footer.text = ""

func change_rank(_index:int):
	page = 1
	pages = 1
	query()

func turn(step:int):
	if page+step>=1 and page+step<=pages:
		page += step
		query()

func query():
	clear()
	next.disabled = true
	back.disabled = true
	events.append({"op":"people","action":"rank","type":filter.get_selected_id(),"page":page})

func choose(op:String,data:Dictionary):
	match op:
		"close":
			panel.hide()
			clear()
		"search","rank":
			clear()
			tab = op
			panel.show()
			title.text = "Tìm người chơi" if op=="search" else "Xếp hạng"
			name_input.visible = op=="search"
			submit.visible = op=="search"
			for button in [filter,back,next]:
				button.visible = op=="rank"
			if op=="rank":
				filter.select(0)
				change_rank(0)
		"find":
			if name_input.text.is_empty():
				footer.text = "Hãy nhập tên người chơi để tìm kiếm!"
			else:
				events.append({"op":"people","action":"find","name":name_input.text})
		"private":
			panel.hide()
			events.append({"op":"whisper","name":data[3]})
		"fight":
			events.append({"op":"fight","role":data[2],"name":data[3],"points":data.get(30,0)})
		"recruit","apply":
			events.append({"op":"guild","action":op,"id":data[2],"guild":data.get(35,0)})
		"ask":
			events.append({"op":"friends","action":"ask","role":data[2]})
		"trade":
			events.append({"op":"trade","action":1,"role":data[2]})
		"duel":
			events.append({"op":"duel","role":data[2]})
		"block","enemy":
			events.append({"op":"friends","action":"add","role":data[2],"name":data[3],"kind":1 if op=="block" else 2})
		"invite","request":
			events.append({"op":"team","action":op,"other":data[2]})
		"location","info","equipment":
			events.append({"op":"people","action":op,"role":data[2]})
		"details":
			details(data)

func add_line(text:String):
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(0,40)
	results.add_child(label)

func details(row:Dictionary):
	clear()
	add_line("%s · Cấp %d · %s"%[row[3],row[7],row[36] if row[36] else ""])
	var bar := HBoxContainer.new()
	results.add_child(bar)
	action(bar,"Mật","private",row)
	action(bar,"Vị trí","location",row)
	action(bar,"Trang bị","equipment",row)
	var relations := HBoxContainer.new()
	results.add_child(relations)
	action(relations,"Chặn","block",row)
	action(relations,"Kẻ thù","enemy",row)
	action(relations,"Thách đấu","duel",row)
	action(relations,"Tuyên chiến","fight",row)
	action(relations,"Kết bạn","ask",row)
	action(relations,"Giao dịch","trade",row)
	var relation := guild_action(affiliation,row)
	if relation:
		action(results,"Mời vào bang" if relation=="recruit" else "Xin vào bang",relation,row)
	if team_id==-1 and row[22]!=-1:
		action(bar,"Xin vào đội","request",row)
	if team_id!=-1 and row[22]==-1:
		action(bar,"Mời vào đội","invite",row)

func receive(code:int,row:Dictionary):
	match code:
		50065:
			choose("search",{})
			for item in row[1]:
				if item[2]!=me:
					action(results,"%s · Cấp %d"%[item[3],item[7]],"details",item)
		50066:
			if panel.visible:
				var map:Dictionary = names.get(str(row[24]),{})
				footer.text = "%s  %s (%d, %d)"%[row[3],map.get("Name",""),row[8],row[9]]
		50099:
			choose("search",{})
			details(row)
		50076:
			if not panel.visible or tab!="rank" or filter.get_selected_id()!=row[2]:
				return
			clear()
			pages = ceili(row[3]/10.0)
			back.disabled = page<=1
			next.disabled = page>=pages
			footer.text = "%d / %d"%[page,pages]
			for item in row[1]:
				action(results,"%d · %s · Cấp %d · %d"%[item[8],item[3],item[6],item[7]],"info",item)

func show_gear(name:String,items:Array):
	choose("search",{})
	title.text = name
	for item in items:
		add_line(item.name)

static func guild_action(mine:Array,other:Dictionary) -> String:
	if mine[0]>0 and mine[1]==1 and other.get(35,0)<=0 and other.get(38,0)>0 and other.get(41,0)==1:
		return "recruit"
	if mine[0]<=0 and mine[2]>0 and mine[3]==1 and other.get(35,0)>0 and other.get(40,0)==1:
		return "apply"
	return ""
