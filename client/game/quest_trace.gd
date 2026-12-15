extends RefCounted

# Browser diagnostics are opt-in and scoped to one character and destination.
var role := 0
var task := 258
var zone := 59
var resource := 2057
var expiry := 0
var last_target := -1
var initialized := false
var player := 0

func configure(search:String):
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

func follow(id:int,map_id:int,hero:Vector2,now:int) -> String:
	if id not in [258,268]:
		return ""
	if not role or role!=player or task!=id:
		return ""
	expiry = now+(180000 if id==268 else 120000)
	last_target = -1
	return position_line("follow",id,map_id,hero,now)

func watching(map_id:int,now:int) -> int:
	return resource if role and role==player and zone==map_id and now<expiry else 0

func log_line(message:String) -> String:
	var unix := Time.get_unix_time_from_system()
	var stamp := "%s.%03d"%[Time.get_datetime_string_from_unix_time(int(unix)),int(unix*1000)%1000]
	var line := "[KTM%d] %sZ client role=%d map=%d %s"%[115 if task==268 else 107,stamp,role,zone,message]
	print(line)
	return line

func position_line(stage:String,id:int,map_id:int,hero:Vector2,now:int) -> String:
	if task!=id or not watching(map_id,now):
		return ""
	return log_line("%s x=%d y=%d"%[stage,hero.x,hero.y])

func destination(code:int,map_id:int,point:Vector2,now:int) -> String:
	if code!=resource or not watching(map_id,now):
		return ""
	return log_line("destination x=%d y=%d"%[point.x,point.y])

func spawn(stage:String,row:Dictionary,map_id:int,now:int) -> String:
	if row.get(11)!=resource or not watching(map_id,now):
		return ""
	return log_line("%s object=%d hp=%d x=%d y=%d"%[stage,row[1],row[9],row[6],row[7]])

func target(id:int,map_id:int,selected:int,units:Dictionary,now:int) -> String:
	var actor := maxi(0,selected)
	if task!=id or actor==last_target or not watching(map_id,now):
		return ""
	last_target = actor
	if actor==0:
		return log_line("target none")
	return log_line("target object=%d resource=%s"%[actor,units.get(actor,{}).get(11,"unknown")])
