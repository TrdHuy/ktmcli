extends RefCounted

static func run(root,Tree,Menu,Spells,Tooltip,data:Dictionary,symbols:Dictionary,school:Dictionary):
	var spells = Spells.new(data)
	var model = Tree.new()
	var panel = Menu.new()
	var tip = Tooltip.new()
	root.add_child(panel)
	root.add_child(tip)
	var id := 107
	var skill:Dictionary = data.skills[str(id)]
	var learned := [{2:id,3:0,6:2,7:true}]
	model.load_rows(school,0,12,2,learned,data.skills,1)
	model.choose(2)
	var image := Image.create(80,80,false,Image.FORMAT_RGBA8)
	var textures := {"skill_icons":ImageTexture.create_from_image(image)}
	var icons := {skill.Icon:[0,0,80,80]}
	panel.configure(textures,icons)
	panel.display(model.view(),-1,true)
	var cell:Dictionary = panel.cells[0]
	assert(cell.level.text=="Chưa học" and cell.bonus.text=="" and cell.icon.modulate==Color("797979"))
	assert(cell.icon.icon and cell.more.visible and not cell.more.disabled and cell.less.disabled)
	cell.more.pressed.emit()
	assert(panel.events.pop_front()=={"op":"tree","action":"more","index":0})
	model.adjust(0,1)
	panel.display(model.view(),0)
	assert(cell.level.text=="1" and cell.icon.modulate==Color("797979") and not cell.less.disabled)
	assert(panel.points.text=="1" and not panel.apply.disabled)
	cell.icon.pressed.emit()
	assert(panel.events.pop_front().action=="info")
	tip.display(model.details(0,spells,symbols,{"5":school},5),icons,textures)
	var card:Dictionary = tip.cards[0]
	assert(card.icon.texture and card.title.text==skill.Name)
	assert(card.body.get_parsed_text().contains("Cấp học: 1/20"))
	assert(not card.body.get_parsed_text().contains("Cấp kế tiếp"))
	model.adjust(0,-1)
	panel.display(model.view(),0)
	# The original minus handler writes the temporary number, even for an unlearned skill.
	assert(cell.level.text=="0" and panel.apply.disabled and model.remaining==2)
	learned[0][3] = 1
	model.load_rows(school,2,12,1,learned,data.skills,1)
	model.choose(2)
	model.adjust(0,1)
	panel.display(model.view(),-1,true)
	cell = panel.cells[0]
	assert(cell.level.text=="2" and cell.more.disabled and cell.bonus.text=="+2")
	tip.display(model.details(0,spells,symbols,{"5":school},5),icons,textures)
	var text:String = card.body.get_parsed_text()
	assert(card.short.text==skill.ShortDesc and text.contains(skill.FullDesc))
	assert(text.contains("Cấp hiện tại: 3/20") and text.contains("Cấp kế tiếp: 4/20"))
	assert(text.contains("Vũ khí: Kiếm") and text.contains("Cự ly thi triển: 520"))
	assert(model.order()=={"route":2,"changes":{107:1}})
	panel.keys.pressed.emit()
	assert(panel.events.pop_front().action=="keys" and model.remaining==0)
	panel.ask({"action":"close"},2)
	var dialog = panel.prompt.dialog
	assert(dialog.visible and dialog.title.text=="Thông báo" and dialog.cancel.visible)
	assert(dialog.rich.get_parsed_text().ends_with("Xác nhận thoát?"))
	dialog.cancel.pressed.emit()
	assert(not panel.prompt.pending and panel.tabs.get_child(2).disabled and model.added)
	var branch:String = model.groups[2].name
	panel.ask({"action":"save"},2,branch)
	assert(dialog.rich.get_parsed_text()=="Xác nhận chọn nhánh phái "+branch+"?")
	dialog.cancel.pressed.emit()
	assert(panel.events.is_empty() and model.added)
	panel.ask({"action":"tab","index":0},2)
	assert(dialog.rich.get_parsed_text().contains("chuyển Tab") and dialog.rich.get_parsed_text().ends_with("Xác nhận chuyển?"))
	dialog.accept.pressed.emit()
	assert(panel.events.pop_front()=={"action":"tab","index":0,"confirmed":true})
	for route in [1,2]:
		model.load_rows(school,route,9,1,learned,data.skills,1)
		model.choose(2)
		assert(not model.view().rows[0].buttons)
	learned[0][3] = 20
	model.load_rows(school,2,50,3,learned,data.skills,1)
	model.choose(2)
	tip.display(model.details(0,spells,symbols,{"5":school},5),icons,textures)
	assert(card.body.get_parsed_text().contains("Đã đạt cấp cao nhất"))
	assert(not card.body.get_parsed_text().contains("Cấp kế tiếp"))
	assert(not model.details(1,spells,symbols,{},5))
	model.load_rows({},0,50,3,learned,data.skills,1)
	assert(model.groups.size()==1 and not model.view().rows)
	check_support(model,spells,symbols,tip,Spells)
	check_properties(model,spells,symbols,tip)
	check_colors(model,spells,symbols,tip)
	check_reopen(model,spells,symbols,tip)
	tip.free()
	panel.free()
	print("PASS skill tree cards, allocation, current and next tooltip, tabs and branch")

static func check_support(model,spells,symbols:Dictionary,tip,Spells):
	var learned := []
	for id in [27,21,24,69,827]:
		learned.append({2:id,3:1,6:0,7:true})
	# Two skills at levels 6 and 1 add 4% and 2%. A bonus alone never unlocks a skill.
	learned[1][6] = 5
	model.load_rows({"Subs":{}},1,50,3,learned,spells.data.skills,1)
	var labels := {}
	for i in model.groups[0].rows.size():
		var id:int = model.groups[0].rows[i].id
		tip.display(model.details(i,spells,symbols,{},1),{},{})
		labels[id] = tip.cards[0].body.get_parsed_text()
	assert(labels[27].count("Sát thương cộng thêm từ các kỹ năng hỗ trợ: 6%")==2)
	assert(labels[24].contains("Sát thương của [Thiên Trúc Tuyệt Đao] thêm:"))
	assert(labels[69].contains("Số cạm bẫy cùng loại tối đa: 7"))
	assert(labels[69].contains("Thời gian duy trì: 40 giây"))
	assert(spells.properties(69,1)[1308].values[0]==3)
	learned[1][3] = 0
	assert(spells.support(learned,1,1)[27].damage==2)
	var definition:Dictionary = spells.skill(213).duplicate()
	definition.FactionID = 3
	definition.SubID = 2
	var test_data:Dictionary = spells.data.duplicate()
	test_data.skills = {"213":definition}
	var restricted = Spells.new(test_data)
	var trained := [{2:213,3:1,6:0}]
	assert(restricted.support(trained,1,2).is_empty())
	assert(restricted.support(trained,3,1).is_empty())
	var all_six:Dictionary = restricted.support(trained,3,2)
	assert(all_six.size()==6 and all_six[1664].damage==2)
	print("PASS combined learned damage, enchant modifiers and unchanged spell data")

static func check_properties(model,spells,symbols:Dictionary,tip):
	var labels := {}
	for id in [64,21,1211,1200,1204,825,481,856,1219]:
		model.load_rows({"Subs":{}},0,150,0,[{2:id,3:1,6:0,7:true}],spells.data.skills,1)
		tip.display(model.details(0,spells,symbols,{},0),{},{})
		labels[id] = tip.cards[0].body.get_parsed_text()
	assert(labels[64].contains("Cự ly di chuyển tối đa: 120"))
	assert(labels[21].contains("Ngũ hành tương khắc: 50 (Vô)"))
	assert(labels[1211].contains("Tỷ lệ xuyên suốt mục tiêu: 14%"))
	assert(labels[1211].contains("Cự ly nổ mỗi lần xuyên suốt mục tiêu: 1 ô, tối đa 2 ô"))
	assert(labels[1211].contains("Sát thương mỗi lần xuyên suốt mục tiêu: 50%, tối đa 50%"))
	assert(labels[1200].contains("Thời gian giãn cách xuất hiện: Giảm 1 giây"))
	assert(labels[1200].contains("Phạm vi hiệu quả: +1 ô"))
	assert(labels[1204].contains("Tốc độ bay: +6 ô"))
	assert(labels[825].contains("phạm vi 380") and labels[825].contains("cộng dồn tối đa 3 hiệu quả"))
	assert(labels[825].contains("Kháng tất cả:"))
	assert(labels[481].count("Phạm vi hiệu quả: 2 ô")>=4)
	assert(labels[856].contains("đồng thời thi triển [Đao Côn 120 - Thức 2]"))
	# The original fly-event description resolves both names from slot zero.
	var same:String = spells.skill(200).Name
	assert(labels[1219].contains("Khi thi triển [%s] đồng thời thi triển [%s]"%[same,same]))
	print("PASS series, trap range, support-only missiles, nearby bonus and chained skill descriptions")

static func check_colors(model,spells,symbols:Dictionary,tip):
	var labels := {}
	for id in [21,231,1215]:
		model.load_rows({"Subs":{}},0,150,0,[{2:id,3:1,6:0,7:true}],spells.data.skills,1)
		var data:Dictionary = model.details(0,spells,symbols,{},0)
		var rich := []
		for row in data.main.lines:
			if row.size()>2:
				rich.append(row[2])
		var spans := "\n".join(rich)
		assert(spans.contains("Cấp hiện tại: <color=#ffdd00>1/"))
		if id==21:
			assert(spans.contains("<color=#ffff1a>50</color> (<color=#cccccc>Vô</color>)"))
		data.main.lines.append(["","ffffff","<color=red>[url=ghost]x[/url]</color>"])
		tip.display(data,{},{})
		labels[id] = tip.cards[0].body.get_parsed_text()
		assert(not labels[id].contains("<color") and labels[id].contains("[url=ghost]x[/url]"))
	assert(labels[231].contains("Khi sinh lực giảm xuống dưới 25%, có tỷ lệ 100% kích hoạt:"))
	assert(labels[1215].contains("Khi mất trạng thái [%s], có tỷ lệ 20%% kích hoạt:"%spells.skill(497).Name))
	print("PASS skill colors, literal brackets and conditional cast previews")

static func check_reopen(model,spells,symbols:Dictionary,tip):
	# The two support skills share property 1286. Repeated previews on the
	# reference loader reuse its first modifier object and accumulate the
	# second one. Keep the catalog immutable between levels and opens.
	var trained := []
	for id in [64,828,1203]:
		trained.append({2:id,3:1,6:0,7:true})
	var school := {"Subs":{"1":{"ID":1,"Name":"Hãm Tĩnh","SkillIDs":[64,828]}}}
	model.load_rows(school,1,120,0,trained,spells.data.skills,1)
	model.choose(1)
	assert(model.groups[1].rows[0].id==64)
	for attempt in 3:
		tip.hide()
		tip.display(model.details(0,spells,symbols,{"3":school},3),{},{})
		var text:String = tip.cards[0].body.get_parsed_text()
		assert(text.count("Cự ly di chuyển tối đa:")==2)
		assert(text.contains("Cự ly di chuyển tối đa: 190"))
		assert(text.contains("Cự ly di chuyển tối đa: 221"))
	assert(spells.enchant(28,64,1)[1286].values[0]==50)
	assert(spells.enchant(1,64,1)[1286].values[0]==20)
	print("PASS repeated skill previews 190/221 across three opens")

static func check_basic_weapon():
	const Quick = preload("res://game/quickbar.gd")
	var tree := preload("res://game/skill_tree.gd").new()
	var skills := {"2":{"WeaponLimit":12,"RequireLevel":1,"Name":"A","MaxSkillLevel":1},
		"3":{"WeaponLimit":13,"RequireLevel":1,"Name":"B","MaxSkillLevel":1}}
	var learned := [{2:2,3:1,6:0,7:false},{2:3,3:1,6:0,7:false}]
	var keys := "-1|3|9|6|2|11|-1|3|4|55"
	assert(Quick.arrange(skills,keys,12)==[-1,3,9,6,2,11,-1,3,4,55])
	tree.load_rows({"Subs":{}},0,1,0,learned,skills,Quick.basic(skills,12))
	assert(tree.groups[0].rows.size()==1 and tree.groups[0].rows[0].id==2)
	tree.load_rows({"Subs":{}},0,1,0,learned,skills,Quick.basic(skills,-1))
	assert(tree.groups[0].rows.is_empty())
