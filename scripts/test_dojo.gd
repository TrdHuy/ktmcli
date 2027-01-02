extends "test_map_actions.gd"
# Chuỗi tân thủ (KiemTheMobile#517): gói 50155 vào, bảng, dòng nhiệm vụ, nghi lễ và lệnh gửi ra, đi hết đường qua client thật.
const WireFrame = preload("res://tests/social_wire.gd")
const Data = preload("res://libs/gamedata/src/module.gd").Dojo
const KITS := [{1:1,2:1,3:[21,24]},{1:2,2:1,3:[38]},{1:2,2:2,3:[50,53]},{1:5,2:1,3:[96]}]

var scene
var driver
var dojo

func state(row:={}) -> Dictionary:
	return {1:1,2:0,3:0,4:"Bái kiến",5:"Nói chuyện với Võ sư",6:0,7:0,8:0,9:0,10:0,11:0,12:"",13:"",14:0,15:"",16:[]}.merged(row,true)

func feed(row:={}):
	driver.ingest(WireFrame.frame(Data.COMMAND,Codec.encode("dojo",state(row))))
	scene.take_frame()
	dojo.advance(0.01,true)
	scene.settle()

func sent() -> Array:
	var all:Array = driver.sent.filter(func(row): return row[0]==Data.COMMAND).map(func(row): return row[1].get_string_from_ascii())
	driver.sent.clear()
	return all

func press(button:Button):
	button.pressed.emit()
	scene.flush()

func verify():
	scene = Scene.new()
	root.add_child(scene)
	driver = scene.link.driver
	driver.character = Codec.decode("role_data",Codec.encode("role_data",{1:7,2:"Thử",4:0,5:5,16:10,17:10}))
	dojo = scene.game.world.dojo
	var field = scene.field
	field.visuals = {"factions":{}}
	scene.ui.state.visuals = field.visuals
	for row in [[1,"Thiếu Lâm",1,0],[2,"Thiên Vương",1,-1],[5,"Nga My",3,1]]:
		field.visuals.factions[str(row[0])] = {"ID":row[0],"Name":row[1],"Elemental":row[2],"Gender":row[3],"Subs":{"1":{"ID":1,"Name":"Nhánh một"},"2":{"ID":2,"Name":"Nhánh hai"}}}
	var book := {"curves":{},"skills":{}}
	for id in [21,24,38,50,53,96]:
		book.skills[str(id)] = {"ID":id,"Name":"Chiêu %d"%id,"FullDesc":"Mô tả %d"%id,"Icon":"","Type":1,"TargetType":"enemy"}
	field.spells = load("res://src/game/spells.gd").new(book)
	field.effect_tables = {"icons":{}}
	field.female = false
	check_silent()
	check_first()
	check_tasks()
	check_change()
	check_line()
	check_join()
	check_bar()
	check_food()
	check_potion()
	check_spare()
	check_watching()
	scene.free()
	print("PASS chuỗi tân thủ")
	quit()

func skill_list(ids:Array):
	var body := PackedByteArray()
	Codec.append_value(body,1,"int",0)
	for id in ids:
		Codec.append_value(body,2,"skill_data",{1:0,2:id,3:10,4:0,5:0,6:0,7:true,9:10})
	driver.ingest(WireFrame.frame(45000,body))

func turn(faction:int,route:int):
	driver.ingest(WireFrame.frame(50003,Codec.encode("role_faction_changed",{1:7,2:faction,3:route})))

func bar(ids:Array):
	scene.take_frame()
	scene.field.shortcuts = scene.game.desk.session.shortcuts
	scene.field.refresh_shortcuts()
	var slots := ids.duplicate()
	while slots.size()<10:
		slots.append(-1)
	assert(driver.character[30]=="|".join(slots),str(driver.character[30]))
	assert(scene.field.bar.slice(0,ids.size())==ids and scene.field.bar.slice(ids.size()).all(func(id): return id==-1),str(scene.field.bar))
	assert(not driver.hotkeys.pending and not driver.hotkeys.due(driver.character,Time.get_ticks_msec()+60000),"không gửi lại thanh chiêu")

# Thanh chiêu theo bộ thử, dù gói 50155 tới trước hay sau danh sách kỹ năng và gói đổi phái.
func check_bar():
	driver.dojo = null
	driver.character[30] = "50|21"
	feed({2:2,3:2,16:KITS})
	assert(driver.character[30]=="50|21","vừa vào game thì giữ thanh đã lưu")
	feed({2:2,3:2,6:1})
	assert(driver.character[30]=="50|21","đếm việc thì không xếp lại")
	# Trang xem mở giữa chừng: dữ liệu nhân vật có từ trước khi chọn phái nên thanh trống.
	driver.dojo = null
	driver.character[30] = "-1|-1|-1|-1|-1|-1|-1|-1|-1|-1"
	feed({1:8,2:2,3:2,16:KITS})
	bar([50,53])
	# Danh sách kỹ năng và đổi phái tới trước.
	driver.hotkeys.change({"keys":"53|-1|-1|-1|-1|-1|-1|-1|-1|-1"},driver.character,Time.get_ticks_msec())
	turn(1,1)
	skill_list([21,24])
	feed({2:1,3:1})
	bar([21,24])
	# Hai gói đó tới sau.
	feed({2:2,3:1})
	bar([38])
	turn(2,1)
	skill_list([38])
	bar([38])
	# Cùng phái, khác nhánh.
	turn(2,2)
	feed({2:2,3:2})
	skill_list([50,53])
	bar([50,53])
	# Bái đúng nhánh đang thử: server xếp lại thanh.
	driver.character[30] = "53|50|-1|-1|-1|-1|-1|-1|-1|-1"
	turn(2,2)
	feed({1:0,2:2,3:2,14:100})
	bar([50,53])
	# Hai gói cùng đợt: 50155 được đọc trước, gói đổi phái xóa thanh sau đó.
	feed({1:9,2:2,3:2})
	feed({1:0,2:2,3:2,14:100})
	turn(2,2)
	bar([50,53])
	# Đã bái sư thì thanh là của người chơi.
	driver.character[30] = "53|50|-1|-1|-1|-1|-1|-1|-1|-1"
	feed({1:0,2:2,3:2,14:50})
	bar([53,50])
	# Server bỏ mọi trường bằng 0: gói chỉ có stage, gói rỗng (đã bái sư, hết chiêu mượn), chiêu chưa học.
	driver.ingest(WireFrame.frame(Data.COMMAND,PackedByteArray([8,3])))
	assert([driver.dojo.stage,driver.dojo.faction,driver.dojo.x,driver.dojo.y,driver.dojo.next,driver.dojo.title]==[3,0,0,0,0,""])
	driver.ingest(WireFrame.frame(Data.COMMAND,PackedByteArray()))
	assert(driver.dojo.stage==0 and driver.dojo.fade==0 and driver.dojo.kits.size()==KITS.size())
	driver.ingest(WireFrame.frame(45000,PackedByteArray([18,2,16,38])))
	assert(driver.character[49]==0 and driver.character[28]==[{1:0,2:38,3:0,4:0,5:0,6:0,7:false,9:0}])
	print("PASS thanh chiêu theo bộ thử")

func check_food():
	var worker = load("res://src/game/consumables.gd").new()
	var session := {"auto_config":load("res://src/infra/network/preferences.gd").defaults(),"effects":null,"goods":[],"dojo":Data.new()}
	var items := {"1":{"Name":"Bánh","MedicineProp":[{"MagicName":"lifegrow_v","Value":5}]}}
	session.dojo.stage = 1
	assert(worker.tick(0,session,items).get("messages",[]).is_empty(),"trong chuỗi tân thủ không báo thiếu thức ăn")
	session.goods = [{1:9,2:1,9:1}]
	assert(worker.tick(3000,session,items).uses==[[9]],"có thức ăn thì vẫn tự ăn")
	session.goods = []
	session.dojo.stage = 0
	session.dojo.fade = 100
	assert(worker.tick(9000,session,items).get("messages",[]).is_empty(),"vừa bái sư cũng chưa có thức ăn")
	session.dojo.fade = 0
	assert(worker.tick(12000,session,items).messages==["Không tìm thấy thức ăn!"])
	print("PASS tự ăn trong chuỗi tân thủ")

# Ô thuốc 1 còn trống mà túi có bình máu thì đặt giúp.
func check_potion():
	var field = scene.field
	var skills = scene.game.world.skills
	var items:Dictionary = field.items
	var before:Dictionary = driver.character.duplicate()
	field.items = {"1":{"Name":"Bánh","IsMedicine":true,"MedicineProp":[{"MagicName":"lifegrow_v","Value":5}]},
		"2":{"Name":"Hộp quà","IsScriptItem":true},"42":{"Name":"Dược khác","IsMedicine":true,"MedicineProp":[{"MagicName":"lifepotion_v","Value":200}]},
		"100":{"Name":"Kim Sáng Dược","IsMedicine":true,"MedicineProp":[{"MagicName":"lifepotion_v","Value":100}]}}
	var potion := {1:9,2:100,9:20,10:1}
	var bag := func(role:int,slot:int,goods:Array,stage:int):
		skills.quick_items.clear()
		skills.boxes = {}
		driver.character[1] = role
		driver.role_id = role
		driver.character[27] = goods
		driver.preferences.data = driver.preferences.defaults()
		driver.preferences.data[4][1] = slot
		feed({1:stage})
		driver.sent.clear()
	# Phần thuốc nhanh của một khung, như game_simulation.gd.
	var pass_frame := func():
		scene.take_frame()
		skills.own_boxes()
		skills.use_medicine()
		scene.settle()
	var shown := func() -> int:
		for i in 3:
			pass_frame.call()
		return skills.boxes[1]
	# Ngoài chuỗi thì không đặt.
	bag.call(21,-1,[potion],0)
	assert(shown.call()==-1,"ngoài chuỗi không đặt")
	# Bánh và hộp quà không phải bình máu. Nhận thuốc thì đặt.
	bag.call(22,-1,[{1:7,2:1,9:5,10:1},{1:8,2:2,9:1,10:1}],3)
	assert(shown.call()==-1)
	driver.character[27] = driver.character[27]+[potion]
	assert(shown.call()==100 and skills.boxes[2]==-1,"có thuốc thì đặt vào ô 1")
	# Lưu bằng đường có sẵn: lệnh 50015, trường 52 nhóm 4.
	var limit := Time.get_ticks_msec()+9000
	while not driver.sent.any(func(row): return row[0]==50015) and Time.get_ticks_msec()<limit:
		pass_frame.call()
		OS.delay_msec(20)
	var kept = load("res://src/infra/network/preferences.gd").new()
	kept.load_role(driver.character[52])
	assert(driver.sent.filter(func(row): return row[0]==50015).size()==1 and kept.data[4]=={1:100,2:-1},str(kept.data.get(4)))
	# Hết thuốc thì ô trống lại; được thưởng thêm thì đặt tiếp.
	driver.character[27] = []
	limit = Time.get_ticks_msec()+3000
	while skills.boxes[1]!=-1 and Time.get_ticks_msec()<limit:
		pass_frame.call()
		OS.delay_msec(20)
	assert(skills.boxes[1]==-1)
	driver.character[27] = [potion]
	assert(shown.call()==100,"nhận thêm thuốc thì đặt lại")
	# Ô đã có thì không đè.
	bag.call(23,42,[potion,{1:10,2:42,9:3,10:1}],3)
	assert(shown.call()==42,"ô đã có thì giữ")
	field.items = items
	driver.character = before
	driver.role_id = 7
	driver.preferences.data = driver.preferences.defaults()
	skills.quick_items.clear()
	skills.boxes = {}
	driver.sent.clear()
	scene.take_frame()
	print("PASS đặt thuốc giúp người mới")

# Hình của nhánh chưa về thì hiện dáng đang mặc và báo đang tải, không để trống.
func check_spare():
	var field = scene.field
	var box = scene.view.dojo
	feed({2:1,3:1,16:KITS})
	field.suit = {"Armor":"a","Weapon":"","Head":"h","Mantle":"","Rider":""}
	field.visuals.parts = {}
	var shape := [[0,PlaceholderTexture2D.new(),[0,0,1,1,0,0],5]]
	field.wardrobe.cache[field.wardrobe.pose_key(field.suit,true,3,"NormalStand")] = [shape]
	scene.act({"op":"dojo","action":"open"})
	scene.settle()
	dojo.advance(0.01,true)
	scene.settle()
	assert(box.panel.visible and box.loading.visible and box.figure.poses and box.figure.poses[0]==shape)
	dojo.standing = dojo.Shown.STAND
	dojo.perform_with([shape],[],[])
	scene.settle()
	assert(not box.loading.visible and box.figure.poses)
	scene.act({"op":"dojo","action":"close"})
	field.visuals.erase("parts")
	print("PASS dáng có sẵn trong lúc tải")

# Không có gói 50155 thì không có gì đổi.
func check_silent():
	scene.take_frame()
	dojo.advance(0.1,true)
	scene.settle()
	assert(scene.game.desk.session.dojo==null and not scene.view.dojo.panel.visible and not sent())
	var rows := [{"id":5,"title":"[Chính] A"}]
	assert(is_same(dojo.tasks(rows),rows),"bảng nhiệm vụ giữ nguyên")
	scene.ui.screen().show_dojo(null,true)
	assert(not scene.view.dojo_hud.change.visible and not scene.view.dojo_hud.strip.visible)
	print("PASS không có gói thì game như cũ")

func check_first():
	# Chưa có danh sách phái thì hỏi lại đúng một lần.
	feed({11:Data.Next.CHOOSE})
	assert(sent()==["0:0:0"] and not scene.view.dojo.panel.visible)
	feed({11:Data.Next.CHOOSE,16:KITS})
	var box = scene.view.dojo
	assert(box.panel.visible and box.heading.text=="Chọn võ học" and box.accept.text=="Vào thử" and not box.close.visible)
	assert(box.state.faction==2 and box.state.route==1,"Thiên Vương chọn sẵn")
	assert(box.schools.size()==3 and box.schools[2].node.disabled and box.schools[2].note.text=="Chỉ nhận nữ")
	assert(box.named.text.begins_with("Chiêu 38") and box.words.text=="Mô tả 38")
	press(box.schools[0].node)
	assert(box.state.faction==1 and box.cells[1].node.visible)
	press(box.cells[1].node)
	assert(box.state.skill==24 and box.words.text=="Mô tả 24")
	press(box.schools[1].node)
	press(box.tabs[1])
	assert(box.state.route==2)
	press(box.accept)
	assert(sent()==["1:2:2"] and box.accept.disabled and box.accept.text=="Đang chờ…")
	# Đang chờ thì mọi nút im.
	press(box.schools[0].node)
	press(box.accept)
	assert(box.state.faction==2 and not sent())
	# Bị từ chối: mở khóa, hiện lý do.
	feed({11:Data.Next.CHOOSE,15:"Đang đánh nhau"})
	assert(not box.accept.disabled and box.tip.text=="Đang đánh nhau" and box.state.factions.size()==3,"kits rỗng thì giữ danh sách cũ")
	# Server im thì tự mở khóa.
	press(box.accept)
	sent()
	dojo.advance(dojo.PATIENCE+1,true)
	scene.settle()
	assert(not box.accept.disabled)
	press(box.accept)
	assert(sent()==["1:2:2"])
	# Gói đếm tới trước câu trả lời thì vẫn chờ.
	feed({11:Data.Next.CHOOSE,6:1})
	assert(box.panel.visible and box.accept.disabled)
	feed({1:2,2:2,3:2,4:"Thử chiêu",5:"Đánh người gỗ",6:3,7:10})
	assert(not box.panel.visible)
	print("PASS chọn lần đầu, khóa nút, từ chối, hết giờ chờ")

func check_tasks():
	scene.field.tasks.definitions = {"1":{"TaskClass":0},"2":{"TaskClass":1}}
	var rows:Array = dojo.tasks([{"id":1,"title":"Chính"},{"id":2,"title":"Phụ"}])
	assert(rows.size()==2 and rows[0].title=="[Tân thủ] Thử chiêu" and rows[0].progress=="3/10" and rows[1].id==2)
	scene.act({"op":"quest_detail","db":dojo.ROW,"mini":true})
	assert(not sent(),"chặng không có nơi tới thì bấm không làm gì")
	feed({1:3,2:2,3:2,11:Data.Next.GO})
	scene.act({"op":"quest_detail","db":dojo.ROW,"mini":true})
	assert(sent()==["2:0:0"])
	feed({1:3,2:2,3:2,11:Data.Next.NONE})
	print("PASS dòng nhiệm vụ")

func check_change():
	var box = scene.view.dojo
	scene.ui.screen().show_dojo(driver.dojo,true)
	assert(scene.view.dojo_hud.change.visible)
	press(scene.view.dojo_hud.change)
	assert(box.panel.visible and box.heading.text=="Đổi võ học" and box.close.visible and box.state.faction==2 and box.state.route==2)
	press(box.accept)
	assert(not box.panel.visible and not sent(),"đang đúng phái đó rồi")
	press(scene.view.dojo_hud.change)
	press(box.schools[0].node)
	press(box.accept)
	assert(sent()==["1:1:1"])
	feed({1:3,2:1,3:1})
	assert(not box.panel.visible)
	press(scene.view.dojo_hud.change)
	press(box.close)
	assert(not box.panel.visible and not sent())
	print("PASS đổi võ học")

func check_line():
	feed({1:3,2:1,3:1,12:"Võ sư",13:"Giỏi lắm!"})
	var hud = scene.view.dojo_hud
	scene.ui.screen().show_dojo(driver.dojo,true)
	assert(hud.strip.visible and hud.words.text=="Giỏi lắm!" and hud.strip.mouse_filter==Control.MOUSE_FILTER_IGNORE)
	feed({1:3,2:1,3:1,6:1})
	scene.ui.screen().show_dojo(driver.dojo,true)
	assert(hud.strip.visible,"gói không có câu mới thì giữ câu cũ")
	hud.left = 0
	scene.ui.screen().show_dojo(driver.dojo,true)
	assert(not hud.strip.visible)
	print("PASS câu thoại")

func check_join():
	var box = scene.view.dojo
	feed({1:10,2:1,3:1,11:Data.Next.JOIN})
	scene.act({"op":"quest_detail","db":dojo.ROW,"mini":true})
	assert(box.panel.visible and box.heading.text=="Bái sư")
	press(box.accept)
	assert(box.veil.visible and not sent() and "Thiếu Lâm" in box.question.text)
	press(box.again)
	assert(not box.veil.visible and box.panel.visible)
	press(box.accept)
	press(box.sure)
	assert(sent()==["3:1:1"] and not box.veil.visible and box.accept.disabled)
	feed({1:0,2:1,3:1,14:100})
	assert(not box.panel.visible and not scene.view.dojo_rite.visible)
	dojo.advance(0.5,true)
	scene.settle()
	var rite = scene.view.dojo_rite
	assert(rite.visible and rite.title.text=="Nhập môn Thiếu Lâm")
	rite.hide()
	feed({1:0,2:1,3:1,14:50})
	dojo.advance(1,true)
	scene.settle()
	assert(not rite.visible,"nghi lễ chỉ chạy một lần")
	scene.ui.screen().show_dojo(driver.dojo,true)
	assert(not scene.view.dojo_hud.change.visible)
	print("PASS bái sư, hộp xác nhận, nghi lễ")

func check_watching():
	scene.game.desk.watching = true
	feed({11:Data.Next.CHOOSE,16:KITS})
	dojo.advance(1,true)
	scene.act({"op":"dojo","action":"open"})
	scene.act({"op":"dojo","action":"go"})
	assert(not scene.view.dojo.panel.visible and not sent())
	feed({1:0,2:2,3:1})
	dojo.advance(1,true)
	scene.settle()
	assert(not scene.view.dojo_rite.visible)
	print("PASS xem bot thì chỉ đọc")
