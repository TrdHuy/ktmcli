extends RefCounted

# The caller decides when to tick and round. A token countdown can reach -1.
static func display(seconds:int) -> String:
	if seconds>=86400:
		return "%d ngày"%(seconds/86400)
	if seconds>=3600:
		return "%d giờ"%(seconds/3600)
	return "%d:%02d"%[seconds/60,seconds%60]
