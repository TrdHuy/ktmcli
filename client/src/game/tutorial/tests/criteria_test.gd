extends RefCounted

# Tiêu chí xong của hướng dẫn: chạy bản thật.
const Tutorial = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

func row(id:String,when:Array,done:Array,extra:={}) -> Dictionary:
	return {"id":id,"when":when,"done":done,"times":1,"speaker":"","text":"Câu "+id,"targets":[],"gesture":"","dim":false}.merged(extra,true)

func script(steps:Array,stop:=[{"is":"quest","id":9.0,"state":"done"}]) -> Dictionary:
	return {"schema":Tutorial.Scenario.SCHEMA,"speakers":{"lam":{"name":"Thu Lâm","portrait":"anh_lam"}},
		"guides":[{"id":"tan-thu","newcomer":true,"stop":stop,"steps":steps}]}

func scene(quest:={"id":1,"type":0,"state":"taken"}) -> Tutorial.Sight:
	var sight := Tutorial.Sight.new()
	sight.ready = true
	sight.elapsed = 1.0
	sight.map_id = 5
	sight.quest = quest
	return sight

func play(steps:Array,progress:={}) -> Tutorial.Tutorial:
	var tutorial := Tutorial.make()
	tutorial.open(script(steps))
	tutorial.resume(progress)
	return tutorial

func shown(tutorial:Tutorial.Tutorial,sight:Tutorial.Sight) -> String:
	var cue := tutorial.step(sight)
	return cue.id if cue else ""

func run(_root:Node):
	kinds()
	holding()
	veterans()
	counting()
	broken()
	called()
	return problems

# Mỗi loại điều kiện: chưa đủ thì không hiện, đủ thì hiện, "not" thì ngược lại. Số viết kiểu float như JSON đọc ra.
func kinds():
	var cases := {
		"quest":[{"id":1.0,"state":"taken"},func(_s): pass,func(s): s.quest.state = "ready"],
		"quest_type":[{"type":2.0},func(s): s.quest.type = 2,func(_s): pass],
		"quest_ready":[{},func(s): s.quest.state = "ready",func(_s): pass],
		"quest_any":[{},func(_s): pass,func(s): s.quest = {}],
		"level":[{"min":10.0},func(s): s.level = 10,func(s): s.level = 9],
		"joined":[{},func(s): s.joined = true,func(_s): pass],
		"points":[{},func(s): s.points = 1,func(_s): pass],
		"skill_points":[{},func(s): s.skill_points = 1,func(_s): pass],
		"wearable":[{},func(s): s.wearable = true,func(_s): pass],
		"item":[{"id":77.0},func(s): s.items = {77:1},func(s): s.items = {77:0}],
		"mount":[{},func(s): s.mount = true,func(_s): pass],
		"riding":[{},func(s): s.riding = true,func(_s): pass],
		"map":[{"id":5.0},func(_s): pass,func(s): s.map_id = 6],
		"moved":[{"cells":0.0},func(_s): pass,null],
		"pathing":[{},func(s): s.pathing = true,func(_s): pass],
		"fighting":[{},func(s): s.fighting = true,func(_s): pass],
		"auto":[{},func(s): s.auto = true,func(_s): pass],
		"panel":[{"name":"bag"},func(s): s.panels = {"bag":true},func(s): s.panels = {"shop":true}],
		"product":[{"id":7.0},func(s): s.product = 7,func(s): s.product = 8],
		"crafted":[{},func(s): s.crafted = 1,func(_s): pass],
		"craft_gene":[{"gene":1.0},func(s): s.craft_gene = 1,func(s): s.craft_gene = 0],
		"craft_trade":[{"id":6.0},func(s): s.craft_trade = 6,func(s): s.craft_trade = 7],
		"crafting":[{},func(s): s.crafting = true,func(_s): pass],
		"dojo":[{"stage":2.0},func(s): s.dojo = 2,func(s): s.dojo = 3],
		"idle":[{"seconds":1.0},func(_s): pass,func(s): s.touched = true],
	}
	check(cases.size()==Tutorial.Scenario.CONDITIONS.size()-2,"phải thử mọi loại điều kiện trừ read, started")
	var busy := scene()
	busy.dojo = 2
	check(shown(play([row("a",[{"is":"level","min":1.0}],[])],{"skipped":false,"seen":{}}),busy)!="a","trong chuỗi tân thủ thì bước chung phải im")
	for kind in cases:
		var rule:Dictionary = {"is":kind}.merged(cases[kind][0])
		var good := scene()
		cases[kind][1].call(good)
		var saved := {"skipped":false,"seen":{}}
		check(shown(play([row("a",[rule],[])],saved),good)=="a","%s đủ thì hiện"%kind)
		check(shown(play([row("a",[rule.merged({"not":true})],[])],saved),good)=="","%s đảo thì ẩn"%kind)
		if cases[kind][2]:
			var bad := scene()
			cases[kind][2].call(bad)
			check(shown(play([row("a",[rule],[])],saved),bad)=="","%s chưa đủ thì ẩn"%kind)
	var returned := scene()
	returned.completed = {3:true}
	check(shown(play([row("a",[{"is":"quest","id":3.0,"state":"done"}],[])]),returned)=="a","nhiệm vụ đã trả là done")

func holding():
	var bag_open := {"is":"panel","name":"bag"}
	var tutorial := play([row("trước",[{"is":"joined"}],[]),
		row("túi",[{"is":"quest_any"}],[bag_open],{"times":2,"speaker":"lam","dim":true,"targets":["hud.bag"],"gesture":"tap"}),
		row("nhắc",[{"is":"quest_any"},bag_open.merged({"not":true})],[bag_open],{"times":0})])
	var sight := scene()
	var cue := tutorial.step(sight)
	check(cue.id=="túi" and cue.speaker=="Thu Lâm" and cue.portrait=="anh_lam" and cue.dim and cue.targets==["hud.bag"] and cue.gesture=="tap" and not cue.next,"lời dẫn phải lấy đủ từ kịch bản")
	tutorial.take_progress()
	sight.joined = true
	check(tutorial.step(sight)==cue,"bước khác vừa đủ điều kiện không được chen ngang")
	sight.fighting = true
	check(tutorial.step(sight)==cue and not cue.dim,"đang đánh thì không làm tối")
	sight.fighting = false
	sight.joined = false
	tutorial.next("túi")
	check(tutorial.step(sight)==cue,"bước phải làm thật thì nút Tiếp không cho qua")
	for turn in 2:
		sight.panels = {"bag":true}
		tutorial.step(sight)
		check(tutorial.take_progress().get("seen",{}).get("túi")==turn+1,"làm xong thì đếm một lần")
		sight.panels = {}
		tutorial.step(sight)
	for turn in 3:
		check(shown(tutorial,sight)=="nhắc","times 0 thì nhắc lại mãi")
		sight.panels = {"bag":true}
		check(shown(tutorial,sight)=="","mở túi rồi thì thôi nhắc")
		sight.panels = {}
	check(tutorial.take_progress().is_empty(),"lời nhắc lặp lại không làm máy phải ghi")
	sight.completed = {9:true}
	check(shown(tutorial,sight)=="","đủ điều kiện dừng thì cả phần im, kể cả bước đang hiện")
	# Tiến độ đọc lại từ JSON.
	var again := play([row("túi",[{"is":"quest_any"}],[bag_open],{"times":2})],{"skipped":false,"seen":{"túi":2.0}})
	check(shown(again,scene())=="","đã xem đủ số lần thì vào lại không hiện nữa")
	again.restart()
	check(shown(again,scene())=="túi" and again.take_progress()=={"skipped":false,"seen":{}},"bật lại thì quên các bước đã xem")
	again.skip()
	again.close()
	again.resume({})
	check(not again.skipped() and again.take_progress().is_empty(),"đổi nhân vật không mang theo tiến độ của người trước")

func veterans():
	var steps := [row("a",[],[])]
	var tutorial := play(steps)
	var sight := scene({})
	check(shown(tutorial,sight)=="" and tutorial.take_progress().is_empty(),"chưa có nhiệm vụ nào thì chờ, chưa kết luận")
	sight.completed = {9:true}
	check(shown(tutorial,sight)=="" and tutorial.skipped() and tutorial.take_progress().skipped,"nhân vật cũ thì coi như đã bỏ qua")
	tutorial.restart()
	check(shown(tutorial,scene())=="a","nhân vật cũ vẫn bật lại được")
	tutorial = play(steps)
	check(shown(tutorial,scene())=="a" and tutorial.take_progress()=={"skipped":false,"seen":{}},"người mới thì nhớ ngay là người mới")

func counting():
	var tutorial := play([row("đi",[],[{"is":"moved","cells":3.0}]),row("yên",[{"is":"idle","seconds":3.0}],[])])
	var sight := scene()
	tutorial.step(sight)
	sight.pathing = true
	sight.cell = Vector2i(9,0)
	check(shown(tutorial,sight)=="đi","tự tìm đường không tính là tự đi")
	sight.pathing = false
	sight.map_id = 6
	sight.cell = Vector2i(50,50)
	check(shown(tutorial,sight)=="đi","sang bản đồ khác không tính là đi")
	for i in 3:
		sight.cell += Vector2i(1,1)
		check(shown(tutorial,sight)==("đi" if i<2 else ""),"đi chéo ba ô là xong")
	sight.touched = true
	tutorial.step(sight)
	sight.touched = false
	for i in 3:
		check(shown(tutorial,sight)==("yên" if i==2 else ""),"đủ ba giây không chạm mới nhắc")

func broken():
	for bad in [{},{"schema":"khac"},{"schema":Tutorial.Scenario.SCHEMA},{"schema":Tutorial.Scenario.SCHEMA,"speakers":{},"guides":[3,{"id":"x"}]}]:
		var dead := Tutorial.make()
		dead.open(bad)
		dead.resume({})
		check(dead.step(scene())==null and dead.take_progress().is_empty(),"kịch bản hỏng thì như không có")
	var tutorial := play([row("lạ",[{"is":"chua-co"}],[]),row("thiếu",[{"is":"level"}],[]),row("đọc",[{"is":"read"}],[]),
		row("sai",[{"is":"quest","id":1.0,"state":"la"}],[]),7,row("được",[],[{"is":"read"}])])
	check(shown(tutorial,scene())=="được","bước client không hiểu thì bỏ đúng bước đó")

# Lượt người chơi tự bấm: chạy cả khi đã bỏ qua, theo thứ tự, không đụng tiến độ, bấm lại thì từ đầu.
func called():
	var mine := {"is":"started","name":"crafting"}
	var read := [{"is":"read"}]
	var steps := [row("thường",[{"is":"quest_any"}],read),row("một",[mine],read),
		row("thiếu",[mine,{"is":"item","id":5.0,"not":true}],[{"is":"item","id":5.0}]),
		row("chế",[mine,{"is":"item","id":5.0}],[{"is":"crafted"}]),row("hết",[mine],read)]
	var sight := scene()
	sight.crafted = 3
	var tutorial := play(steps,{"skipped":true,"seen":{"một":1}})
	check(shown(tutorial,sight)=="" and not tutorial.start("khác"),"chưa bấm thì im, tên lạ thì false")
	check(tutorial.start("crafting") and shown(tutorial,sight)=="một" and tutorial.step(sight).called,"bấm thì chạy dù đã bỏ qua")
	tutorial.next("một")
	check(shown(tutorial,sight)=="thiếu","bước sau")
	sight.items = {5:1}
	check(shown(tutorial,sight)=="chế","đủ món thì sang bước chế")
	sight.items = {}
	sight.crafted = 4
	check(shown(tutorial,sight)=="hết","chế xong hết nguyên liệu cũng không quay lại bước mua")
	tutorial.next("hết")
	check(shown(tutorial,sight)=="" and tutorial.skipped() and tutorial.take_progress().is_empty(),"hết lượt thì im, không đổi tiến độ")
	check(tutorial.start("crafting") and shown(tutorial,sight)=="một","bấm lại thì từ đầu")
	tutorial.skip()
	check(shown(tutorial,sight)=="" and tutorial.take_progress().is_empty(),"bấm Dừng thì chỉ dừng lượt đó")
	tutorial = play([steps[0],row("bảng",[mine,{"is":"panel","name":"crafting"}],read)],{"skipped":false,"seen":{}})
	tutorial.start("crafting")
	check(shown(tutorial,sight)=="","bỏ ngang thì chờ một lúc")
	for i in 9:
		tutorial.step(sight)
	check(shown(tutorial,sight)=="thường","bỏ ngang lâu thì hết lượt, phần thường hiện lại")
	tutorial = play(steps,{"skipped":false,"seen":{}})
	check(shown(tutorial,sight)=="thường" and not tutorial.step(sight).called,"chưa bấm thì chỉ bước thường")
	tutorial.start("crafting")
	check(shown(tutorial,sight)=="một","đang trong lượt thì phần khác nhường")
	tutorial.skip()
	check(shown(tutorial,sight)=="thường" and not tutorial.skipped(),"dừng lượt thì về phần đang dở")
