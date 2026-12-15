extends RefCounted

const PREFIX := [0,1001,1022,1002,1023,1003,1024]

static func frame(state:int,elapsed:int) -> String:
	if state<1 or state>=PREFIX.size():
		return ""
	return "%d-%d"%[PREFIX[state],1+floori(elapsed/100.0)%20]
