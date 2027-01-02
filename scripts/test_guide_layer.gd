extends SceneTree
# Lớp lời dẫn cho người chơi mới (KiemTheMobile#437): chỉ đúng nút, không chặn chạm, khung lời không che chỗ đang chỉ, nút ra đúng thao tác.
# Hình tự sinh nên chạy được trong CI.
const Kit = preload("res://src/ui/kit.gd")
const Pack = preload("res://src/infra/content/interface_kit.gd")
const Layer = preload("res://src/ui/guide_layer.gd")
const Settings = preload("res://src/ui/settings.gd")
const Actions = preload("res://src/ui/actions.gd")
const Intent = preload("res://src/ui/contract/intent.gd")
const Targets = preload("res://src/ui/contract/targets.gd")
const HudDress = preload("res://src/ui/hud_dress.gd")
const Pad = preload("res://src/game/pad.gd")
const Cue = preload("res://libs/gamedata/src/module.gd").Cue
const MapPlan = preload("test_map_window.gd")
const SCREENS := [Vector2(2230,1080),Vector2(1600,900),Vector2(2400,1080),Vector2(1280,960)]
const TASK := {"id":101,"db":4,"title":"[Chính] Gặp gỡ","detail":"Tìm gặp Bạch Thu Lâm.","progress":"","done":false,"goal":{"map":6},"main":true}
var base := OS.get_temp_dir()+"/ktm-guide-layer-%d"%OS.get_process_id()
var failures := 0
var ui

# Contract đã có, phần chạy làm ở PR cài đặt của KiemTheMobile#517. Cài xong mà chưa xóa khỏi đây thì bài hỏng.
const AWAITING := ["hud.dojo","dojo.factions","dojo.skills","dojo.accept"]

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		push_error("FAIL "+text)

func pack(name:String,files:Dictionary) -> String:
	var path := base+"/"+name+".zip"
	var zip := ZIPPacker.new()
	zip.open(path)
	for file in files:
		zip.start_file(file)
		zip.write_file(files[file])
		zip.close_file()
	zip.close()
	return path

func kit(screen:Array) -> Dictionary:
	var groups := {}
	for key in Layer.ART+Settings.ART+screen+["nguoi-dan/hd_bach_thu_lam_1"]:
		groups.get_or_add(key.get_slice("/",0),{})[key.get_slice("/",1)] = {"rong":64,"cao":64,"lat":[16,16,16,16]}
	var letters:PackedByteArray = ThemeDB.fallback_font.data
	var paths := {"font":pack("font",{"ChiTangBong-Title.ttf":letters,"ChiTangBong-Text.ttf":letters})}
	var picture := Image.create_empty(64,64,false,Image.FORMAT_RGBA8).save_webp_to_buffer()
	for group in groups:
		var files := {"ui.json":JSON.stringify({"schema":Pack.SCHEMA,"mon":groups[group]}).to_utf8_buffer()}
		for name in groups[group]:
			files[name+".webp"] = picture
		paths[group] = pack(group,files)
	return Pack.read(paths)

func cue(id:String,targets:=[],gesture:="",next:=false) -> Cue:
	var result := Cue.new()
	result.id = id
	result.speaker = "Bạch Thu Lâm"
	result.portrait = "hd_bach_thu_lam_1"
	result.text = "Bấm vào ô nhiệm vụ, thiếu hiệp sẽ tự tìm đường tới gặp ta."
	result.targets = targets
	result.gesture = gesture
	result.dim = true
	result.next = next
	return result

func window(art:Dictionary) -> CanvasLayer:
	var result = preload("res://src/ui/view.gd").new()
	root.add_child(result)
	result.open({},{},art)
	result.startup.hide()
	result.cover.hide()
	result.show_session({"phase":"playing","role":9,"enabled":true,"name":"Sample"})
	return result

func show_cue(next:Cue,extent:Vector2,tasks:=[TASK]):
	ui.layout(extent,0.0)
	ui.draw_state({"title":"Sample","town":"","hero":Vector2.ZERO,"tasks":tasks,"stick":Pad.new().presentation(extent),
		"margin":0.0,"trial":{"actors":0,"window":0},"armed":false,"striking":false,"fraction":0.0,"radar_debug":"","bar":[{"id":1,"timer":{"duration":0,"left":0}},{"id":2,"timer":{"duration":0,"left":0}},{},{},{}]})
	ui.guide.look_at = 0
	ui.guide.refresh(next,extent,0.0)

func run():
	DirAccess.make_dir_recursive_absolute(base)
	ui = window({})
	show_cue(cue("a"),SCREENS[0])
	check(not ui.guide.visible,"gói chưa có hình thì không vẽ gì")
	ui.settings.note_guide(true,true)
	check(not ui.settings.guide.visible,"gói chưa có hình thì không có nút trong Thiết Lập")
	var screen := HudDress.art(ui)                             # màn chính cũng mặc bộ hình mới, như bản phát hành
	ui.free()
	ui = window(kit(screen))
	var layer = ui.guide
	var extent := Vector2.ZERO
	for size in SCREENS:
		root.size = Vector2i(size)
		await process_frame
		extent = root.get_visible_rect().size                 # client luôn vẽ cao 720 điểm
		for i in 3:
			show_cue(cue("%s"%extent,["quest.main","quest.tab","quest.unfold"],"tap"),extent)
			await process_frame
		var card:Control = ui.team.mini.task_nodes[4].card
		check(layer.visible and layer.target=="quest.main" and layer.lit.grow(2).encloses(card.get_global_rect().intersection(ui.team.mini.tasks.get_global_rect())),
			"%s chỉ sai ô nhiệm vụ: %s %s %s"%[extent,layer.target,layer.lit,card.get_global_rect()])
		check(layer.hand.visible and layer.arrow.visible and layer.frame.visible and not layer.ring.visible,"%s thiếu hình chỉ chỗ"%extent)
		var body:Rect2 = layer.box.get_global_rect()
		check(not body.intersects(layer.lit) and Rect2(Vector2.ZERO,extent).encloses(body),"%s khung lời che chỗ đang chỉ hoặc tràn màn: %s"%[extent,body])
		for spot in ["hud.stick","hud.attack","hud.menu"]:
			show_cue(cue(spot,[spot],"drag"),extent)
			check(layer.target==spot and not layer.box.get_global_rect().intersects(layer.lit),"%s %s"%[extent,spot]+" -> %s %s %s"%[layer.target,layer.lit,layer.box.get_global_rect()])
	# Tên nào cũng tra được, nút không thấy được thì tới tên sau, không còn tên nào thì chỉ có lời.
	for name in Targets.NAMES:
		var found:Dictionary = layer.spots.spot(name)
		check(found.is_empty() or found.rect.has_area(),name)
	var source := FileAccess.get_file_as_string("res://src/ui/guide_spots.gd")
	for name in Targets.NAMES:
		check(source.contains('"%s"'%name)!=(name in AWAITING),"guide_spots.gd chưa biết, hoặc AWAITING chưa xóa "+name)
	show_cue(cue("b",["hud.bag","hud.menu"],"tap"),extent)
	check(layer.target=="hud.menu","menu đang đóng thì chỉ nút mở menu")
	ui.bottom.select(true,true)
	show_cue(cue("b",["hud.bag","hud.menu"],"tap"),extent)
	await process_frame
	show_cue(cue("b",["hud.bag","hud.menu"],"tap"),extent)
	check(layer.target=="hud.bag","menu mở rồi thì chỉ Túi Đồ, đang là "+layer.target)
	check(layer.spots.spot("hud.attack").is_empty(),"vòng kỹ năng đã lùi đi thì không chỉ vào nút đánh")
	show_cue(cue("c",["bag.goal"],"tap"),extent)
	check(layer.visible and not layer.lit.has_area() and not layer.hand.visible and not layer.frame.visible,"không thấy chỗ cần chỉ thì chỉ hiện lời")
	ui.bottom.select(false,true)
	show_cue(cue("c",["hud.menu"],"tap"),extent)
	var chips:Array = ui.top_functions.buttons.filter(func(button): return button.is_visible_in_tree() and button.get_global_rect().intersects(layer.box.get_global_rect()))
	check(chips.is_empty(),"khung lời đè hàng nút trên: %s"%[chips])

	# Hội thoại che HUD; dòng nhiệm vụ do game đánh dấu.
	ui.show_dialog({"title":"Bạch Thu Lâm","body":"Chào thiếu hiệp.","items":[],"selectable":false,"id":1,"npc":2,"quest":101,
		"choices":{101:"[Nhiệm Vụ] Gặp gỡ",8888:"Kết thúc đối thoại"}})
	for i in 3:
		await process_frame
	show_cue(cue("d",["quest.main","dialogue.quest"],"tap"),extent)
	check(layer.target=="dialogue.quest" and layer.lit.encloses(ui.dialogue.answers[101].get_global_rect()),"dòng nhiệm vụ trong hội thoại: "+layer.target)
	# Lời dẫn gọi tên một câu trả lời: cuộn tới, tay chỉ đúng dòng đó chứ không chỉ đầu danh sách.
	var lines := {}
	for i in 12:
		lines[i+1] = "Món %d"%(i+1)
	lines[11] = "<color=yellow>Khoáng thạch</color>"
	ui.show_dialog({"title":"Chủ tiệm","body":"Mua gì?","items":[],"selectable":false,"id":1,"npc":2,"choices":lines})
	var named := cue("ten",["dialogue.answers"],"tap")
	named.text = "Chọn Khoáng thạch."
	for i in 4:
		show_cue(named,extent)
		await process_frame
	var row:Rect2 = ui.dialogue.answers[11].get_global_rect()
	check(ui.dialogue.scroll.get_global_rect().grow(2).encloses(row) and not layer.arrow.visible and layer.hand.visible,"chưa cuộn tới dòng được gọi tên")
	check(row.grow(4).intersects(layer.aim) and absf(layer.aim.get_center().y-row.get_center().y)<8,"tay chỉ sai dòng: %s %s"%[layer.aim,row])
	ui.show_dialog({"close":true})

	# Không chặn chạm: chỉ hai nút nhận bấm.
	show_cue(cue("e",["quest.main"],"tap",true),extent)
	var stops:Array = layer.find_children("*","Control",true,false).filter(func(node): return node.mouse_filter!=Control.MOUSE_FILTER_IGNORE)
	check(layer.mouse_filter==Control.MOUSE_FILTER_IGNORE and stops.size()==2 and layer.next in stops and layer.skip in stops,"lớp hướng dẫn chặn chạm: %s"%[stops])

	# Nút ra thao tác, bỏ qua phải hỏi lại.
	ui.drain()
	layer.next.pressed.emit()
	check(ui.drain()==[{"op":"guide_next","id":"e"}],"nút Tiếp")
	layer.skip.pressed.emit()
	check(ui.drain().is_empty() and layer.asking,"bấm Bỏ qua thì hỏi trước")
	layer.next.pressed.emit()
	check(ui.drain().is_empty() and not layer.asking,"chơi tiếp thì không bỏ gì")
	layer.skip.pressed.emit()
	layer.skip.pressed.emit()
	check(ui.drain()==[{"op":"guide_skip"}],"đồng ý bỏ qua")
	var own := cue("g",["quest.main"],"tap",true)
	own.called = true
	show_cue(own,extent)
	check(layer.skip.text=="Dừng","lượt tự gọi")
	layer.skip.pressed.emit()
	check(ui.drain()==[{"op":"guide_skip"}] and not layer.asking,"lượt tự gọi thì dừng ngay, không hỏi")
	for op in ["guide_next","guide_skip","guide_restart","guide_start"]:
		check(Intent.OPS.has(op),op)
	show_cue(cue("f"),extent)
	check(not layer.next.visible and layer.skip.visible,"bước phải làm thì không có nút Tiếp")
	# Hướng dẫn chế tạo: chỉ được vào hàng chọn, cột nguyên liệu và nút đóng khi bảng đang mở.
	ui.crafting.show()
	ui.crafting.panel.show()
	for spot in ["crafting.filters","crafting.parts","crafting.close"]:
		var lesson := cue(spot,[spot],"tap",true)
		lesson.called = true
		for i in 3:
			show_cue(lesson,extent)
			await process_frame
		check(layer.visible and layer.target==spot and layer.lit.has_area(),"%s: visible=%s target=%s quiet=%s"%[spot,layer.visible,layer.target,layer.quiet()])
	# Lời dẫn gọi tên một nghề, một công thức: tay chỉ đúng nút đó, danh sách tự cuộn tới dòng đang khuất.
	var recipes := range(1,41).map(func(i): return {"id":i,"name":"Kiếm số %02d"%i,"kind":1,"level":i,"series":0,"color":Color.WHITE,"locked":false,"count":1,"source":{}})
	recipes[29].name = "Nhuyễn Đồng Kiếm"
	ui.crafting.refresh({"gene":1,"trade":1,"trades":[{"id":1,"name":"Khoáng","level":1},{"id":2,"name":"Vũ khí","level":1}],"kinds":{1:"Kiếm"},
		"rows":recipes,"chosen":1,"back":"","reason":""},0)
	for part in [["crafting.trades","Chọn nghề Vũ khí để rèn.",func(): return ui.crafting.trades[1]],
			["crafting.list","Chạm Nhuyễn Đồng Kiếm.",func(): return ui.crafting.list.node_of(30)]]:
		var called := cue(part[0],[part[0]],"tap")
		called.text = part[1]
		for i in 5:
			show_cue(called,extent)
			await process_frame
		var button = part[2].call()
		check(button!=null and layer.aim.has_area() and layer.aim.get_center().distance_to(button.get_global_rect().get_center())<8 and not layer.arrow.visible,
			"tay chỉ sai chỗ ở %s: %s"%[part[0],layer.aim])
	# Đã thấy rồi thì người chơi kéo đi đâu tùy ý.
	ui.crafting.list.scroll_vertical = 0
	var rest := cue("crafting.list",["crafting.list"],"tap")
	rest.text = "Chạm Nhuyễn Đồng Kiếm."
	for i in 3:
		show_cue(rest,extent)
		await process_frame
	check(ui.crafting.list.scroll_vertical==0 and layer.visible and not layer.aim.has_area(),"kéo danh sách đi thì không giật lại")
	# Sang nghề khác rồi quay lại: danh sách về đầu nên phải cuộn lại.
	for rows in [recipes.slice(0,5),recipes]:
		ui.crafting.list.display(rows,1,false)
		ui.crafting.list.scroll_vertical = 0
		for i in 5:
			layer.look_at = 0
			show_cue(rest,extent)
			await process_frame
	check(ui.crafting.list.scroll_vertical>0 and layer.aim.has_area(),"quay lại nghề cũ thì cuộn lại")
	ui.crafting.panel.hide()
	ui.message_box.show()
	show_cue(cue("f"),extent)
	check(not layer.visible,"đang có hộp hỏi thì nhường")
	ui.message_box.hide()
	show_cue(null,extent)
	check(not layer.visible,"hết lời thì ẩn")

	# Bảng do lời dẫn đưa vào mà xong việc rồi thì chỉ nút đóng của nó.
	ui.bag.show()
	for i in 2:
		await process_frame
	show_cue(cue("i",["shop.goal"],"tap"),extent)
	check(not layer.visible,"người chơi tự mở túi thì không giục đóng: "+layer.target)
	layer.led.bag = true
	show_cue(cue("i",["shop.goal"],"tap"),extent)
	check(layer.visible and layer.target=="bag.close" and layer.lit.intersects(ui.bag.close.get_global_rect()),"chỉ nút đóng túi: "+layer.target)
	ui.bag.hide()
	show_cue(cue("i",["shop.goal"],"tap"),extent)
	check(layer.target=="" and layer.visible and layer.led.is_empty(),"đóng rồi thì chỉ tiếp: "+layer.target)

	# Đang ở tab Bán mà còn thiếu món thì chỉ về tab Mua, mua đủ rồi thì thôi.
	ui.shop.show()
	ui.shop.offers = [{"id":1,"goal":1}]
	ui.shop.section = 1
	for i in 2:
		await process_frame
	show_cue(cue("i2",["shop.goal"],"tap"),extent)
	check(layer.target=="shop.goal" and layer.lit.grow(2).encloses(ui.shop.tabs[0].get_global_rect()),"tab Bán thì chỉ tab Mua: "+layer.target)
	ui.shop.section = 0                                        # người chơi kéo kệ cho món khuất đi
	show_cue(cue("i2",["shop.goal"],"tap"),extent)
	check(layer.visible and layer.led.has("shop") and layer.target=="","món còn trong tiệm thì không giục đóng: "+layer.target)
	ui.shop.offers[0].goal = 0
	show_cue(cue("i2",["shop.goal"],"tap"),extent)
	check(layer.target=="shop.close","tiệm không có món thì chỉ nút đóng: "+layer.target)
	ui.shop.section = 1
	check(layer.spots.spot("shop.goal").is_empty(),"mua đủ thì không chỉ tab Mua")
	ui.shop.section = 0
	ui.shop.hide()

	# Dòng nhiệm vụ chính nằm dưới danh sách dài: kéo vào một lần, sau đó người chơi tự kéo thì để yên.
	var rows := []
	for i in 12:
		rows.append(TASK.merged({"db":100+i,"id":100+i,"main":false},true))
	rows.append(TASK)
	for i in 6:
		show_cue(cue("q",["quest.main","quest.tab","quest.unfold"],"tap"),extent,rows)
		await process_frame
	var tasks:ScrollContainer = ui.team.mini.tasks
	check(layer.target=="quest.main" and tasks.scroll_vertical>0,"kéo tới nhiệm vụ chính: %s %s"%[layer.target,tasks.scroll_vertical])
	tasks.scroll_vertical = 0
	for i in 4:
		show_cue(cue("q",["quest.main","quest.tab","quest.unfold"],"tap"),extent,rows)
		await process_frame
	check(tasks.scroll_vertical==0,"người chơi kéo đi thì không giật lại")

	# Bảng kỹ năng mở ở thẻ chung, không cộng được gì: chỉ sang các thẻ nhánh.
	ui.skill_tree.display({"names":["Chung","Đao","Côn"],"rows":[],"selected":0,"remaining":3,"changed":false})
	for i in 3:
		await process_frame
	show_cue(cue("k",["skills.points"],"tap"),extent)
	var branch:Array = ui.skill_tree.tabs.get_children()
	check(layer.target=="skills.points" and layer.lit.intersects(branch[1].get_global_rect()) and not layer.lit.has_point(branch[0].get_global_rect().get_center()),"chỉ thẻ nhánh: %s %s"%[layer.target,layer.lit])
	layer.calm = true
	layer.animate(0.0)
	var tip:Vector2 = layer.hand.position+layer.hand.size*layer.TIPS[layer.HANDS.tap[1]]
	check(branch[2].get_global_rect().has_point(tip),"tay phải đứng trên một thẻ: %s %s"%[tip,branch[2].get_global_rect()])
	layer.calm = false
	ui.skill_tree.panel.hide()

	# Nút trong Thiết Lập.
	ui.settings.open([50,50,0,0,0,0,0,0,0,0,0,0,0,0,0])
	for i in 2:
		await process_frame
	show_cue(cue("g",["bag.goal"],"tap"),extent)
	check(ui.guide.opened().has(ui.settings.panel) and not layer.visible,"bảng không liên quan đang mở thì nhường: %s"%[ui.guide.opened()])
	show_cue(cue("h"),extent)
	check(layer.visible,"câu không chỉ vào đâu thì vẫn hiện")
	ui.drain()
	for off in [true,false]:
		ui.settings.panel.show()
		ui.settings.note_guide(off,true)
		check(ui.settings.guide.visible and ui.settings.guide_words.text.begins_with("Bật" if off else "Bỏ"),"nhãn trong Thiết Lập")
		ui.settings.guide.pressed.emit()
		check(ui.drain()==[{"op":"guide_restart" if off else "guide_skip"}] and not ui.settings.panel.visible,"nút trong Thiết Lập")

	await avoid_names()

	# Có ngón chạm màn hình, đọc một lần là hết.
	var actions = Actions.new({"view":ui},null)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	actions.observe(touch)
	check(actions.touched,"ghi lại lần chạm")
	ui.free()
	for file in DirAccess.get_files_at(base):
		DirAccess.remove_absolute(base+"/"+file)
	DirAccess.remove_absolute(base)
	if not failures:
		print("PASS lớp hướng dẫn chỉ đúng chỗ, không chặn chạm")
	quit(1 if failures else 0)

# Bản đồ thế giới đang mở: khung lời không che tên bấm được, vì người chơi phải chạm vào một trong các tên đó (KiemTheMobile#465).
func avoid_names():
	var source := MapPlan.new()
	var map = ui.local_map
	map.dress(source.plan())
	var picture:Texture2D = source.art(1123,768)
	source.free()
	var atlas := {"current":90,"maps":{},"colonies":{},"cross":{"Maps":[]},
		"atlas":{"WorldMap":{"ImageFileName":"all","Areas":[{"ID":3,"Name":"Vùng","PosX":350,"PosY":150}],"Places":[]},
			"Areas":[{"ID":3,"ImageFileName":"all","Places":[{"MapCode":90}],"WayPorts":[]}]}}
	# Tên rải khắp bản đồ. Thôn 1 sát khu vực đang đứng, nằm sát mép dưới bên trái.
	for row in [[1,415,100],[2,140,200],[3,620,200],[4,770,150],[5,380,360],[6,860,490],[7,300,650],[8,760,640]]:
		atlas.maps[str(row[0])] = {"Name":"Thôn Số %d"%row[0]}
		atlas.atlas.WorldMap.Places.append({"MapCode":row[0],"IconPosX":row[1],"IconPosY":row[2],"IconName":"i","Type":0})
	for size in [Vector2i(1280,720),Vector2i(1920,1200),Vector2i(2340,1080)]:
		root.size = size
		await process_frame
		var extent := root.get_visible_rect().size
		show_cue(cue("ban-do-0"),extent)
		map.present({"id":1,"name":"Sample","hero":Vector2(400,400),"world":Vector2(800,800),"points":{}})
		var ratio := minf(extent.x/2230,extent.y/1080)
		map.position = ((extent-Vector2(2230,1080)*ratio)/2).round()   # khung mẫu neo ở góc, khung thật nằm giữa màn
		map.choose_tab(map.window.Tab.WORLD)
		map.show_world(map.revision,atlas,{"all":picture,"i":picture})
		var world = map.world_map
		for talker in ["","hd_bach_thu_lam_1"]:
			var step := cue("ban-do"+talker)
			step.portrait = talker
			step.speaker = "Bạch Thu Lâm" if talker else ""
			step.text = "Bấm Thế Giới, rồi chạm một tên chữ xanh. Nhân vật sẽ tự đi tới đó."
			step.called = true
			for i in 3:
				show_cue(step,extent)
				await process_frame
			var body:Rect2 = ui.guide.box.get_global_rect()
			check(ui.guide.visible and world.is_visible_in_tree() and Rect2(Vector2.ZERO,extent).encloses(body),"%s khung lời trên bản đồ: %s"%[size,body])
			for item in world.spots.filter(func(spot): return spot.has("id")):
				var at:Vector2 = world.get_global_transform()*world.project(item.point)
				var words := Rect2(at+Vector2(-50,24)*world.factor,Vector2(100,24)*world.factor)
				check(not body.intersects(words),"%s khung lời che %s: %s %s"%[size,item.name,body,words])
			for button in [map.window.press(map.window.CLOSE),map.window.tab_button(map.window.Tab.WORLD)]:
				check(not body.intersects(button.get_global_rect()),"%s khung lời che nút của bảng: %s %s"%[size,body,button.get_global_rect()])
			# Đang kéo thì khung đứng yên.
			world.scroll.begin(0,world.size/2)
			world.scroll.drag(0,world.size/2+Vector2(60,-60),Vector2.ONE)
			world.follow_scroll()
			show_cue(step,extent)
			check(ui.guide.box.get_global_rect()==body,"%s đang kéo bản đồ thì khung lời đứng yên"%size)
			world.scroll.cancel()
			world.center()
		map.dismiss()
