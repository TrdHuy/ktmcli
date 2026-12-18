extends RefCounted

var definitions := {}
var active := []
var completed := {}
var latest := {}

var core := KtmTasks.new()

func start(rows:Dictionary,tasks:Array,history:Array):
	definitions = rows
	core.start(rows,tasks,history)
	print("KTM_TASKS native READY")
	active = core.active()
	completed = core.completed()
	latest = core.recent()

func next(category:int) -> Dictionary:
	return definitions.get(str(core.next_id(category)),{})

func by_db(db:int) -> Dictionary:
	return core.by_db(db)

func by_id(id:int,db:=-1) -> Dictionary:
	return core.by_id(id,db)

func ready(task:Dictionary) -> bool:
	return core.ready(task)

func receive(event:Dictionary) -> String:
	return core.receive(event)

const PREFIX := {0:"[Chính]",2:"[BVĐ]",3:"[Thương hội]",4:"[Hải Tặc]",5:"[Phụ]"}

func task_color(id:int) -> Color:
	return core.task_color(id)

func title(row:Dictionary) -> String:
	return core.title(row)

func goal(id:int,level:int) -> Dictionary:
	return core.goal(id,level)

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
	return core.chain(kind)

func detail(id:int,level:int,items:Dictionary,icons:Dictionary) -> Dictionary:
	return core.detail(id,level,items,icons)
