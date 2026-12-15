extends RefCounted

static func run(root,transport,wire,session_type,people_type):
	var session = session_type.new()
	session.driver.free()
	var driver = transport.new()
	session.driver = driver
	driver.role_id = 9
	driver.active = true
	session.phase = "playing"
	people(session,driver,wire,root,people_type)
	events(session,driver,wire)
	driver.free()
	session.free()

static func people(session,driver,wire,root,people_type):
	var ui = people_type.new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	ui.me = 9
	ui.choose("search",{})
	ui.name_input.text = "  A  B  ắ🍵 "
	ui.choose("find",{})
	session.perform("people",ui.events.pop_front())
	assert(wire.sent(driver)==[50065,"A B ???"])
	var row := {2:75,3:"One",5:3,7:18,8:-1,9:-1,22:-1,24:-1}
	var mini = driver.Proto.encode("role_data_mini",row)
	driver.ingest(wire.frame(50065,PackedByteArray([10,mini.size()])+mini))
	var reply = driver.people.pop_front()
	ui.receive(reply[0],reply[1])
	assert(ui.results.get_child_count()==1)
	for query in [["location",50066],["info",50099],["equipment",111]]:
		ui.choose(query[0],row)
		session.perform("people",ui.events.pop_front())
		assert(wire.sent(driver)==[query[1],"75"])
		var bytes = driver.Proto.encode("role_data",{1:75,2:"One"}) if query[1]==111 else mini
		driver.ingest(wire.frame(query[1],bytes))
		reply = driver.people.pop_front()
		assert(reply[0]==query[1] and reply[1][1 if query[1]==111 else 2]==75)
		if query[1]==50066:
			ui.receive(reply[0],reply[1])
			assert(ui.report.visible and ui.report.link.text=="Phụ bản" and ui.report.target.is_empty())
	ui.choose("close",{})
	driver.ingest(wire.frame(50065,PackedByteArray()))
	reply = driver.people.pop_front()
	ui.receive(reply[0],reply[1])
	assert(ui.panel.visible and ui.results.get_child_count()==0)
	ui.choose("rank",{})
	session.perform("people",ui.events.pop_front())
	assert(wire.sent(driver)==[50076,"9:0:1"])
	driver.ingest(wire.frame(50076,driver.Proto.encode("ranking",{1:[{8:1}],2:1,3:10})))
	reply = driver.people.pop_front()
	ui.receive(reply[0],reply[1])
	assert(ui.loading.visible)
	driver.ingest(wire.frame(50076,driver.Proto.encode("ranking",{1:[{8:-1000}],2:0,3:10})))
	reply = driver.people.pop_front()
	ui.receive(reply[0],reply[1])
	assert(not ui.loading.visible and ui.own.text.ends_with("Không xếp hạng"))
	driver.ingest(wire.frame(111,PackedByteArray())+wire.frame(50066,PackedByteArray([0])))
	assert(driver.people.is_empty() and driver.tips.pop_front().contains("thất bại"))
	ui.free()
	print("PASS 50065 ASCII search and empty results, 50066 private map, 50099, 111, 50076 ranking")

static func events(session,driver,wire):
	for pair in [[20,50064],[21,50081],[50,50124]]:
		session.perform("standings",{"event":pair[0]})
		assert(wire.sent(driver)==[pair[1],""])
	for step in [-1,0,1,2,3,4]:
		session.perform("rounds",{"action":step})
		assert(wire.sent(driver)==[50095,str(step)])
	for step in 3:
		session.perform("prayer",{"action":step})
		assert(wire.sent(driver)==[50135,str(step)])
	for step in 4:
		session.perform("shells",{"action":step,"bet":10})
		assert(wire.sent(driver)==[50072,"1:10" if step==1 else "%d:-1"%step])
	session.perform("draw",{"action":0})
	assert(not driver.frames)
	var batch:PackedByteArray = wire.frame(50072,"1:-1:2:1:0:1:0")
	batch += wire.frame(50095,"1:106_3:9:1")
	batch += wire.frame(50135,"1:3:4:1_4:1:0:5")
	batch += wire.frame(50154,driver.Proto.encode("g2_c_lucky_circle",{2:-1,3:[3,1,0]}))
	driver.ingest(batch.slice(0,5))
	assert(not driver.boards)
	driver.ingest(batch.slice(5))
	assert(driver.boards.size()==4)
	var result = driver.boards.pop_front()
	assert(result[0]==50072 and not result[1].success and result[1].stage==2)
	assert(result[1].enabled==[false,true,false,true])
	result = driver.boards.pop_front()
	assert(result[0]==50095 and result[1].row==[106,3] and result[1].remove and result[1].coins==9)
	result = driver.boards.pop_front()
	assert(result[0]==50135 and result[1].rounds==3 and result[1].stop==4 and result[1].key=="1_4")
	result = driver.boards.pop_front()
	assert(result[0]==50154 and result[1][3]==[3,1,0])
	driver.ingest(wire.frame(50154,driver.Proto.encode("g2_c_lucky_circle",{3:[3,1]})))
	assert(driver.tips.pop_front()=="Thông tin vòng quay bị lỗi!")
	driver.ingest(wire.frame(26,PackedByteArray())+wire.frame(50124,PackedByteArray([0])))
	assert(not driver.boards and driver.tips.pop_front()=="Bảng xếp hạng chưa cập nhật!")
	assert(driver.tips.pop_front()=="Chưa có thông tin chiến công!")
	print("PASS special event requests, fragmented and combined replies, empty standings and incomplete button state")
