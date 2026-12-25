extends SceneTree

const Book = preload("res://src/ui/quest_book.gd")
const Target = preload("res://src/game/task_box.gd")
const Codec = preload("res://src/infra/network/proto.gd")
const Wire = preload("res://src/infra/network/wire.gd")
const Session = preload("res://src/infra/network/session.gd")
const Field = preload("res://src/game/field.gd")
const Travel = preload("res://src/game/world/travel.gd")

class Transport extends "res://src/infra/network/driver.gd":
	var sent := PackedByteArray()
	func write_frame(packet:PackedByteArray) -> Error:
		sent = packet
		return OK

var panel := Book.new()
var game := Field.new()
var session := Session.new()
var driver := Transport.new()

func _initialize():
	call_deferred("verify")

func definition(id:int,kind:int,category:int) -> Dictionary:
	return {"ID":id,"Title":"Task %d"%id,"TaskClass":category,"PrevTask":-1,"NextTask":-1,"MinLevel":5,"MaxLevel":10,
		"DoingTalk":"Test","Taskaward":"12,2#999,2#bad","Experienceaward":2500,"Bac":0,"BacKhoa":10000,
		"DongKhoa":0,"TargetType":kind,"TargetNum":7,"TargetNPC":33,"DestNPC":40,
		"TargetMapCode":7,"DestMapCode":-1,"TargetPos":"-1|-1","PropsName":"12,34"}

func refresh():
	game.quest_updates(driver.take_tasks())
	panel.refresh_status(game.tasks.completed)
	panel.show_detail(game.book_detail(panel.selected.id))

func verify():
	root.add_child(panel)
	root.add_child(game)
	session.driver.free()
	session.driver = driver
	root.add_child(session)
	session.phase = "playing"
	driver.role_id = 9
	game.trip.links = Travel.new({"groups":{"-1":{"name":"Village","maps":[7]}}})
	game.destinations = game.trip.links.definitions.groups
	game.online = true
	game.alive = true
	game.map_id = 7
	game.role_level = 5
	game.hero = Vector2(100,100)
	game.terrain.grid.extent = Vector2i(32,32)
	game.terrain.grid.side = 32
	game.terrain.grid.mask.resize(1024)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(1024)
	game.markers = {"npc":[[40,"Guide",320,120]],"monster":[[33,"Wolf",400,120]],"gather":[[33,"Ore",200,100]]}
	game.tables = {"maps":{"7":{"Name":"Field"}}}
	game.items = {"12":{"Name":"Leaf","Series":-1,"Icon":"i","IconBundleDir":"d"}}
	var main := definition(100,1,0)
	main.NextTask = 101
	var talk := definition(101,0,0)
	talk.PrevTask = 100
	talk.NextTask = 100
	var definitions := {"100":main,"101":talk,"200":definition(200,7,5)}
	game.journal = {"tasks":definitions,"names":{"33":"Wolf","40":"Guide"}}
	game.tasks.start(definitions,[],[{1:0,2:0}])
	panel.show()
	panel.show_list(game.tasks.chain(0),game.tasks.chain(5))
	assert(panel.events.pop_front()=={"op":"quest_detail","id":100})
	panel.show_detail(game.book_detail(100))
	assert(panel.list.item_count==4 and panel.abandon.disabled and panel.selected.eligible)
	assert("Tiêu diệt 7 tên [Wolf] ở Field"==panel.objective.get_parsed_text())
	panel.list.item_selected.emit(3)
	assert(panel.list.item_count==5 and panel.selected.id==100)
	panel.list.item_selected.emit(4)
	assert(panel.events.pop_front().id==200)
	panel.show_detail(game.book_detail(200))
	assert("Thu thập 7 cái [Leaf]" in panel.objective.get_parsed_text())
	panel.list.item_selected.emit(1)
	panel.show_detail(game.book_detail(panel.events.pop_front().id))
	assert(panel.icons.get_child_count()==1)
	panel.icons.get_child(0).pressed.emit()
	var preview:Dictionary = panel.events.pop_front()
	assert(preview.op=="inspect_item" and preview.row[2]==12 and preview.row[9]==2 and preview.row[10]==1 and preview.row[12]==100)
	assert(preview.row.get(13)==-1) # Keep the original unset element through the reward preview.
	game.items["12"].Series = 3
	assert(game.book_detail(100).items[0].source[13]==3)
	game.items["12"].Series = -1
	var task := {1:81,2:100,3:0}
	driver.receive_task(125,Codec.encode("task_data",task))
	refresh()
	assert(panel.selected.progress=="0/7" and not panel.abandon.disabled)
	driver.receive_task(139,"81:100:3:0:0".to_utf8_buffer())
	refresh()
	assert(panel.selected.progress=="3/7")
	panel.target.pressed.emit()
	var intent:Dictionary = panel.events.pop_front()
	assert(intent.follow and game.follow_book(intent.id).target==Vector2i(400,120))
	panel.abandon.pressed.emit()
	var cancel:Dictionary = panel.events.pop_front()
	session.perform(cancel.op,cancel)
	preload("res://tests/social_wire.gd").mask_range(driver.sent,0,driver.sent.size(),Wire.MASK)
	assert(driver.sent.decode_u16(4)==156 and driver.sent.slice(11).get_string_from_utf8()=="9:81:100")
	driver.receive_task(156,Codec.encode("task_data",task))
	refresh()
	assert(panel.selected.progress=="" and panel.abandon.disabled)
	driver.receive_task(125,Codec.encode("task_data",task))
	driver.receive_task(139,"81:100:-2:0:0".to_utf8_buffer())
	refresh()
	assert(panel.selected.done and panel.abandon.disabled and panel.list.get_item_text(1).begins_with("✓"))
	assert(panel.objective.get_parsed_text()=="Báo cáo với [Guide] ở Village")
	assert(game.follow_book(100).target==Vector2i(320,120))
	assert(game.objective.id==40 and game.objective.type=="npc")
	objectives()
	panel.free()
	game.free()
	session.free()
	print("PASS task box categories, rewards, progress, targets, task packets and completion")
	quit()

func objectives():
	# JSON numbers use floats even when map IDs are integers on the server.
	var groups:Dictionary = JSON.parse_string('{"-1":{"maps":[6,7]}}')
	var quest := {"DestMapCode":-1,"DestNPC":6782,"TargetPos":"-1|-1"}
	var points := {"npc":[[6782,"Guide",10250,3726]]}
	var goal := Target.use_target(quest,6,groups,points)
	assert(goal.here and goal.grid==Vector2i(512,186))
	assert(not Target.use_target(quest,8,groups,points).here)
	for kind in 13:
		var row := definition(300,kind,0)
		for done in [false,true]:
			var data := Target.describe(row,done,game.items,game.journal.names,game.tables.maps,game.trip.links.definitions.groups,7,game.markers)
			if kind==12:
				assert(data.is_empty())
				continue
			assert(not data.text.is_empty())
			if done:
				assert(data.goal.type=="npc" and data.goal.id==40)
			elif kind in [9,10,11]:
				assert(data.goal.is_empty())
			elif kind==4:
				assert("(16, 6)" in data.text and data.goal.type=="use" and data.goal.point==Vector2(320,120))
			elif kind==3:
				assert(data.goal.id==33 and data.goal.map==-1)
			elif kind==7:
				assert(data.goal.type=="gather")
