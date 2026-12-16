extends RefCounted

# Only predefined events may enter the log. Network data, exception
# messages and arbitrary strings never pass through this boundary.
enum Event { PING_TIMEOUT, DISPOSED, ADDRESS_V4, ADDRESS_V6, ROLE_COPY, EXCEPTION, SERVER_TEST }

const LEVELS := ["log","success","info","warning","error","exception"]
const MESSAGES := ["Ping timeout","Transport disposed","IPv4","IPv6","Role copy failed","Operation failed","Receive from GS:"]

const TEST := 32123

# ASCIIEncoding replaces each unsupported UTF-16 code unit independently.
static func ascii(text:String) -> String:
	var body := PackedByteArray()
	for character in text:
		var point := character.unicode_at(0)
		body.append(point if point<128 else 63)
		if point>65535:
			body.append(63)
	return body.get_string_from_ascii()

static func describe(enabled:bool,level:String,event:int) -> Dictionary:
	if not enabled or level not in LEVELS or event<0 or event>=MESSAGES.size():
		return {}
	return {"kind":level,"text":MESSAGES[event]}

static func report(level:String,event:int):
	var row := describe(Engine.is_editor_hint() or OS.has_feature("enable_debug_log"),level,event)
	if row:
		print("[",row.kind,"] ",row.text)
