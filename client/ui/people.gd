extends Control

const RankRow = preload("res://ui/ranking_row.gd")
const RankTabs = preload("res://ui/ranking_tabs.gd")
var ranks := RankTabs.new()
var headings := RankRow.new()
var own := Label.new()
var factions := {}
var mode := 0
var scroll := ScrollContainer.new()
var loading := Label.new()
var events := []
var panel := Panel.new()
var title := Label.new()
var name_input := LineEdit.new()
var submit := Button.new()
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
var search_button:Button
var launch := HBoxContainer.new()

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	launch.position = Vector2(165,130)
	add_child(launch)
	search_button = action(self,"Tìm người","search")
	search_button.custom_minimum_size = Vector2.ZERO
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
	scroll.add_child(results)
	results.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for row in [[title,20,20,170,44],[name_input,202,20,312,48],[own,205,20,478,48],
			[ranks,16,80,169,398],[headings,197,80,630,34],
			[submit,530,20,110,48],[close,712,20,126,48],[scroll,20,86,820,392],
			[footer,168,491,524,50],[back,20,491,144,50],[next,696,491,144,50]]:
		if row[0]!=close:
			panel.add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	headings.header()
	own.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	own.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for id in ranks.buttons:
		ranks.buttons[id].pressed.connect(change_rank.bind(id))
	loading.text = "Đang tải dữ liệu bảng xếp hạng..."
	loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loading.mouse_filter = MOUSE_FILTER_STOP
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color("151c21ed")
	loading.add_theme_stylebox_override("normal",shade)
	panel.add_child(loading)
	loading.position = Vector2(15,74)
	loading.size = Vector2(830,410)
	loading.hide()
	panel.hidden.connect(loading.hide)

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

func change_rank(id:int):
	if loading.visible or tab!="rank" or not ranks.buttons.has(id):
		return
	ranks.select(id)
	if id==-1:
		return
	headings.fields[4].text = RankTabs.HEADINGS.get(id,RankTabs.HEADINGS[-1])[1]
	mode = id
	page = 1
	pages = 1
	query()

func turn(step:int):
	if not panel.visible or loading.visible or tab!="rank" or step not in [-1,1]:
		return
	if page+step>=1 and page+step<=pages:
		page += step
		query()

func query():
	loading.show()
	back.disabled = true
	next.disabled = true
	events.append({"op":"people","action":"rank","type":mode,"page":page})

func show_ranking(row:Dictionary):
	if not panel.visible or tab!="rank" or row.get(2)!=mode:
		return
	loading.hide()
	clear()
	scroll.scroll_vertical = 0
	var entries = row.get(1)
	var total:int = row.get(3,0)
	var mine := "Không xếp hạng"
	if entries:
		# The last record stores the viewer's zero-based rank, never a list entry.
		var rank:int = entries[-1].get(8,0)
		if rank!=-1000:
			mine = "%d/%d"%[rank+1,total]
		for i in entries.size()-1:
			var line := RankRow.new()
			line.display(entries[i],factions)
			results.add_child(line)
		pages = ceili(total/10.0)
	else:
		page = 1
		pages = 1
	own.text = "Thứ hạng bản thân: "+mine
	footer.text = "%d/%d"%[page,pages]
	back.disabled = page<=1
	next.disabled = page>=pages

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
			loading.hide()
			scroll.position = Vector2(197,120) if op=="rank" else Vector2(20,86)
			scroll.size = Vector2(643,358) if op=="rank" else Vector2(820,392)
			for button in [ranks,headings,own,back,next]:
				button.visible = op=="rank"
			if op=="rank":
				ranks.reset()
				headings.header()
				mode = 0
				page = 1
				pages = 1
				own.text = "Thứ hạng bản thân: 0/0"
				footer.text = "1/1"
				query()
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
		50076:
			show_ranking(row)

static func guild_action(mine:Array,other:Dictionary) -> String:
	if mine[0]>0 and mine[1]==1 and other.get(35,0)<=0 and other.get(38,0)>0 and other.get(41,0)==1:
		return "recruit"
	if mine[0]<=0 and mine[2]>0 and mine[3]==1 and other.get(35,0)>0 and other.get(40,0)==1:
		return "apply"
	return ""
