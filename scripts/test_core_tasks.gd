extends SceneTree

const Tasks = preload("res://game/tasks.gd")
const Driver = preload("res://infra/network/driver/session.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
const Box = preload("res://game/task_box.gd")
const Mini = preload("res://game/mini_tasks.gd")

func _initialize():
	await process_frame
	var mode := str(ProjectSettings.get_setting("ktmcore/tasks","script"))
	assert(mode in ["script","compare","native"])
	check_packets(mode)
	check_targets()
	if "--catalog" in OS.get_cmdline_user_args():
		check_catalog()
	print("PASS tasks ",mode)
	quit()

func check_packets(mode:String):
	var driver := Driver.new()
	var book := Tasks.new()
	var rows := {}
	for id in [1,2,3,4]:
		rows[str(id)] = {"ID":id,"TaskClass":0,"PrevTask":-1 if id==1 else id-1,"NextTask":id+1,
			"Title":"A","TargetNum":5,"TargetType":2,"SourceMapCode":8,"SourceNPC":78,
			"DestNPC":200,"DestMapCode":9,"TargetMapCode":3,"TargetNPC":120,
			"MinLevel":1,"MaxLevel":60,"DoingTalk":"B","Taskaward":"5,3#bad#3,4#5,1,1",
			"Experienceaward":2000,"Bac":0,"BacKhoa":100,"DongKhoa":0,"PropsName":""}
	book.start(rows,[],[{1:0,2:2},{1:0,2:1}])
	assert((book.core!=null)==(mode!="script"))
	assert(book.latest=={0:2} and book.completed=={1:true,2:true})
	assert(book.goal(3,60)=={"map":8,"type":"npc","id":78,"pickup":true})
	assert(book.goal(3,61).is_empty())
	var next := Mini.build(book,1,{},{"78":"A"},{},{},3,{})
	assert(next.size()==1 and next[0].goal.pickup and next[0].db==-1)
	driver.receive_task(125,Proto.encode("task_data",{1:-1000}))
	driver.receive_task(125,Proto.encode("task_data",{1:-5}))
	var rejected := driver.take_tasks()
	assert(book.receive(rejected[0]).contains("đầy"))
	assert(book.receive(rejected[1]).contains("thử lại"))
	assert(book.active.is_empty())
	for db in [75,75,76]:
		driver.receive_task(125,Proto.encode("task_data",{1:db,2:3,3:0}))
	for event in driver.take_tasks():
		event.data[99] = "retained"
		assert(book.receive(event).is_empty())
	assert(book.active.size()==2 and is_same(book.by_db(75),book.by_id(3)))
	var first := book.by_db(75)
	assert(book.goal(3,1).type=="monster")
	driver.receive_task(139,"75:3:5:4:3".to_utf8_buffer())
	book.receive(driver.take_tasks().front())
	assert(first[3]==5 and first[4]==4 and first[5]==3 and first[99]=="retained")
	assert(book.goal(3,1).type=="npc")
	var detail := book.detail(3,1,{"5":{"Name":"C","IconBundleDir":"dir","Icon":"a","Series":3}},{"dir/a":[4]})
	assert(detail.db==75 and detail.progress=="5/5" and detail.items.size()==2)
	assert(detail.items[0].source[13]==3 and detail.items[0].icon==[4])
	var tracked := Mini.build(book,1,{},{"200":"A","120":"B"},{},{},3,{})
	assert(tracked.size()==2 and tracked[0].db==76 and tracked[1].done)
	driver.receive_task(139,"75:3:-2:0:0".to_utf8_buffer())
	book.receive(driver.take_tasks().front())
	assert(first[3]==-2 and book.completed.has(3) and book.next(0).ID==4)
	assert(book.chain(0)[2].done and book.by_id(3)[1]==76)
	driver.receive_task(156,Proto.encode("task_data",{1:76,2:3}))
	assert(book.receive(driver.take_tasks().front()).contains("Hủy") and book.active.is_empty())
	var row := {1:9876543210,2:4,3:0,99:"opaque"}
	book.start(rows,[row],[])
	assert(not is_same(book.active[0],row) and book.by_db(row[1])[99]=="opaque")
	assert(book.receive({"command":139,"data":[row[1],4,-1,0,0]}).contains("Hủy"))
	assert(book.active.is_empty() and book.completed.is_empty() and row[3]==0)
	book.start(rows,[{1:100,2:3,3:1},{1:101,2:99,3:0}],[])
	assert(book.receive({"command":139,"data":[100,3,-2,0,0]}).is_empty())
	assert(book.completed.is_empty() and book.latest.is_empty())
	assert(book.receive({"command":139,"data":[101,99,-2,0,0]}).is_empty())
	assert(Mini.build(book,1,{},{},{},{},3,{})[0].title=="Unknow Task")
	assert(book.mismatches==0)
	driver.free()

func check_targets():
	var book := Tasks.new()
	for kind in range(-1,14):
		var row := {"ID":8,"Title":"A","TaskClass":5,"TargetNum":5,"TargetType":kind,
			"DestNPC":200,"DestMapCode":-1,"TargetMapCode":3,"TargetNPC":120,
			"PropsName":"5, 6","TargetPos":"-1|-1"}
		book.start({"8":row},[{1:17,2:8,3:0}],[])
		for value in [0,1,4,5]:
			var valid := kind>=0 and kind<=12
			assert(book.ready({2:8,3:value})==(valid and value>=(1 if kind in [0,8,9] else 5)))
		assert(book.goal(8,42)==Tasks.destination(row,false))
		var args := [{"5":{"Name":"A"},"6":{"Name":"B"}},{"200":"M","120":"N"},{"3":{"Name":"C"}},
			{"-1":{"name":"D","maps":[3]}},3,{"npc":[[200,"NPC",60,40],[200,"NPC",120,160]]}]
		for done in [false,true]:
			var hint:Dictionary = Box.objective.callv([book,8,done]+args)
			if kind==4 and not done:
				assert(hint.goal.point==Vector2(120,160))
				args[3]["-1"].maps = [3.0]
				var decoded:Dictionary = Box.objective.callv([book,8,done]+args)
				assert(decoded==hint)
				args[3]["-1"].maps = [30.0]
				var away:Dictionary = Box.objective.callv([book,8,done]+args)
				assert(not away.goal.has("point"))
		assert(book.title(row)=="[Phụ] A" and book.task_color(8)==Color("61ddff"))
	assert(book.mismatches==0)

func check_catalog():
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var data:Dictionary = JSON.parse_string(archive.read_file("journal.json").get_string_from_utf8())
	var items:Dictionary = JSON.parse_string(archive.read_file("items.json").get_string_from_utf8())
	var maps:Dictionary = JSON.parse_string(archive.read_file("tables.json").get_string_from_utf8()).maps
	var groups:Dictionary = JSON.parse_string(archive.read_file("travel.json").get_string_from_utf8()).groups
	archive.close()
	var book := Tasks.new()
	var active := []
	for row in data.tasks.values():
		active.append({1:active.size()+1,2:int(row.ID),3:0})
	book.start(data.tasks,active,[])
	var rewards := 0
	for row in data.tasks.values():
		var id := int(row.ID)
		assert(book.by_id(id)[2]==id)
		var threshold := 1 if int(row.TargetType) in [0,8,9] else int(row.TargetNum)
		assert(not book.ready({2:id,3:threshold-1}) and book.ready({2:id,3:threshold}))
		assert(book.title(row).ends_with(row.Title))
		book.goal(id,1)
		book.task_color(id)
		var detail := book.detail(id,1,items,{})
		assert(detail.id==id and detail.db>0)
		rewards += detail.items.size()
		for done in [false,true]:
			Box.objective(book,id,done,items,data.names,maps,groups,6,{})
	var tracked := Mini.build(book,1,items,data.names,maps,groups,6,{})
	assert(tracked.size()==active.size())
	assert(not active.is_empty() and rewards>0 and book.mismatches==0)
	if "--regions" in OS.get_cmdline_user_args():
		check_villages(data,items,maps,groups)
	print("PASS tasks catalog rows=",active.size()," rewards=",rewards)

func check_villages(data:Dictionary,items:Dictionary,maps:Dictionary,groups:Dictionary):
	var book := Tasks.new()
	book.start(data.tasks,[{1:1,2:112,3:0}],[])
	var id := int(data.tasks["112"].DestNPC)
	var base := ProjectSettings.globalize_path("res://../out/")
	var rows:Array = groups["-1"].maps
	assert(rows.size()==8)
	for code in rows:
		var current := int(code)
		var meta:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base+"regions/%d.json"%current))
		var archive := ZIPReader.new()
		assert(archive.open(base+meta.grid.url)==OK)
		var markers:Dictionary = JSON.parse_string(archive.read_file("points.json").get_string_from_utf8())
		archive.close()
		var npc:Vector2 = Box.MapPoints.positions(markers,"npc")[id]
		var grid := Vector2i(npc/20.0)
		var objective := Box.objective(book,112,false,items,data.names,maps,groups,current,markers)
		var tracked := Mini.build(book,1,items,data.names,maps,groups,current,markers)
		assert(objective.goal.get("point")==Vector2(grid)*20 and tracked[0].goal==objective.goal)
		assert(objective.text.contains("(%d, %d)"%[grid.x,grid.y]) and tracked[0].detail==objective.text)
	assert(book.mismatches==0)
	print("PASS task 112 grouped villages=",rows.size())
