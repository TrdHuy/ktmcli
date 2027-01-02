extends SceneTree
# Chiêu mượn sau bái sư (KiemTheMobile#517): trường 9 của skill_data. Bảng Kỹ Năng tính trên cấp đã học, chỗ khác dùng đủ cấp.
const Driver = preload("res://src/infra/network/driver.gd")
const Codec = preload("res://src/infra/network/proto.gd")
const Frames = preload("res://tests/social_wire.gd")
const Model = preload("res://src/game/skill_tree.gd")
const Spells = preload("res://src/game/spells.gd")
const Quick = preload("res://src/game/quickbar.gd")
const Board = preload("res://src/ui/skill_tree.gd")
const FACTION := {"Subs":{"1":{"ID":1,"Name":"A","SkillIDs":[38,43,47]}}}

func _initialize():
	run.call_deferred()

func skills() -> Dictionary:
	var book := {}
	for id in [38,43,47]:
		book[str(id)] = {"ID":id,"Name":"Chiêu %d"%id,"RequireLevel":5,"MaxSkillLevel":20,"Icon":"","ShortDesc":"","FullDesc":"","RawPropertiesConfig":"none"}
	return book

# Gói như server ghi: có cả trường 8 là kinh nghiệm.
func packet(rows:Array) -> PackedByteArray:
	var body := PackedByteArray()
	Codec.append_value(body,1,"int",6)
	for row in rows:
		var item:PackedByteArray = Codec.encode("skill_data",row)
		item.append_array([64,6])
		body.append(18)
		body.append(item.size())
		body.append_array(item)
	return Frames.frame(45000,body)

func run():
	var driver := Driver.new()
	driver.active = true
	driver.role_id = 7
	driver.character = {1:7}
	var row := {1:0,2:38,3:10,4:0,5:0,6:0,7:true}
	driver.ingest(packet([row.merged({9:9}),row.merged({2:43},true),row.merged({2:47,3:10,9:10},true)]))
	var learned:Array = driver.character[28]
	assert(driver.character[49]==6 and learned.map(func(item): return [item[2],item[3],item[9]])==[[38,10,9],[43,10,0],[47,10,10]])
	assert(Quick.known(learned,38)[3]==10,"ra chiêu dùng đủ cấp")

	var model := Model.new()
	model.load_rows(FACTION,1,10,6,learned,skills(),1)
	model.choose(1)
	var rows := {}
	for item in model.view().rows:
		rows[item.id] = item
	assert(learned[0][3]==10,"không đổi dữ liệu của phiên")
	assert([rows[38].level,rows[38].lent,rows[38].maximum,rows[38].more]==[1,9,6,true],"cấp 10 thì học tới 6")
	assert([rows[43].level,rows[43].has("lent"),rows[43].more]==[10,false,false],"không mượn thì như cũ")
	assert([rows[47].level,rows[47].lent,rows[47].learned,rows[47].more]==[0,10,false,true],"chưa học mà đang mượn thì vẫn cộng được")
	var at:int = model.groups[1].rows.find_custom(func(item): return item.id==38)
	for i in 8:
		model.adjust(at,1)
	assert(model.order()=={"route":1,"changes":{38:5}} and model.remaining==1,"cộng tới cấp tối đa của cấp đã học")
	assert(model.view().rows[at].level==6 and model.view().rows[at].lent==4,"cộng thêm thì phần mượn bớt đi")
	assert(not model.needs_refresh(learned,1,6))

	var spells := Spells.new({"skills":skills(),"curves":{},"enchant":{}})
	var lines := func(id:int) -> String:
		var index:int = model.groups[1].rows.find_custom(func(item): return item.id==id)
		return str(model.details(index,spells,{},{},0).main.lines)
	assert("10/20" in lines.call(38) and "Đã học 1, đang mượn 9 cấp" in lines.call(38))
	assert("Cấp hiện tại" in lines.call(47) and not "mượn" in lines.call(43))

	# Không có trường 9: mọi số y như bảng cũ tính.
	driver.ingest(packet([row,row.merged({2:43,3:0},true)]))
	model.load_rows(FACTION,1,10,6,driver.character[28],skills(),1)
	model.choose(1)
	assert(model.borrowed.is_empty() and model.view()==model.core.view())

	var window := Board.new()
	root.add_child(window)
	model.load_rows(FACTION,1,10,6,learned,skills(),1)
	model.choose(1)
	window.display(model.view())
	assert(window.cells[at].level.text=="1 · mượn 9" and window.cells[at].level.size.x+263<517)
	for i in 5:
		model.adjust(at,1)
	window.display(model.view(),at)
	assert(window.cells[at].level.text=="6 · mượn 4")
	driver.free()
	window.free()
	print("PASS chiêu mượn sau bái sư")
	quit()
