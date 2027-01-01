# Bảng nhân vật, danh hiệu, uy danh và thiết lập hiển thị.
extends "parts/suite.gd"

func cases() -> Array[Callable]:
	return [check_profile,
		check_titles,
		check_display]

func pack_cases() -> Array[Callable]:
	return [check_standing]

func check_profile():
	preload("res://tests/role_part.gd").run(root,preload("res://src/ui/profile.gd"),preload("res://src/ui/meters.gd"),preload("res://src/ui/nearby.gd"))
	preload("res://tests/role_allocation.gd").run(root,preload("res://src/ui/profile.gd"))
	preload("res://tests/profile_gear.gd").run(root,preload("res://src/ui/profile.gd"),preload("res://src/game/profile_gear.gd"),preload("res://src/infra/network/bag_modify.gd"),preload("res://src/infra/network/warehouse.gd"))
	var driver = preload("res://src/infra/network/driver.gd").new()
	var panel = preload("res://src/ui/profile.gd").new()
	root.add_child(panel)
	preload("res://tests/role_tabs.gd").run(panel,preload("res://src/infra/network/proto.gd"))
	for child in panel.panel.get_children():
		if child is Button:
			assert(child.get_index()<panel.titles.get_index())
	assert(panel.panel.get_index()<panel.picker.get_index())
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9,24:1000,30:"5|0|0|0|0|0|0|0|0|0"}
	assert(driver.profile_request()=="9:5")
	driver.character[30] = "5|0"
	assert(driver.profile_request()=="9:-1")
	for flag in [0,1,0]:
		driver.ingest(packed_frame(50001,PackedByteArray([10,2,8,45,16,flag])))
		assert(driver.profiles.size()==1)
		panel.receive(driver.profiles.pop_front())
		assert(panel.panel.visible==(flag==1 or not panel.values.text.is_empty()))
	assert(panel.values.text.contains("45"))
	# Hỏi ngầm: vào game và mỗi lần lên cấp một lần, câu trả lời không mở bảng; người chơi tự hỏi sau đó thì vẫn mở.
	var quiet = driver.quiet_profile
	assert(not quiet.due(false,12) and quiet.due(true,12) and not quiet.due(true,12) and quiet.due(true,13))
	for expected in [false,true]:
		driver.ingest(packed_frame(50001,PackedByteArray([10,2,8,45,16,1])))
		assert(driver.profiles.pop_front()[2]==expected)
	assert(not quiet.due(false,13) and quiet.due(true,13),"vào lại thì hỏi lại")
	quiet.due(false,0)
	var a = panel.allocation
	a.open()
	a.change(0,50)
	a.change(1,3)
	assert(a.left()==0 and a.delta==[45,0,0,0])
	a.ask("reset")
	a.popup.dialog.accept.pressed.emit()
	assert(a.left()==0 and a.accept.disabled and a.delta==[0,0,0,0])
	a.ask("close")
	a.open()
	a.change(1,2)
	a.change(2,3)
	a.change(3,4)
	a.ask("close")
	a.popup.dialog.cancel.pressed.emit()
	assert(a.visible and a.left()==36)
	a.ask("save")
	a.popup.dialog.accept.pressed.emit()
	assert(driver.allocation_bytes(a.events.pop_front().points)==PackedByteArray([8,9,24,4,32,2,40,3]))
	driver.ingest(server_frame(516,"-1:9"))
	assert(driver.profiles.is_empty() and a.left()==36)
	driver.ingest(server_frame(516,"1:9"))
	panel.receive(driver.profiles.pop_front())
	assert(a.left()==45 and a.visible)
	a.hide()
	panel.populate({"a":{"ID":1,"Sex":0,"SpriteName":"M"},"b":{"ID":1001,"Sex":1,"SpriteName":"F"}},{},1)
	assert(panel.list.get_child_count()==1)
	panel.face.pressed.emit()
	panel.list.get_child(0).pressed.emit()
	assert(not panel.picker.visible and panel.events.pop_front()=={"op":"portrait","id":1001})
	assert(driver.character[24]==1000)
	driver.ingest(server_frame(50055,"9:1001"))
	assert(driver.character[24]==1001)
	driver.peers[7] = {24:0}
	driver.ingest(server_frame(50055,"7:2"))
	assert(driver.peers[7][24]==2 and driver.character[24]==1001)
	preload("res://tests/pk_modes.gd").check(panel)
	driver.ingest(server_frame(151,"9:4:8"))
	driver.ingest(server_frame(152,"9:73"))
	driver.ingest(server_frame(151,"7:3:6"))
	driver.ingest(server_frame(152,"7:2"))
	driver.ingest(server_frame(151,"9:1:invalid"))
	assert(driver.character[10]==4 and driver.character[51]==8 and driver.character[11]==73)
	assert(driver.peers[7][10]==3 and driver.peers[7][51]==6 and driver.peers[7][11]==2)
	driver.population.monsters[15] = {12:2}
	driver.ingest(server_frame(151,"15:4:7"))
	assert(driver.population.monsters[15][12]==7)
	panel.free()
	driver.free()

func check_titles():
	preload("res://tests/title_selection.gd").run(root,preload("res://src/ui/titles.gd"),preload("res://src/infra/network/identity.gd"))
	var driver = preload("res://src/infra/network/driver.gd").new()
	driver.active = true
	driver.character = {1:9,2:"A",59:[{1:3,2:0,3:0}],64:-1}
	driver.honors.catalog = {"100":{"Text":"Test","Description":"Known"}}
	driver.ingest(server_frame(50131,"1:100")+server_frame(50131,"1:100")+server_frame(50131,"1:999"))
	assert(driver.character[63]==[100])
	var titles = preload("res://src/ui/titles.gd").new()
	root.add_child(titles)
	titles.update_list(driver.character[63],-1,driver.honors.catalog)
	titles.select(0)
	titles.send()
	titles.send()
	assert(titles.events==[{"op":"title","id":100}] and driver.character[64]==-1)
	driver.ingest(server_frame(50130,"9:100"))
	assert(driver.character[64]==100)
	titles.update_list(driver.character[63],100,driver.honors.catalog)
	assert(titles.apply.disabled and titles.detail.text=="Known")
	driver.ingest(server_frame(50131,"-1:100"))
	titles.update_list(driver.character[63],100,driver.honors.catalog)
	assert(not titles.apply.visible and titles.selected==-1)
	driver.ingest(packed_frame(50068,PackedByteArray([8,9,18,1,66])))
	assert(driver.character[2]=="B" and driver.role_name=="B")
	driver.ingest(packed_frame(50067,PackedByteArray([8,9,18,1,67,26,1,68])))
	assert(driver.character[57]=="C" and driver.character[58]=="D")
	driver.ingest(packed_frame(50069,PackedByteArray([8,3,16,2,24,7])))
	assert(driver.character[59][0]=={1:3,2:2,3:7})
	driver.free()
	titles.free()

func check_standing():
	preload("res://tests/role_packets.gd").run(preload("res://src/infra/network/session.gd"),preload("res://src/infra/network/proto.gd"))
	var driver = preload("res://src/infra/network/driver.gd").new()
	driver.active = true
	driver.character = {1:9,59:[{1:101,2:1,3:0}]}
	driver.peers[7] = {1:7}
	driver.ingest(server_frame(50070,"9:9876543210"))
	assert(driver.character[60]==9876543210)
	driver.ingest(server_frame(50122,"7:5:4:3:2:1"))
	assert(driver.peers[7]=={1:7,6:5,38:4,8:3,39:2,62:1})
	driver.ingest(server_frame(50133,"91:92:93:94"))
	assert(driver.character[47]==91 and driver.character[46]==92)
	driver.ingest(server_frame(50133,"0:0:x:0"))
	assert(driver.character[47]==91)
	driver.ingest(server_frame(213,"x:1"))
	assert(driver.character[43]==1)
	for bad in ["1:0:0","1:y","1:2147483648"]:
		driver.ingest(server_frame(213,bad))
	assert(driver.character[43]==1)
	driver.ingest(server_frame(213,"9: 0 "))
	assert(driver.character[43]==0)
	driver.ingest(packed_frame(50069,PackedByteArray([8,101,16,1,24,45])))
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var rows:Array = JSON.parse_string(archive.read_file("tables.json").get_string_from_utf8()).reputation
	archive.close()
	assert(rows.size()==12)
	var panel = preload("res://src/ui/standing.gd").new()
	root.add_child(panel)
	panel.refresh(rows,driver.character[59],91,92,9876543210)
	assert(panel.list.item_count==13 and panel.list.get_item_text(1).contains("45/100"))
	driver.character[59][0][2] = 999
	panel.refresh(rows,driver.character[59],91,92,9876543210)
	assert(panel.list.get_item_text(1).ends_with("0/0"))
	preload("res://tests/role_reputation.gd").run(panel,preload("res://src/infra/network/identity.gd"),preload("res://src/infra/network/proto.gd"),rows)
	panel.free()
	driver.free()

func check_display():
	preload("res://tests/character_action.gd").run(root,preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"),
		preload("res://src/infra/network/driver.gd"),preload("res://src/infra/network/proto.gd"),preload("res://tests/social_wire.gd"))
	preload("res://tests/office_marks.gd").run(root,preload("res://src/game/field.gd"),preload("res://src/infra/network/identity.gd"))
	preload("res://tests/display_queue.gd").run(preload("res://src/game/display_queue.gd").new())
	preload("res://tests/display_queue.gd").audio(root,preload("res://src/game/field.gd").new(),preload("res://src/infra/services.gd").new())
	const Preferences = preload("res://src/game/display.gd")
	var defaults := Preferences.load_values("",true)
	assert(Preferences.encode(defaults)=="100|100|300|0|0|0|0|0|0|0|0|0|0|0|1")
	assert(Preferences.load_values("",false)[14]==3)
	var input := "20|30|450|1|2|1|0|1|0|0|0|0|0|0|bad"
	var values := Preferences.load_values(input,true)
	assert(values[3]==1 and values[4]==0 and values[14]==1)
	var menu = preload("res://src/ui/settings.gd").new()
	root.add_child(menu)
	menu.layout(Vector2(1280,720))
	menu.open(values)
	menu.controls[2].value = 150
	menu.finish(false)
	assert(menu.events.is_empty() and values[2]==450)
	menu.open(values)
	assert(menu.controls[2].value==450)
	menu.controls[5].button_pressed = false
	menu.finish(true)
	assert(Preferences.encode(menu.events[0].values)=="20|30|450|1|0|0|0|1|0|0|0|0|0|0|1")
	menu.free()
	print("PASS system defaults, bounds, cancel and explicit save")
