extends RefCounted

var definitions := {}
var active := []
var completed := {}
var latest := {}

func start(rows:Dictionary,tasks:Array,history:Array):
	definitions = rows
	active = tasks.duplicate(true)
	completed.clear()
	latest.clear()
	for entry in history:
		var id:int = entry[2]
		latest[entry[1]] = id
		while definitions.has(str(id)) and not completed.has(id):
			completed[id] = true
			id = int(definitions[str(id)].PrevTask)

func next(category:int) -> Dictionary:
	var last:Dictionary = definitions.get(str(latest.get(category,-1)),{})
	return definitions.get(str(int(last.get("NextTask",-1))),{})

func ready(task:Dictionary) -> bool:
	var row:Dictionary = definitions.get(str(task[2]),{})
	if row.is_empty():
		return false
	match int(row.TargetType):
		0,8,9:
			return task[3]>=1
		1,2,3,4,5,6,7,10,11,12:
			return task[3]>=row.TargetNum
	return false

func receive(event:Dictionary) -> String:
	match event.command:
		125:
			if event.data[1]==-1000:
				return "Túi đồ đã đầy, không thể nhận nhiệm vụ!"
			if event.data[1]<0:
				return "Không thể nhận nhiệm vụ, hãy thử lại sau!"
			active.append(event.data)
		156:
			if event.data[1]<0:
				return ""
			for i in active.size():
				if active[i][2]==event.data[2]:
					active.remove_at(i)
					break
			return "Hủy nhiệm vụ thành công!"
		139:
			for i in active.size():
				var task:Dictionary = active[i]
				if task[1]!=event.data[0]:
					continue
				var row:Dictionary = definitions.get(str(task[2]),{})
				if row.is_empty():
					break
				for field in [3,4,5]:
					task[field] = event.data[field-1]
				if task[3] in [-1,-2]:
					active.remove_at(i)
					if task[3]==-1:
						return "Hủy nhiệm vụ thành công!"
					var category := int(row.TaskClass)
					if latest.has(category):
						latest[category] = task[2]
						completed[task[2]] = true
				break
	return ""

const PREFIX := {0:"[Chính]",2:"[BVĐ]",3:"[Thương hội]",4:"[Hải Tặc]",5:"[Phụ]"}

func title(row:Dictionary) -> String:
	return "%s %s"%[PREFIX.get(int(row.TaskClass),"[Khác]"),row.Title]

func tracker() -> Array:
	var list := []
	var has_main := false
	for task in active:
		var row:Dictionary = definitions.get(str(task[2]),{})
		if row.is_empty():
			continue
		var talk:bool = row.TargetType==0
		has_main = has_main or row.TaskClass==0
		list.append({"id":int(row.ID),"title":title(row),"done":talk or ready(task),
			"progress":"1/1" if talk else "%d/%d"%[task[3],row.TargetNum]})
	if not has_main:
		var upcoming := next(0)
		if not upcoming.is_empty():
			list.push_front({"id":int(upcoming.ID),"title":"Tiếp theo: "+title(upcoming),"done":false,"progress":""})
	return list

func goal(id:int,level:int) -> Dictionary:
	var row:Dictionary = definitions.get(str(id),{})
	if row.is_empty():
		return {}
	for task in active:
		if task[2]==id:
			return destination(row,ready(task))
	var upcoming := next(0)
	if upcoming.is_empty() or upcoming.ID!=id or level>upcoming.MaxLevel:
		return {}
	return {"map":int(row.SourceMapCode),"type":"npc","id":int(row.SourceNPC),"pickup":true}

static func destination(row:Dictionary,complete:bool) -> Dictionary:
	var result := {"map":int(row.DestMapCode),"type":"npc","id":int(row.DestNPC),"pickup":false}
	if complete:
		return result
	match int(row.TargetType):
		1,2,7:
			result.type = "gather" if row.TargetType==7 else "monster"
			result.map = int(row.TargetMapCode)
			result.id = int(row.TargetNPC)
		3:
			result.id = int(row.TargetNPC)
		4:
			result.map = int(row.TargetMapCode)
			result.type = "use"
		9,10,11,12:
			return {}
	return result
