extends RefCounted

var phase := "guest"
var role := 0

func config() -> Dictionary:
	return preload("res://app/boot/config.gd").read()

func decide(intent:Dictionary) -> String:
	match intent.get("op",""):
		"login":
			if phase in ["guest","lost"]:
				phase = "authenticating"
				return "login"
		"select":
			if phase=="roster":
				phase = "entering"
				return "select"
		"leave":
			if phase=="playing":
				return "leave"
		"outfit","retry":
			return intent.op
	return ""

func observe(data:Dictionary):
	phase = data.phase
	role = data.get("role",0)
