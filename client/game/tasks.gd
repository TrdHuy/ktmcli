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
		# The quest panel reads the first record of each class, while the
		# history includes every predecessor from all records.
		if not latest.has(entry[1]):
			latest[entry[1]] = id
		while definitions.has(str(id)) and not completed.has(id):
			completed[id] = true
			id = int(definitions[str(id)].PrevTask)

func next(category:int) -> Dictionary:
	var last:Dictionary = definitions.get(str(latest.get(category,-1)),{})
	return definitions.get(str(int(last.get("NextTask",-1))),{})

func by_db(db:int) -> Dictionary:
	for task in active:
		if task.get(1)==db:
			return task
	return {}

func by_id(id:int,db:=-1) -> Dictionary:
	for task in active:
		if task[2]==id and (db<0 or task.get(1)==db):
			return task
	return {}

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
			if not by_db(event.data[1]):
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

func task_color(id:int) -> Color:
	var row:Dictionary = definitions.get(str(id),{})
	if not row:
		return Color(0,0,0,0)
	match int(row.TaskClass):
		0: return Color("ffff42")
		5: return Color("61ddff")
	return Color("7bff42")

func title(row:Dictionary) -> String:
	return "%s %s"%[PREFIX.get(int(row.TaskClass),"[Khác]"),row.Title]

func goal(id:int,level:int) -> Dictionary:
	var row:Dictionary = definitions.get(str(id),{})
	if row.is_empty():
		return {}
	var task := by_id(id)
	if task:
		return destination(row,ready(task))
	var upcoming := next(0)
	if upcoming.is_empty() or upcoming.ID!=id or level>upcoming.MaxLevel:
		return {}
	return {"map":int(row.SourceMapCode),"type":"npc","id":int(row.SourceNPC),"pickup":true}

static func destination(row:Dictionary,complete:bool) -> Dictionary:
	var result := {"map":int(row.DestMapCode),"type":"npc","id":int(row.DestNPC),"pickup":false}
	if row.TargetType==6:
		result.local_only = true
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

static func number(value:int) -> String:
	var text := str(value)
	var result := ""
	for i in text.length():
		if i>0 and (text.length()-i)%3==0:
			result += "."
		result += text[i]
	return result

static func money(value:int) -> String:
	var parts := PackedStringArray()
	if value>=100000000:
		parts.append("%d Ức"%(value/100000000))
	if (value/10000)%10000>0:
		parts.append("%d Vạn"%((value/10000)%10000))
	if value%10000 or not parts:
		parts.append(str(value%10000))
	return " ".join(parts)

func chain(kind:int) -> Array:
	var list := []
	var seen := {}
	for root in definitions.values():
		if root.TaskClass!=kind or root.PrevTask!=-1:
			continue
		var row:Dictionary = root
		while row and not seen.has(int(row.ID)):
			var id := int(row.ID)
			seen[id] = true
			list.append({"id":id,"name":row.Title,"done":completed.has(id)})
			row = definitions.get(str(int(row.NextTask)),{})
		break
	return list

func detail(id:int,level:int,items:Dictionary,icons:Dictionary) -> Dictionary:
	var row:Dictionary = definitions.get(str(id),{})
	if not row:
		return {}
	var rewards := PackedStringArray()
	if row.Experienceaward>0:
		rewards.append("Kinh nghiệm: "+number(row.Experienceaward))
	for pair in [["Bac","Bạc"],["BacKhoa","Bạc khóa"],["DongKhoa","Đồng khóa"]]:
		if row[pair[0]]>0:
			rewards.append(pair[1]+": "+money(row[pair[0]]))
	var result := {"id":id,"title":row.Title,"text":row.DoingTalk,"done":completed.has(id),
		"range":str(int(row.MinLevel)) if row.MaxLevel==-1 else "%d - %d"%[row.MinLevel,row.MaxLevel],
		"eligible":level>=row.MinLevel and (row.MaxLevel==-1 or level<=row.MaxLevel),
		"rewards":", ".join(rewards),"items":[],"progress":"","db":-1}
	for group in row.Taskaward.split("#",false):
		var fields:PackedStringArray = group.split(",")
		if fields.size()<2 or not fields[0].is_valid_int() or not fields[1].is_valid_int():
			continue
		var item:Dictionary = items.get(str(int(fields[0])),{})
		if item:
			var source := {1:-1,2:int(fields[0]),3:-1,4:0,7:0,9:int(fields[1]),10:1,11:-1,12:100,13:int(item.get("Series",0))}
			result.items.append({"name":item.Name,"quantity":source[9],"source":source,
				"icon":icons.get(item.IconBundleDir+"/"+item.Icon,[])})
	var task := by_id(id)
	if not result.done and task:
		result.db = task[1]
		result.progress = "1/1" if row.TargetType==0 else "%d/%d"%[task[3],row.TargetNum]
	return result
