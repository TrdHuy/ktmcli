extends RefCounted

static var session_core := KtmSession.new()

static func decode(kind:String,fields:Dictionary) -> Dictionary:
	return session_core.decode_account(kind,fields)
