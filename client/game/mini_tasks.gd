extends RefCounted

const Text = preload("res://game/task_box.gd")

static func upcoming(row:Dictionary,level:int,names:Dictionary,maps:Dictionary,groups:Dictionary) -> Dictionary:
	var id := int(row.get("SourceNPC",-1))
	var code := int(row.get("SourceMapCode",0))
	var name:String = names.get(str(id),"")
	if not name or level>int(row.get("MaxLevel",0)):
		return {}
	var location := Text.place(code,maps,groups)
	var message := "Nhận nhiệm vụ tại "+Text.actor(name)
	if location:
		message += Text.location(location)+"."
	if level<int(row.get("MinLevel",0)):
		message += "\n<color=red>Yêu cầu cấp độ "+Text.color(str(int(row.MinLevel)),"f2e33a")+".</color>"
	return {"text":message,"goal":{"map":code,"id":id,"type":"npc","pickup":true}}

static func build(tasks,level:int,items:Dictionary,names:Dictionary,maps:Dictionary,groups:Dictionary,current:int,markers:Dictionary) -> Array:
	return tasks.core.tracked(level,Text.context(items,names,maps,groups,current,markers))
