extends RefCounted

# Only predefined events may enter the log. Network data, exception
# messages and arbitrary strings never pass through this boundary.
enum Event { PING_TIMEOUT, DISPOSED, ADDRESS_V4, ADDRESS_V6, ROLE_COPY, EXCEPTION }

const LEVELS := ["log","success","info","warning","error","exception"]
const MESSAGES := ["Ping timeout","Transport disposed","IPv4","IPv6","Role copy failed","Operation failed"]

static func describe(enabled:bool,level:String,event:int) -> Dictionary:
	if not enabled or level not in LEVELS or event<0 or event>=MESSAGES.size():
		return {}
	return {"kind":level,"text":MESSAGES[event]}

static func report(level:String,event:int):
	var row := describe(Engine.is_editor_hint() or OS.has_feature("enable_debug_log"),level,event)
	if row:
		print("[",row.kind,"] ",row.text)
