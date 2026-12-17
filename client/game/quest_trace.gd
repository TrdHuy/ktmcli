extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

# Browser diagnostics are opt-in and scoped to one character and destination.
var role := 0
var task := 258
var zone := 59
var resource := 2057
var expiry := 0
var last_target := -1
var initialized := false
var player := 0:
	set(value):
		player = value
		if mirror:
			mirror.set_player(value)
# ktmcore/gameplay: the trace state and the log lines come from
# ktmcore gameplay/quest_trace. The host stamps and prints the lines.
var mirror := Core.create("gameplay",&"KtmQuestTrace")

func native() -> bool:
	return mirror!=null and Core.mode("gameplay")=="native"

func configure(search:String):
	if mirror:
		mirror.configure(search)
	if native():
		role = mirror.role()
		return
	script_configure(search)
	if mirror:
		Core.check("gameplay","quest_trace role",mirror.role(),role)

func script_configure(search:String):
	if initialized:
		return
	initialized = true
	var args := search.trim_prefix("?").split("&")
	if "ktmMonsterTraceCase=115" in args:
		task = 268
		zone = 74
		resource = 367
	for arg in args:
		if not arg.begins_with("ktmMonsterTraceRole="):
			continue
		var value := arg.trim_prefix("ktmMonsterTraceRole=").strip_edges()
		if value.is_valid_int() and value.length()<=11:
			var number := value.to_int()
			if number>0 and number<=2147483647:
				role = number
				break

# UTC time with milliseconds, shared by both paths so compare sees equal lines.
static func stamp() -> String:
	var unix := Time.get_unix_time_from_system()
	return "%s.%03d"%[Time.get_datetime_string_from_unix_time(int(unix)),int(unix*1000)%1000]

# Print a line and return it; compare keeps the script line.
func emit(part:String,native_line:Callable,script_line:Callable) -> String:
	var when := stamp()
	var line:String
	if native():
		line = native_line.call(when)
	else:
		line = script_line.call(when)
		if mirror:
			Core.check("gameplay","quest_trace "+part,native_line.call(when),line)
	if line:
		print(line)
	return line

func follow(id:int,map_id:int,hero:Vector2,now:int) -> String:
	return emit("follow",func(when): return mirror.follow(id,map_id,hero,now,when),
		func(when): return script_follow(id,map_id,hero,now,when))

func watching(map_id:int,now:int) -> int:
	if not mirror:
		return script_watching(map_id,now)
	var watched:int = mirror.watching(map_id,now)
	if native():
		return watched
	var expected := script_watching(map_id,now)
	Core.check("gameplay","quest_trace watching",watched,expected)
	return expected

func position_line(stage:String,id:int,map_id:int,hero:Vector2,now:int) -> String:
	return emit("position",func(when): return mirror.position_line(stage,id,map_id,hero,now,when),
		func(when): return script_position(stage,id,map_id,hero,now,when))

func destination(code:int,map_id:int,point:Vector2,now:int) -> String:
	return emit("destination",func(when): return mirror.destination(code,map_id,point,now,when),
		func(when): return script_destination(code,map_id,point,now,when))

# The core reads [id, template, hp, x, y]; the script reads only a matching row.
func spawn(stage:String,row:Dictionary,map_id:int,now:int) -> String:
	var code = row.get(11)
	var fields := [row.get(1,0),code if code is int else -1,row.get(9,0),row.get(6,0),row.get(7,0)]
	return emit("spawn",func(when): return mirror.spawn(stage,fields,map_id,now,when),
		func(when): return script_spawn(stage,row,map_id,now,when))

func target(id:int,map_id:int,selected:int,units:Dictionary,now:int) -> String:
	var code = units.get(maxi(0,selected),{}).get(11)
	return emit("target",func(when): return mirror.target(id,map_id,selected,code if code is int else null,now,when),
		func(when): return script_target(id,map_id,selected,units,now,when))

func script_follow(id:int,map_id:int,hero:Vector2,now:int,when:String) -> String:
	if id not in [258,268]:
		return ""
	if not role or role!=player or task!=id:
		return ""
	expiry = now+(180000 if id==268 else 120000)
	last_target = -1
	return script_position("follow",id,map_id,hero,now,when)

func script_watching(map_id:int,now:int) -> int:
	return resource if role and role==player and zone==map_id and now<expiry else 0

func log_line(message:String,when:String) -> String:
	return "[KTM%d] %sZ client role=%d map=%d %s"%[115 if task==268 else 107,when,role,zone,message]

func script_position(stage:String,id:int,map_id:int,hero:Vector2,now:int,when:String) -> String:
	if task!=id or not script_watching(map_id,now):
		return ""
	return log_line("%s x=%d y=%d"%[stage,hero.x,hero.y],when)

func script_destination(code:int,map_id:int,point:Vector2,now:int,when:String) -> String:
	if code!=resource or not script_watching(map_id,now):
		return ""
	return log_line("destination x=%d y=%d"%[point.x,point.y],when)

func script_spawn(stage:String,row:Dictionary,map_id:int,now:int,when:String) -> String:
	if row.get(11)!=resource or not script_watching(map_id,now):
		return ""
	return log_line("%s object=%d hp=%d x=%d y=%d"%[stage,row[1],row[9],row[6],row[7]],when)

func script_target(id:int,map_id:int,selected:int,units:Dictionary,now:int,when:String) -> String:
	var actor := maxi(0,selected)
	if task!=id or actor==last_target or not script_watching(map_id,now):
		return ""
	last_target = actor
	if actor==0:
		return log_line("target none",when)
	return log_line("target object=%d resource=%s"%[actor,units.get(actor,{}).get(11,"unknown")],when)
