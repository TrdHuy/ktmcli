extends "test_map_actions.gd"

const WireFrame = preload("res://tests/social_wire.gd")

func verify():
	var scene := Scene.new()
	root.add_child(scene)
	var driver = scene.link.driver
	driver.character = {1:7,56:{}}
	await check_craft(scene,driver)
	await check_book(scene,driver)
	await check_reset(scene,driver)
	driver.craft_feedback.sent(2,1)
	driver.interrupted()
	assert(driver.craft_feedback.pending_recipe()==-1)
	await check_outcome(scene)
	scene.free()
	print("PASS skill windows")
	quit()

func check_craft(scene,driver):
	var recipe := {"ID":2,"Belong":1,"Kind":5,"SkillLevel":1,"MakeTime":18,"Cost":2,"ExpGain":4,
		"ListProduceOut":[{"ItemTemplateID":11,"Rate":100}],"ListStuffRequest":[]}
	var alternate := recipe.duplicate()
	alternate.ID = 4
	alternate.Belong = 2
	scene.field.tables = {"trades":{"TotalRecipe":[recipe,alternate],"TotalRecipeDesc":[],"TotalSkill":[],"TotalExp":[]}}
	scene.field.items = {"11":{"Name":"Sample","IconBundleDir":"","Icon":"","IsEquip":false}}
	var book = scene.view.crafting
	var opening := {"op":"production","action":"open"}
	await scene.act(opening)
	var craft = scene.game.world.forge.crafting
	await scene.act(opening)
	assert(is_same(scene.game.world.forge.crafting,craft) and book.panel.visible)
	assert(book.once.disabled and book.empty.visible and book.empty.text and not book.title.text)
	await scene.act({"op":"production","action":"close"})
	# Có nhiệm vụ cần chế thì mở đúng món đó, kể cả khi món nằm ở nghề khác. Nhiệm vụ đã đủ hàng thì không tính.
	scene.field.tables.trades.TotalSkill = [{"Gene":1,"Belong":1,"Name":"A"},{"Gene":0,"Belong":2,"Name":"B"}]
	alternate.ListProduceOut = [{"ItemTemplateID":12,"Rate":100}]
	alternate.ListStuffRequest = [{"ItemTemplateID":11,"Number":1}]
	scene.field.items["12"] = scene.field.items["11"].merged({"Name":"Quest"},true)
	scene.game.desk.session.merge({"energy":[6,6],"goods":[],"trades":{1:{2:1,3:0},2:{2:7,3:82}},"production":[]},true)
	var tasks = scene.field.tasks
	var kept := [tasks.definitions,tasks.active]
	tasks.definitions = {"90":{"ID":90,"TargetType":10,"PropsName":"12","TaskClass":0,"TargetNum":1}}
	for working in [true,false]:
		tasks.active = [{1:1,2:90,3:0 if working else 1}] if working else []
		await scene.act(opening)
		craft = scene.game.world.forge.crafting
		assert(craft.recipe.ID==(4 if working else 2) and craft.gene==(0 if working else 1))
		assert(book.modes[int(working)].button_pressed and book.list.lines[0].node.button_pressed)
		assert(book.title.text==("Quest" if working else "Sample") and book.materials.get_child_count()==int(working))
		await scene.act({"op":"production","action":"close"})
	tasks.definitions = kept[0]
	tasks.active = kept[1]
	alternate.ListProduceOut = recipe.ListProduceOut
	alternate.ListStuffRequest = []
	await scene.act(opening)
	craft = scene.game.world.forge.crafting
	for first in [false,true]:
		var skills := {1:{2:1,3:0},2:{2:7,3:82}}
		driver.character[56] = skills
		var snapshot := {"production":[],"energy":[6,6],"trades":skills,"goods":[]}
		craft.observe(snapshot)
		craft.choose(1,5,1)
		craft.select(2)
		assert(craft.ready)
		await scene.act({"op":"production","action":"make","times":1})
		assert(driver.sent.pop_front()==[50058,"2".to_utf8_buffer()])
		craft.begin()
		craft.advance(9)                                         # chạy hết giờ mà server chưa báo xong thì vẫn là đang chế
		assert(craft.duration<0 and craft.pending and scene.game.world.forge.bench().running)
		# Đang chế mà bấm đóng hay chọn món khác thì bảng vẫn giữ nguyên, làm xong mới đóng.
		await scene.act({"op":"production","action":"select","id":4})
		assert(craft.recipe.ID==2)
		await scene.act({"op":"production","action":"close"})
		assert(scene.game.world.forge.leaving)
		scene.game.world.forge.leaving = false
		assert(book.panel.visible and craft.pending)
		driver.ingest(WireFrame.frame(50058,""))
		craft.choose(2,5,1)
		craft.select(4)
		await scene.act({"op":"production","action":"make","times":1})
		assert(craft.recipe.ID==4 and not craft.ready and not driver.sent)
		var detail := WireFrame.frame(50057,"1:2:9")
		var done := WireFrame.frame(50059,"2:2:9")
		driver.ingest(detail+done if first else done+detail)
		assert(skills[1][2]==2 and skills[1][3]==9)
		assert(skills[2][2]==7 and skills[2][3]==82)
		snapshot.production = driver.production
		craft.observe(snapshot)
		driver.production = []
		assert(not craft.pending and craft.ready)
	await check_refusal(scene,driver,craft)
	await scene.act({"op":"production","action":"close"})
	await scene.act({"op":"production","action":"make","times":1})
	assert(not book.panel.visible and not driver.sent)
	# Without a matching local selection, the first field is the profession.
	driver.ingest(WireFrame.frame(50059,"2:8:70"))
	assert(driver.character[56][2][2]==8)
	driver.craft_feedback.sent(2,1)
	driver.ingest(WireFrame.frame(50059,"2:bad:15"))
	assert(driver.craft_feedback.pending_recipe()==2)
	driver.ingest(WireFrame.frame(50059,"-1"))
	assert(driver.craft_feedback.pending_recipe()==-1)
	driver.craft_feedback.sent(3,1)
	driver.ingest(WireFrame.frame(50059,"2:9:81"))
	assert(driver.character[56][2][2]==9 and driver.character[56][1][2]==2)
	driver.craft_feedback.sent(2,0)
	driver.ingest(WireFrame.frame(50059,"2:10:55"))
	assert(driver.character[56][2][2]==10 and driver.character[56][1][3]==9)

# Xong món cuối mà hết nguyên liệu: số lần về 1, câu nhận món nhường chỗ cho lý do nút xám.
func check_outcome(scene):
	var book = scene.view.crafting
	var craft = scene.game.world.forge.crafting
	book.amount = 8
	book.batch = 0
	book.update_status(craft.status().merged({"warnings":["Thiếu Sample"],"total":0,"pending":false,"most":0},true))
	assert(book.amount==1)
	book.receive([],1)
	assert(book.note.text.begins_with("Chế xong"))
	await create_timer(2.8).timeout
	assert(book.note.text=="Thiếu Sample")

# Chế tất cả mà túi đầy hoặc server từ chối thì dừng ngay, không gửi lại (KiemTheMobile#485).
func check_refusal(scene,driver,craft):
	var forge = scene.game.world.forge
	var snapshot := {"production":[],"energy":[6,6],"trades":driver.character[56],"goods":[]}
	craft.observe(snapshot)
	craft.choose(1,5,1)
	craft.select(2)
	driver.craft_feedback.clear()
	driver.sent.clear()
	var made:int = forge.made
	await scene.act({"op":"production","action":"make","times":0})
	for i in 3:
		forge.craft(0.1)
	forge.desk.orders.clear()
	assert(craft.pending and craft.automatic)
	driver.craft_feedback.sent(2,1)
	driver.production = []
	driver.ingest(WireFrame.frame(50059,"-1"))
	assert(driver.production==[-50059] and driver.craft_feedback.pending_recipe()==-1)
	forge.desk.session.production = driver.production
	forge.craft(0.1)
	forge.desk.session.production = []
	driver.production = []
	for i in 5:
		forge.craft(0.1)
	assert(not craft.automatic and not craft.pending and craft.refused and forge.made==made)
	assert(forge.desk.orders.is_empty())
	# Túi đầy: không gửi gì, bảng nói vì sao.
	var kept := [scene.field.capacity,scene.field.inventory.entries]
	scene.field.capacity = 1
	scene.field.inventory.entries = [{2:11,3:-1,9:1}]
	craft.start(0)
	for i in 5:
		forge.craft(0.1)
	assert(forge.desk.orders.is_empty() and not craft.automatic and craft.status().hint.begins_with("Túi đầy"))
	scene.field.capacity = kept[0]
	scene.field.inventory.entries = kept[1]
	forge.desk.views.clear()
	driver.sent.clear()

func check_book(scene,driver):
	scene.field.visuals = {"factions":{"5":{"Name":"School","Elemental":1,"Subs":{"2":{"ID":2,"Name":"Branch","SkillIDs":[107]}}}}}
	scene.field.effect_tables = {"icons":{}}
	scene.field.spells = preload("res://src/game/spells.gd").new({"skills":{"107":{"Name":"Test","RequireLevel":1,"MaxSkillLevel":10,"RawPropertiesConfig":""}},"curves":{}})
	scene.field.spells.data.skills["107"].merge({"ID":107,"Type":1,"FactionID":5,"SubID":2,"IsArua":false,"TargetType":"enemy"})
	var list := [{1:0,2:107,3:1,4:0,5:0,6:0,7:true,9:0}]
	driver.character[28] = list
	var skills = scene.game.world.skills
	scene.game.desk.context = {"aura":"-1_0","faction":5,"route":2,"level":10,"points":3,"learned":list}
	var open := {"op":"tree","action":"open"}
	await scene.act(open)
	await scene.act({"op":"tree","action":"tab","index":1})
	await scene.act(open)
	assert(skills.tree.selected==1)
	await scene.act({"op":"tree","action":"more","index":0})
	driver.ingest(WireFrame.frame(45011,Codec.encode("g2_c_skill_cooldown",{1:107,2:500,3:1000})))
	assert(list[0][4]==500 and not skills.tree.needs_refresh(driver.character[28],2,3))
	driver.ingest(WireFrame.frame(45024,""))
	assert(list[0][4]==0 and not skills.tree.needs_refresh(driver.character[28],2,3))
	await scene.act({"op":"tree","action":"save"})
	var packet:Array = driver.sent.pop_front()
	assert(packet[0]==45001 and Codec.decode("c2_g_distribute_skill_point",packet[1])=={1:2,2:{107:1}})

	# A server refresh rebuilds the view even for identical row values.
	var renew := PackedByteArray()
	Codec.append_value(renew,1,"int",3)
	Codec.append_value(renew,2,"skill_data",list[0])
	driver.ingest(WireFrame.frame(45000,renew))
	assert(driver.character[28]==list and skills.tree.needs_refresh(driver.character[28],2,3))
	scene.game.desk.context.learned = driver.character[28]
	skills.refresh_tree(skills.tree.selected)
	scene.settle()
	assert(not skills.tree.added and skills.tree.selected==1)
	scene.field.shortcuts = "-1|-1|-1|-1|-1|-1|-1|-1|-1|-1"
	scene.field.sent_bar = preload("res://src/game/quickbar.gd").saved_slots(scene.field.shortcuts)
	scene.field.arrange_bar()
	var keys = scene.view.hotkeys
	scene.view.skill_tree.keys.pressed.emit()
	await scene.act(scene.view.skill_tree.events.pop_front())
	keys.show_group(0)
	keys.show_group(3)
	assert(keys.chooser.visible and keys.selected==0)
	# Chạm dòng thì khung chi tiết của bảng Kỹ Năng mở, nút trong khung đặt luôn vào ô (KiemTheMobile#404).
	keys.row.get_child(0).pressed.emit()
	assert(keys.chooser.visible)
	await scene.act(keys.events.pop_front())
	var tip = scene.view.item_details
	var from_tree:Dictionary = skills.tree.details(0,scene.field.spells,scene.field.symbols,scene.field.visuals.factions,skills.desk.context.faction)
	var from_keys:Dictionary = skills.quick_card({"id":107,"slot":-1})
	from_keys.main.erase("fallback_icon")
	assert(tip.visible and tip.cards[0].title.text==from_tree.main.name and tip.cards[0].short.text==from_tree.main.short)
	assert(from_keys==from_tree,str(from_keys)+"\n"+str(from_tree))
	assert(tip.actions.get_child_count()==1 and tip.actions.get_child(0).text=="Đặt vào ô")
	tip.actions.get_child(0).pressed.emit()
	assert(not tip.visible)
	await scene.act(tip.events.pop_front())
	assert(not keys.chooser.visible and keys.names[0].text==from_tree.main.name)
	assert(scene.field.bar[0]==107 and driver.character[30].begins_with("107|"))
	var due:int = driver.hotkeys.pending[30]
	assert(not driver.hotkeys.due(driver.character,due-1))
	assert(driver.hotkeys.due(driver.character,due)==[[45002,driver.character[30]]])
	keys.hide()
	await scene.act({"op":"tree","action":"close"})
	await scene.act(open)
	assert(skills.tree.selected==0)

# Đặt lại rồi đặt chiêu: bảng và vòng nút cùng hiện đúng ngay, chuỗi gửi server không đổi (KiemTheMobile#480).
func check_reset(scene,driver):
	var field = scene.field
	var keys = scene.view.hotkeys
	var skills = scene.game.world.skills
	var context:Dictionary = scene.game.desk.context
	var table:Dictionary = field.spells.data.skills
	table["107"].Icon = "107"
	var learned := []
	for row in [[1,"Quyền",11,false],[5,"Phi đao",22,false],[201,"Chiêu",0,false],[202,"Vòng",0,true],[203,"Thêm",0,false]]:
		table[str(row[0])] = {"ID":row[0],"Name":row[1],"Icon":str(row[0]),"Type":1,"FactionID":0,"SubID":0,"WeaponLimit":row[2],
			"IsArua":row[3],"TargetType":"self" if row[3] else "enemy","RawPropertiesConfig":""}
		learned.append({1:0,2:row[0],3:1,4:0,5:0,6:0,7:true})
	context.learned = learned
	field.items["22"] = {"Category":22}
	var names := func(): return keys.names.map(func(label): return label.text)
	var ring := func(): return field.quick_slots(learned,0).map(func(slot): return slot.get("id",-1))
	var aura := func(): return field.quick_aura(context.aura).get("id",-1)
	var empty := "|-1|-1|-1|-1|-1|-1|-1|-1"
	for weapon in [[{2:22},5,"Phi đao"],[{},1,"Quyền"]]:
		field.inventory.entries = [weapon[0].merged({3:3,1:9,9:1})] if weapon[0] else []
		field.appearance_changes = {3:weapon[0]}
		driver.character[30] = "201|202"+empty
		driver.character[31] = "202_1"
		context.aura = "202_1"
		field.shortcuts = driver.character[30]
		field.refresh_shortcuts()
		await scene.act({"op":"tree","action":"keys"})
		assert(names.call()==["Chiêu","Vòng","","","","","","","Vòng"])
		keys.reset_button.pressed.emit()
		await scene.act(keys.events.pop_front())
		assert(names.call()==[weapon[2],"","","","","","","",""],str(names.call()))
		assert(ring.call()==[weapon[1],-1,-1,-1,-1,-1,-1,-1] and aura.call()==-1,str(ring.call()))
		assert(driver.character[30]=="-1|-1"+empty and driver.character[31]=="1_0")
		# Mở lại bảng rồi mới đặt chiêu, đúng các bước trong ticket.
		keys.hide()
		await scene.act({"op":"tree","action":"keys"})
		assert(names.call()==[weapon[2],"","","","","","","",""])
		keys.show_group(1)
		keys.pick(201)
		await scene.act(keys.events.pop_front())
		assert(names.call()==[weapon[2],"Chiêu","","","","","","",""],str(names.call()))
		assert(ring.call()==[weapon[1],201,-1,-1,-1,-1,-1,-1] and aura.call()==-1)
		assert(driver.character[30]=="-1|201"+empty and driver.character[31]=="1_0")
		keys.show_group(0)
		assert(keys.slots[0].id==weapon[1] and not keys.options[0].any(func(entry): return entry.id==weapon[1]))
		keys.dismiss()
		# Vào lại bản đồ: ô vòng sáng vẫn trống, khóa cũ vẫn được gửi lại.
		skills.restore_aura()
		scene.settle()
		assert(aura.call()==-1 and driver.character[31]=="1_0")
		keys.show_group(8)
		keys.pick(202)
		await scene.act(keys.events.pop_front())
		assert(driver.character[30]=="-1|201"+empty and driver.character[31]=="202_0")
		keys.hide()
		field.refresh_shortcuts()
		skills.restore_aura()
		scene.settle()
		await scene.act({"op":"tree","action":"keys"})
		assert(names.call()==[weapon[2],"Chiêu","","","","","","","Vòng"] and aura.call()==202)
		# Sau khi thanh nút được xếp lại theo vũ khí, lần gán tiếp gửi luôn đòn đánh thường, như trước.
		keys.show_group(2)
		keys.pick(107)
		await scene.act(keys.events.pop_front())
		assert(driver.character[30]=="%d|201|107"%weapon[1]+empty.trim_suffix("|-1"))
		# Ba ô thêm lưu ở chỗ 5, 6, 7 của chuỗi, khóa vòng sáng giữ nguyên (KiemTheMobile#509).
		keys.show_group(5)
		keys.pick(203)
		await scene.act(keys.events.pop_front())
		assert(driver.character[30]=="%d|201|107|-1|-1|203|-1|-1|-1|-1"%weapon[1] and driver.character[31]=="202_0")
		assert(names.call()[5]=="Thêm" and ring.call()[5]==203 and aura.call()==202)
		keys.hide()
