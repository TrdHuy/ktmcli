extends RefCounted

static func display(remaining:float) -> String:
	var seconds := maxi(0,ceili(remaining)-1)
	if seconds>=86400:
		return "%d ngày"%(seconds/86400)
	if seconds>=3600:
		return "%d giờ"%(seconds/3600)
	return "%d:%02d"%[seconds/60,seconds%60]
