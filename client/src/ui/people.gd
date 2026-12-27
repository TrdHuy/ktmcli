extends Control

const RankRow = preload("ranking_row.gd")
const RankTabs = preload("ranking_tabs.gd")
var ranks := RankTabs.new()
var headings := RankRow.new()
var own := Label.new()
var factions := {}
var mode := 0
var scroll := ScrollContainer.new()
var loading := Control.new()
var events := []
var panel := Panel.new()
var title := Label.new()
var name_input := LineEdit.new()
var submit := Button.new()
var results := VBoxContainer.new()
var commands := VBoxContainer.new()
var report = preload("player_location.gd").new()
var footer := Label.new()
var page := 1
var pages := 1
var back := Button.new()
var next := Button.new()
var me := 0
var affiliation := [0,0,0,0]
var team_id := -1
var leader := -1
var contacts := []
var selected_id := 0
var face:TextureRect
var tab := ""
var names := {}
var search_button:Button
var launch := HBoxContainer.new()
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const Kit = preload("kit.gd")
const ART := ["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_phu","chung/nut_chinh","chung/nut_nguy_hiem","chung/nut_khoa",
	"chung/tab_doc","chung/tab_doc_chon","chung/dong_ds","chung/dong_ds_chon","chung/o_nhap","chung/khung_hop_thoai","chung/khung_sang",
	"chung/cuon_nen","chung/cuon_num"]+RankRow.MEDALS
var kit = null
var plate:Panel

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
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	panel.add_child(loading)
	loading.position = Vector2(15,74)
	loading.size = Vector2(830,410)
	loading.hide()
	panel.hidden.connect(loading.hide)
	panel.add_child(commands)
	commands.hide()
	commands.position = Vector2(20,86)
	panel.add_child(report)
	report.link.meta_clicked.connect(follow_location)
	panel.hidden.connect(report.hide)
	panel.hidden.connect(commands.hide)

func dress(next:Kit):
	if kit or not next.ready(ART):
		return
	kit = next
	panel.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.sheet(panel,"",[10,50,10,20],0)
	plate = kit.panel("chung/bien_tieu_de",Rect2(277,-63,306,55))
	panel.add_child(plate)
	panel.move_child(plate,1)
	title.position = Vector2(200,-63)
	title.size = Vector2(460,55)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for button in panel.get_children():
		if button is Button:
			kit.button(button,"chung/nut_phu",23,Kit.INK)
	kit.button(submit,"chung/nut_chinh",26)
	kit.field(name_input,22)
	kit.write(own,Kit.TEXT,23)
	kit.write(footer,Kit.TEXT,20)
	kit.scrollbar(scroll.get_v_scroll_bar())
	ranks.dress(kit)
	headings.kit = kit
	report.dress(kit)

# Dòng tên trong menu người chơi giữ bề ngang cũ, vì các nút bên dưới rộng theo nó.
func letter(text:Label):
	var width := text.get_minimum_size().x
	kit.write(text,Kit.TEXT,Kit.Fit.points(kit.font(Kit.TEXT),text.text,Vector2(width,INF),20,12,false),Kit.tone(text.get_theme_color("font_color"),Kit.GOLD))
	text.clip_text = true
	text.custom_minimum_size.x = width

func entitle(words:String):
	title.text = words
	if kit:
		kit.headline(plate,title,306,29)

func follow_location(meta):
	if meta=="GoToTarget" and report.is_visible_in_tree() and not report.target.is_empty():
		events.append(report.target.duplicate())

func close_commands():
	selected_id = 0
	face = null
	for player in results.get_children():
		if player is Button and player.button_pressed:
			player.button_pressed = false
	commands.hide()
	scroll.show()
	for child in commands.get_children():
		commands.remove_child(child)
		child.queue_free()

func action(parent:Control,text:String,op:String,data:Dictionary={}) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(116,45)
	parent.add_child(b)
	if kit:
		kit.button(b,"chung/nut_nguy_hiem" if op in ["fight","enemy","block"] else "chung/nut_phu",20,Kit.CREAM if op in ["fight","enemy","block"] else Kit.INK)
	b.pressed.connect(choose.bind(op,data))
	return b

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func clear():
	close_commands()
	report.hide()
	clear_results()
	footer.text = ""

func clear_results():
	for node in results.get_children():
		results.remove_child(node)
		node.queue_free()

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
			line.kit = kit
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
	if op=="return" or (not data.is_empty() and op!="details"):
		close_commands()
		if tab=="nearby":
			panel.hide()
		elif tab=="search" and op in ["ask","block","enemy"]:
			for contact in contacts:
				if contact[2]==data[2]:
					footer.text = "Người chơi đã tồn tại trong danh sách bạn bè, kẻ thù hoặc danh sách chặn!"
					return
	match op:
		"close":
			name_input.clear()
			panel.hide()
			clear()
		"search","rank","nearby":
			if op=="search" and panel.visible and tab=="search":
				return
			clear()
			tab = op
			panel.show()
			entitle("Tìm người chơi" if op=="search" else "Xếp hạng")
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
			var player_name := preload("text_input.gd").normalize(name_input.text)
			if player_name.is_empty():
				footer.text = "Hãy nhập tên người chơi để tìm kiếm!"
			else:
				events.append({"op":"people","action":"find","name":player_name})
		"private":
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
			if op=="invite" and (team_id==-1 or leader!=me or data[22]!=-1):
				return
			if op=="request" and (team_id!=-1 or data[22]==-1):
				return
			events.append({"op":"team","action":op,"other":data[2]})
		"location","info","equipment":
			events.append({"op":"people","action":op,"role":data[2]})
		"details":
			details(data)

func other(role:Dictionary,portraits:Dictionary={},textures:Dictionary={}):
	if not role.get(1,0) or role[1]==me:
		return
	choose("nearby",{})
	entitle("Người chơi")
	# Target cards use the local role snapshot. Search results already arrive as mini records.
	details({2:role[1],3:role[2],5:role.get(4,0),7:role[5],22:role.get(34,-1),
		25:role.get(24,0),30:role.get(11,0),35:role.get(6,0),38:role.get(8,0),
		40:role.get(38,0),41:role.get(39,0)},portraits,textures)

func avatar(id:int,info:Dictionary,textures:Dictionary):
	if selected_id==id and face and info.has("SpriteName"):
		face.texture = textures.get(info.get("SpriteName",""))
	report.avatar(id,info,textures)

func details(row:Dictionary,portraits:Dictionary={},textures:Dictionary={}):
	if row.get(2)==me:
		return
	close_commands()
	footer.text = ""
	scroll.hide()
	commands.show()
	selected_id = row[2]
	var heading := HBoxContainer.new()
	commands.add_child(heading)
	face = TextureRect.new()
	face.custom_minimum_size = Vector2(40,40)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heading.add_child(face)
	avatar(selected_id,portraits.get(str(row.get(25,0)),{}),textures)
	var label := Label.new()
	label.text = "%s · Cấp %d  "%[row[3],row[7]]
	heading.add_child(label)
	var school:Dictionary = factions.get(str(row.get(5,0)),{})
	var faction := Label.new()
	faction.text = school.get("Name","")
	faction.add_theme_color_override("font_color",RankRow.COLORS.get(int(school.get("Elemental",0)),Color.WHITE))
	heading.add_child(faction)
	if kit:
		for text in [label,faction]:
			letter(text)
	var bar := HBoxContainer.new()
	commands.add_child(bar)
	var relations := HBoxContainer.new()
	commands.add_child(relations)
	if tab=="nearby":
		action(bar,"Trang bị","equipment",row)
		action(bar,"Mật","private",row)
		action(relations,"Thách đấu","duel",row)
		action(relations,"Tuyên chiến","fight",row)
		action(relations,"Giao dịch","trade",row)
		var relation := guild_action(affiliation,row)
		if relation:
			action(commands,"Mời vào bang" if relation=="recruit" else "Xin vào bang",relation,row)
	else:
		var guild := Label.new()
		guild.text = row[36] if row.get(36) else ""
		heading.add_child(guild)
		if kit:
			letter(guild)
		action(bar,"Mật","private",row)
		action(bar,"Vị trí","location",row)
		action(relations,"Chặn","block",row)
		action(relations,"Kẻ thù","enemy",row)
	action(relations,"Kết bạn","ask",row)
	if team_id==-1 and row[22]!=-1:
		action(bar,"Xin vào đội","request",row)
	if team_id!=-1 and row[22]==-1:
		action(bar,"Mời vào đội","invite",row)

	action(commands,"Quay lại","return")

func pick_player(selected:bool,row:Dictionary,portraits:Dictionary,textures:Dictionary):
	if selected and row[2]!=me:
		details(row,portraits,textures)

func receive(code:int,row:Dictionary,portraits:Dictionary={},textures:Dictionary={}):
	match code:
		50065:
			# Updating the list must not replace an open player menu or report.
			if panel.visible and tab=="search":
				clear_results()
				footer.text = ""
			else:
				choose("search",{})
			scroll.scroll_vertical = 0
			var group := ButtonGroup.new()
			for item in row[1]:
				var player = preload("browse_row.gd").new()
				var school:Dictionary = factions.get(str(item.get(5,0)),{})
				player.display(item,school,RankRow.COLORS.get(int(school.get("Elemental",0)),Color.WHITE))
				if kit:
					player.dress(kit)
				player.button_group = group
				player.toggled.connect(pick_player.bind(item,portraits,textures))
				results.add_child(player)
		50066:
			if panel.visible and tab=="search":
				var school:Dictionary = factions.get(str(row.get(5,0)),{})
				report.display(row,school,RankRow.COLORS.get(int(school.get("Elemental",0)),Color.WHITE),names.get(str(row[24]),{}))
				report.avatar(row[2],portraits.get(str(row.get(25,0)),{}),textures)
		50076:
			show_ranking(row)

static func guild_action(mine:Array,other:Dictionary) -> String:
	if mine[0]>0 and mine[1]==1 and other.get(35,0)<=0 and other.get(38,0)>0 and other.get(41,0)==1:
		return "recruit"
	if mine[0]<=0 and mine[2]>0 and mine[3]==1 and other.get(35,0)>0 and other.get(40,0)==1:
		return "apply"
	return ""
