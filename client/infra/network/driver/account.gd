extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

# Wire tags are one-based. An unset string in the change response remains null.
const MODELS := {
	"login": {"code":0, "message":"", "access":"", "last_time":"", "last_ip":"", "role":0},
	"reply": {"uid":"", "account":"", "timestamp":0, "mode":"1", "ticket":""},
	"register": {"code":0, "message":""},
	"change": {"code":0, "message":null, "ticket":null, "expiry":0, "captcha":null},
}

static func decode(kind:String,fields:Dictionary) -> Dictionary:
	return Core.route("session",&"KtmSession","account "+kind,func(core): return core.decode_account(kind,fields),
		func(): return script_decode(kind,fields))

static func script_decode(kind:String,fields:Dictionary) -> Dictionary:
	if not MODELS.has(kind):
		return {}
	var result:Dictionary = MODELS[kind].duplicate()
	var tag := 0
	for key in result:
		tag += 1
		if not fields.has(tag):
			continue
		var value = fields[tag]
		if result[key] is int:
			if not value is int:
				return {}
			result[key] = value if key=="timestamp" else (value << 32) >> 32
		else:
			if not value is PackedByteArray:
				return {}
			result[key] = value.get_string_from_utf8()
	return result
