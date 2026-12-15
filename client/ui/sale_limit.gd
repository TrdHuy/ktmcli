extends RefCounted

static func duration(seconds:int) -> String:
	if seconds>=86400:
		return "%d ngày"%floori(seconds/86400.0)
	if seconds>=3600:
		return "%d giờ"%floori(seconds/3600.0)
	return "%d:%02d"%[int(seconds/60.0),seconds%60]

static func caption(item:Dictionary,elapsed:int,token:bool) -> String:
	match item.get("limit",-1):
		0,1,2:
			return "%s %d"%[["Ngày","Tuần","Số lượng"][item.limit],item.remaining]
		3:
			# The two Unity widgets test <= 0 and < 0 respectively before decrementing.
			var start:float = item.get("duration_ms",0)/1000.0
			if start<0 or (start==0 and not token):
				return "Thời gian"
			var seconds:int = int(start)-1-elapsed
			return "Thời gian "+duration(maxi(-1 if token else 0,seconds))
	return ""

static func label(base:String,item:Dictionary,elapsed:int=0,token:bool=false) -> String:
	var extra := caption(item,elapsed,token)
	return base if extra.is_empty() else base+" · "+extra

# Token timers decrement before drawing and check for timeout only on
# the following tick. The final text remains visible unless asked to hide.
var remaining := 0.0
var waiting := 0.0
var timed_out := false
var hide_at_end := false
var visible := false
var text := ""

func start(milliseconds:int,hide_on_timeout:bool=false):
	remaining = milliseconds/1000.0
	waiting = 0.0
	timed_out = false
	hide_at_end = hide_on_timeout
	visible = true
	advance(0)

func advance(delta:float) -> bool:
	if timed_out or not visible:
		return false
	waiting -= delta
	if waiting>0:
		return false
	if remaining<0:
		timed_out = true
		visible = not hide_at_end
		return true
	remaining -= 1
	text = duration(int(remaining))
	waiting = 1.0
	return false
