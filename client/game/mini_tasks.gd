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
	var actual := []
	if tasks.core:
		actual = tasks.core.tracked(level,Text.context(items,names,maps,groups,current,markers))
		if tasks.mode=="native":
			return actual
	var result := []
	var has_main := false
	for task in tasks.active:
		var id := int(task[2])
		var row:Dictionary = tasks.definitions.get(str(id),{})
		var entry := {"id":id,"db":task[1],"done":false,"progress":"","goal":{}}
		if row.is_empty():
			entry.title = "Unknow Task"
			entry.detail = "Task data not found ID = "+str(id)
		else:
			has_main = has_main or row.TaskClass==0
			var talk:bool = row.TargetType==0
			entry.title = tasks.title(row)
			entry.done = talk or tasks.ready(task)
			entry.progress = "1/1" if talk else "%d/%d"%[task[3],row.TargetNum]
			var action := {}
			if row.has("DestNPC") and row.has("TargetNPC") and row.has("DestMapCode") and row.has("TargetMapCode"):
				action = Text.describe(row,entry.done,items,names,maps,groups,current,markers)
			entry.detail = action.get("text","")
			entry.goal = action.get("goal",{})
		result.push_front(entry)
	if not has_main:
		var row:Dictionary = tasks.next(0)
		if row:
			var action := upcoming(row,level,names,maps,groups)
			result.push_front({"id":int(row.ID),"db":-1,"title":"Tiếp theo: "+tasks.title(row),
				"progress":"","done":false,"detail":action.get("text",""),"goal":action.get("goal",{})})
	if tasks.core:
		tasks.compare("tracker",actual,result)
	return result
