extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const QUERIES := {"location":50066,"info":50099,"equipment":111}

# ktmcore/scene: lookup requests and which replies list a person come from ktmcore.
static func request(intent:Dictionary,role:int) -> Array:
	return Core.route("scene",&"KtmSceneEvents","people lookup",func(core):
		return core.lookup(intent.action,role if intent.action=="rank" else int(intent.get("role",0)),
			str(intent.get("name","")),int(intent.get("type",0)),int(intent.get("page",0))),
		script_request.bind(intent,role))

static func script_request(intent:Dictionary,role:int) -> Array:
	match intent.action:
		"rank":
			return [50076,"%d:%d:%d"%[role,intent.type,intent.page]]
		"find":
			# The search endpoint decodes ASCII. Match the replacement of each UTF-16 unit.
			var text := ""
			for ch in intent.name:
				text += ch if ch.unicode_at(0)<128 else ("??" if ch.unicode_at(0)>65535 else "?")
			return [50065,text]
		_:
			if QUERIES.has(intent.action):
				return [QUERIES[intent.action],str(intent.role)]
	return []

static func receive(code:int,body:PackedByteArray,people:Array,tips:Array):
	var core = Core.stateless("scene",&"KtmSceneEvents")
	if not core:
		return script_receive(code,body,people,tips)
	var listed := []
	var notes := []
	if Core.mode("scene")!="native":
		script_receive(code,body,listed,notes)
	var data := Proto.unwrap(body)
	var row
	match code:
		50065:
			row = Proto.parse(PackedStringArray(["*role_data_mini"]),{1:[]},data)
		50066,50099:
			row = Proto.decode("role_data_mini",data,[2])
		50076:
			row = Proto.decode("ranking",data)
		111:
			row = Proto.decode("role_data",data,[1])
	var decided := []
	var warned := []
	if row!=null and core.people(code,row):
		decided.append([code,row])
	elif code==111:
		warned.append("Kiểm tra thông tin người chơi thất bại, hãy thử lại sau giây lát!")
	if Core.mode("scene")!="native":
		Core.check("scene","people reply",[decided.size(),warned],[listed.size(),notes])
		decided = listed
		warned = notes
	people.append_array(decided)
	tips.append_array(warned)

static func script_receive(code:int,body:PackedByteArray,people:Array,tips:Array):
	var data := Proto.unwrap(body)
	var row
	match code:
		50065:
			# An empty list still opens the search window and clears old results.
			row = Proto.parse(PackedStringArray(["*role_data_mini"]),{1:[]},data)
		50066,50099:
			row = Proto.decode("role_data_mini",data,[2])
		50076:
			row = Proto.decode("ranking",data)
		111:
			row = Proto.decode("role_data",data,[1])
			if not row or row[1]<=0:
				tips.append("Kiểm tra thông tin người chơi thất bại, hãy thử lại sau giây lát!")
				return
	if row!=null:
		people.append([code,row])
