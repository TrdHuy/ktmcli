extends RefCounted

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
		mirror.set_player(value)
# ktmcore/gameplay: the trace state and the log lines come from
# ktmcore gameplay/quest_trace. The host stamps and prints the lines.
var mirror := KtmQuestTrace.new()

func configure(search:String):
	mirror.configure(search)
	role = mirror.role()

# UTC time with milliseconds.
static func stamp() -> String:
	var unix := Time.get_unix_time_from_system()
	return "%s.%03d"%[Time.get_datetime_string_from_unix_time(int(unix)),int(unix*1000)%1000]

# Print a line and return it.
func emit(line:String) -> String:
	if line:
		print(line)
	return line

func follow(id:int,map_id:int,hero:Vector2,now:int) -> String:
	return emit(mirror.follow(id,map_id,hero,now,stamp()))

func watching(map_id:int,now:int) -> int:
	return mirror.watching(map_id,now)

func position_line(stage:String,id:int,map_id:int,hero:Vector2,now:int) -> String:
	return emit(mirror.position_line(stage,id,map_id,hero,now,stamp()))

func destination(code:int,map_id:int,point:Vector2,now:int) -> String:
	return emit(mirror.destination(code,map_id,point,now,stamp()))

# The core reads [id, template, hp, x, y]; the script reads only a matching row.
func spawn(stage:String,row:Dictionary,map_id:int,now:int) -> String:
	var code = row.get(11)
	var fields := [row.get(1,0),code if code is int else -1,row.get(9,0),row.get(6,0),row.get(7,0)]
	return emit(mirror.spawn(stage,fields,map_id,now,stamp()))

func target(id:int,map_id:int,selected:int,units:Dictionary,now:int) -> String:
	var code = units.get(maxi(0,selected),{}).get(11)
	return emit(mirror.target(id,map_id,selected,code if code is int else null,now,stamp()))
