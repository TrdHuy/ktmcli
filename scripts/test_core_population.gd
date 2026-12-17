extends SceneTree

const Driver = preload("res://infra/network/driver/session.gd")
const Proto = preload("res://infra/network/driver/proto.gd")

class Sink extends Driver:
	var messages := []
	func send_text(command:int,body:String) -> bool:
		messages.append([command,body])
		return true

func _initialize():
	var d := Sink.new()
	d.role_id = 9
	var p = d.population
	assert(not p.drain())
	p.watch = 20
	var npc := Proto.encode("npcrole",{1:7,2:21,3:"Sứ giả",5:8,6:10,8:2})
	var monster := Proto.encode("monster_data",{1:7,2:"Sói",6:22,7:20,8:1,9:80,11:20})
	var plant := Proto.encode("grow_point_object",{1:7,2:55,3:"Cây",4:18,5:29})
	var area := Proto.encode("dynamic_area",{1:7,2:45,3:32,4:56})
	p.receive(408,npc,1)
	p.receive(408,Proto.encode("npcrole",{1:4,2:20}),1)
	p.receive(408,Proto.encode("npcrole",{1:7,2:19,3:"Ignored"}),1)
	p.receive(122,monster,1)
	p.receive(50039,plant,1)
	p.receive(50050,area,1)
	p.advance_objects(3)
	var first:Dictionary = d.drain_population()
	assert(first.units==[[7,21,"Sứ giả",8,10,2,false],[4,20,null,0,0,0,false]])
	assert(first.observed.size()==1 and first.observed[0][9]==80 and not first.has("inserted"))
	assert(not p.drain())
	d.advance_monsters(5)
	d.advance_monsters(5)
	p.advance_objects(5)
	p.mark_tasks({20:1,55:2,56:3})
	var frame:Dictionary = d.drain_population()
	assert(d.messages==[[211,"9:7"]] and frame.inserted==7 and not frame.has("observed"))
	assert(frame.units.size()==5 and frame.units[2]==[7,20,"Sói",22,20,1,true])
	assert(frame.units[3]==[0x7F400007,55,"Cây",18,29,0,false,[0x7F400007,55,false,"gather",1]])
	assert(frame.units[4]==[0x7F410007,56,null,45,32,0,false,[0x7F410007,56,false,"zone",1]])
	assert(not p.drain() and p.stage.live[7].scene_task==1)
	p.stage.live[7][9] = 0
	p.changed = true
	var dead:Dictionary = p.drain()
	assert(dead.units.size()==4 and not dead.has("inserted") and first.observed[0][9]==80)
	p.receive(409,"7:2".to_utf8_buffer(),1)
	p.receive(50051,"7:2".to_utf8_buffer(),1)
	assert(not p.drain())
	p.receive(409,"7:1".to_utf8_buffer(),1)
	p.receive(408,npc,1)
	p.receive(50039,plant,1)
	p.advance_objects(10)
	var replacement:Dictionary = p.drain()
	assert(replacement.units[0][0]==4 and replacement.units[1][0]==7 and replacement.departed_npcs==[7])
	assert(replacement.units[2][7][4]==2 and frame.units[3][7][4]==1)
	p.receive(122,monster,1)
	p.receive(127,"7:1".to_utf8_buffer(),1)
	p.receive(122,monster,1)
	d.advance_monsters(15)
	assert(not p.stage.live and p.drain().observed.size()==2)
	d.advance_monsters(20)
	p.stage.live[7][6] = 12
	p.stage.live[7][8] = 5
	assert(p.drain().units[2]==[7,20,"Sói",12,20,5,true])
	p.clear()
	p.changed = true
	assert(p.drain()=={"units":[]} and not p.drain())
	d.free()
	print("PASS population driver ",ProjectSettings.get_setting("ktmcore/population","script"))
	quit()
