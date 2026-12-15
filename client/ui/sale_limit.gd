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
