extends SceneTree

# Phần gom dữ liệu cho hướng dẫn người chơi mới (KiemTheMobile#437): dữ liệu của game vào, lời dẫn và lệnh lưu ra.
const Desk = preload("res://src/game/desk.gd")
const Guide = preload("res://src/game/guide_desk.gd")
const Field = preload("res://src/game/field.gd")
const Scenario = preload("res://src/game/tutorial/module.gd").Scenario

const BENCH := {"product":0,"made":0,"needs":{},"gene":-1,"trade":0,"running":false}

var game := Field.new()
var desk := Desk.new()
var guide:Guide

func step(id:String,when:Array,done:=[{"is":"read"}]) -> Dictionary:
	return {"id":id,"when":when,"done":done,"times":1,"speaker":"","text":id,"targets":[],"gesture":"","dim":false}

func _init():
	call_deferred("verify")

func verify():
	root.add_child(game)
	desk.field = game
	guide = Guide.new(desk)
	for pair in Desk.fields():
		desk.session[pair[0]] = preload("res://libs/gamedata/src/module.gd").Frame.new().get(pair[1]).get(pair[0])
	desk.context = {"level":5,"faction":0,"route":0}
	desk.session.merge({"phase":"playing","role":7,"vitals":{"level":5}},true)
	game.online = true
	game.alive = true
	game.map_id = 6
	game.hero = Vector2(110,50)
	assert(guide.off(),"gói không có kịch bản")
	guide.open({"schema":Scenario.SCHEMA,"speakers":{},"guides":[{"id":"g","newcomer":true,"stop":[{"is":"quest","id":9.0,"state":"done"}],
		"steps":[step("a",[{"is":"quest","id":2.0,"state":"offered"}])]}]})
	guide.advance(0.1,true,BENCH)
	assert(guide.cue==null and guide.off() and desk.take_orders().is_empty(),"chưa đọc xong tiến độ thì im")

	# Nhiệm vụ: kế tiếp, đang làm, đủ để trả, chưa đủ cấp. Nhiệm vụ phụ không tính.
	desk.session.guide_progress = {}
	var rows := {"1":{"ID":1.0,"TaskClass":0.0,"PrevTask":-1.0,"NextTask":2.0,"TargetType":0.0,"TargetNum":1.0,"MinLevel":1.0,"MaxLevel":150.0},
		"2":{"ID":2.0,"TaskClass":0.0,"PrevTask":1.0,"NextTask":-1.0,"TargetType":2.0,"TargetNum":8.0,"MinLevel":5.0,"MaxLevel":150.0},
		"5":{"ID":5.0,"TaskClass":5.0,"PrevTask":-1.0,"NextTask":-1.0,"TargetType":1.0,"TargetNum":1.0,"MinLevel":1.0,"MaxLevel":150.0}}
	game.tasks.start(rows,[{1:50,2:5,3:0,4:0,5:0}],[{1:0,2:1}])
	desk.session.revival = {"close":true}                      # server gửi tin này mỗi lần máu đổi, không phải bảng đang mở
	guide.advance(0.1,true,BENCH)
	print(guide.sight.quest," ",guide.sight.completed)
	assert(guide.sight.quest=={"id":2,"type":2,"state":"offered"} and guide.sight.completed.has(1))
	assert(guide.cue.id=="a" and not guide.off())
	var saved := desk.take_orders()
	assert(saved.size()==1 and saved[0].op=="save_guide" and saved[0].data=={"skipped":false,"seen":{}})
	desk.session.vitals.level = 4
	assert(guide.quest(4).is_empty(),"chưa đủ cấp thì chưa có việc để chỉ")
	desk.session.vitals.level = 5
	game.tasks.start(rows,[{1:51,2:2,3:3,4:0,5:0}],[{1:0,2:1}])
	assert(guide.quest(5)=={"id":2,"type":2,"state":"taken"})
	game.tasks.active[0][3] = 8
	assert(guide.quest(5).state=="ready")
	game.tasks.start(rows,[{1:52,2:1,3:0,4:0,5:0}],[{1:0,2:-1}])
	assert(guide.quest(5)=={"id":1,"type":0,"state":"ready"},"gặp người thì nhận xong là trả được")
	game.tasks.start(rows,[{1:51,2:2,3:8,4:0,5:0}],[{1:0,2:1}])

	# Túi, chỗ đứng, điểm.
	game.items = {"70":{"IsEquip":true,"DetailType":2.0,"ReqProp":[]},"80":{"IsEquip":false}}
	game.inventory.slots = {0:{2:80,9:3},1:{2:80,9:2}}
	desk.session.profiles = [{"allocated":true},{1:{1:12},2:false}]
	desk.session.points = 4
	guide.advance(0.1,true,BENCH)
	var sight := guide.sight
	assert(sight.items=={80:5} and not sight.wearable and sight.points==12 and sight.skill_points==4)
	assert(sight.cell==Vector2i(5,2) and sight.map_id==6 and not sight.mount and not sight.joined)
	game.inventory.slots = {0:{2:70,9:1}}
	guide.advance(0.1,true,BENCH)
	assert(sight.wearable,"có kiếm trong túi mà ô vũ khí trống")
	game.inventory.worn = {3:{2:70}}
	game.inventory.slots = {0:{2:70,9:1}}
	guide.advance(0.1,true,BENCH)
	assert(not sight.wearable,"đã đeo vũ khí rồi")

	# Đánh dấu cho ui: món cần dùng, món mặc được, món còn thiếu ở tiệm, dòng nhiệm vụ trong hội thoại, thẻ nhiệm vụ chính.
	rows["2"].merge({"TargetType":4.0,"PropsName":"80","TargetNum":2.0,"Title":"Đốt pháo"},true)
	game.items["80"] = {"IsEquip":false}
	game.inventory.worn = {}
	game.inventory.slots = {0:{2:70,9:1},1:{2:80,9:1}}
	game.tasks.start(rows,[{1:51,2:2,3:0,4:0,5:0}],[{1:0,2:1}])
	game.tracked = [{"id":2,"db":51},{"id":5,"db":50}]
	desk.show("bag",{"cells":{"slots":{0:{"source":{2:70},"equip":true,"blocked":false},1:{"source":{2:80},"equip":false,"blocked":false}}}})
	var talk := {"choices":{2:"Ta sẽ quay lại sau",8888:"Kết thúc"}}
	desk.show("dialogue",{"state":talk})
	guide.advance(0.1,true,BENCH)
	var cells:Dictionary = desk.take_views()[0].data.cells.slots
	assert(cells[0].wearable and not cells[0].goal and cells[1].goal and not cells[1].wearable)
	assert(not talk.has("quest"),"câu để sau không phải dòng nhiệm vụ")
	assert(game.tracked[0].main and not game.tracked[1].has("main"))
	rows["1"].Title = "Gặp gỡ"
	rows["5"].Title = "Việc phụ"
	talk.choices = {5:"[Nhiệm Vụ]Việc phụ",1:"[Nhiệm Vụ]Gặp gỡ",8888:"Kết thúc"}
	guide.answer(talk,2)
	assert(talk.quest==1,"server đưa nhiệm vụ chính khác thì chỉ dòng đó, không chỉ nhiệm vụ phụ")
	talk.erase("quest")
	talk.choices = {1:"Tiếp nhận",0:"Ta sẽ làm sau"}
	var before:Dictionary = guide.sight.quest
	guide.sight.quest = {"id":2,"type":4,"state":"offered"}
	guide.answer(talk,2)
	assert(talk.quest==1,"bảng Tiếp nhận của đúng nhiệm vụ đó")
	guide.sight.quest = before
	talk.erase("quest")
	talk.choices = {8888:"Kết thúc"}
	talk.choices[2] = "[Nhiệm Vụ]Đốt pháo"
	desk.show("dialogue",{"state":talk})
	desk.show("dialogue",{"state":{"close":true}})
	rows["2"].TargetType = 3.0
	game.tasks.start(rows,[{1:51,2:2,3:0,4:0,5:0}],[{1:0,2:1}])
	desk.show("shop",{"state":{"offers":[{"source":{2:80}},{"source":{2:70}},{}]}})
	guide.advance(0.1,true,BENCH)
	assert(talk.quest==2)
	assert(desk.take_views()[-1].data.state.offers.map(func(row): return row.goal)==[1,0,0],"cần 2, đã có 1")

	# Nhiệm vụ bắt chế tạo (#465): tiệm đánh dấu nguyên liệu của món đó, có món rồi thì thôi.
	var kept:Dictionary = game.tables
	game.tables = {"trades":{"TotalRecipe":[{"ListProduceOut":[{"ItemTemplateID":9.0}],"ListStuffRequest":[{"ItemTemplateID":70.0,"Number":1.0}]},
		{"ListProduceOut":[{"ItemTemplateID":90.0}],"ListStuffRequest":[{"ItemTemplateID":81.0,"Number":2.0}]}]}}
	rows["2"].merge({"TargetType":10.0,"PropsName":"90","TargetNum":1.0},true)
	game.tasks.start(rows,[{1:51,2:2,3:0,4:0,5:0}],[{1:0,2:1}])
	desk.show("shop",{"state":{"offers":[{"source":{2:81}},{"source":{2:70}},{}]}})
	guide.advance(0.1,true,BENCH)
	assert(desk.take_views()[-1].data.state.offers.map(func(row): return row.goal)==[2,0,0],"cần 2 nguyên liệu")
	guide.sight.items = {90:1}
	assert(guide.stuff(2).is_empty(),"đã có món cần chế thì không mua nữa")
	game.tables = kept
	rows["2"].merge({"TargetType":3.0,"PropsName":"80","TargetNum":2.0},true)
	game.tasks.start(rows,[{1:51,2:2,3:0,4:0,5:0}],[{1:0,2:1}])

	# Món xem gần nhất trong Kỹ Năng Sống còn thiếu gì thì tiệm đánh dấu, khi nhiệm vụ không cần món nào.
	rows["2"].TargetType = 1.0
	game.tasks.start(rows,[{1:51,2:2,3:0,4:0,5:0}],[{1:0,2:1}])
	desk.show("shop",{"state":{"offers":[{"source":{2:81}},{"source":{2:70}}]}})
	guide.advance(0.1,true,BENCH.merged({"needs":{70:5}},true))
	assert(desk.take_views()[-1].data.state.offers.map(func(row): return row.goal)==[0,5])
	# Bán món giá 0: tiền không đổi, chỉ có túi báo đổi. Tiệm phải nhận lại dấu theo túi mới, không đợi trả lời khác của server.
	var bag = preload("res://src/game/bag_desk.gd").new(desk)
	bag.shop = {"open":true,"offers":[{"id":1,"maximum":9,"source":{2:70}}]}
	bag.funds = desk.session.funds.duplicate()
	desk.surface.panels = {"shop":true}
	desk.session.bag_events = []
	bag.shops()
	assert(desk.take_views().is_empty(),"túi không đổi thì không báo gì")
	desk.session.bag_events = [{}]
	bag.shops()
	guide.advance(0.1,true,BENCH.merged({"needs":{70:5}},true))
	var news:Array = desk.take_views().filter(func(view): return view.panel=="shop")
	assert(news.size()==1 and not news[0].data.state.open and news[0].data.state.offers[0].goal==5,"bán xong phải tính lại món cần mua")
	desk.session.bag_events = []
	desk.surface.panels = {}
	assert(guide.handle("guide_start",{"name":"crafting"}) and desk.take_views()[-1].panel=="notice","gói chưa có lượt này thì báo")
	rows["2"].TargetType = 3.0
	game.tasks.start(rows,[{1:51,2:2,3:0,4:0,5:0}],[{1:0,2:1}])

	# Nút của khung lời dẫn.
	desk.take_orders()
	assert(guide.handle("guide_skip",{}) and guide.off())
	guide.advance(0.1,true,BENCH)
	assert(guide.cue==null and desk.take_orders()[0].data.skipped)
	assert(guide.handle("guide_restart",{}) and not guide.off() and not guide.handle("bag",{}))
	game.tasks.start(rows,[],[{1:0,2:1}])
	guide.advance(0.1,true,BENCH)
	assert(guide.cue.id=="a")
	assert(guide.handle("guide_next",{"id":"a"}))
	guide.advance(0.1,true,BENCH)
	var orders := desk.take_orders()
	assert(guide.cue==null and orders[-1].data=={"skipped":false,"seen":{"a":1}})
	# infra đổi Hero.guide_progress theo lệnh lưu: không được đọc lại giữa chừng.
	desk.session.guide_progress = {"skipped":true,"seen":{}}
	guide.advance(0.1,true,BENCH)
	assert(not guide.off())
	desk.session.phase = "loading_region"
	guide.advance(0.1,false,BENCH)
	assert(guide.role==7 and guide.cue==null)
	desk.session.phase = "roles"
	guide.advance(0.1,false,BENCH)
	assert(guide.role==-1 and guide.off())
	# Đang xem bot: không hiện, không lưu.
	desk.session.phase = "playing"
	desk.watching = true
	guide.advance(0.1,true,BENCH)
	assert(guide.role==-1 and desk.take_orders().is_empty())
	# Chuỗi tân thủ (KiemTheMobile#517): người mới chưa có nhiệm vụ nào vẫn thấy lời dẫn của chặng, phái thử không tính là đã vào phái.
	desk.watching = false
	desk.session.guide_progress = {}
	game.tasks.start({},[],[])
	guide.open({"schema":Scenario.SCHEMA,"speakers":{},"guides":[{"id":"d","newcomer":true,"stop":[{"is":"joined"}],"steps":[step("v",[{"is":"dojo","stage":3.0}])]}]})
	var trial := preload("res://libs/gamedata/src/module.gd").Dojo.new()
	trial.stage = 3
	desk.session.dojo = trial
	desk.session.faction = 2
	guide.advance(0.1,true,BENCH)
	guide.advance(0.1,true,BENCH)
	assert(guide.cue and guide.cue.id=="v" and not guide.sight.joined,"lời dẫn theo chặng")
	trial.stage = 0
	guide.advance(0.1,true,BENCH)
	assert(guide.sight.joined and guide.cue==null)
	game.queue_free()
	print("PASS hướng dẫn người mới đọc đúng dữ liệu của game")
	quit()
