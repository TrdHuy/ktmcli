extends RefCounted

# Only predefined events may enter the log. Network data, exception
# messages and arbitrary strings never pass through this boundary.
enum Event { PING_TIMEOUT, DISPOSED, ADDRESS_V4, ADDRESS_V6, ROLE_COPY, EXCEPTION, SERVER_TEST, SERVER_FIELD }

const LEVELS := ["log","success","info","warning","error","exception"]
const MESSAGES := ["Ping timeout","Transport disposed","IPv4","IPv6","Role copy failed","Operation failed","Receive from GS:",
	"Field {0}: [redacted]"]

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

static func allowed(debug_build:bool,editor:bool,feature:bool) -> bool:
	return debug_build and (editor or feature)

static func enabled() -> bool:
	return allowed(OS.is_debug_build(),OS.has_feature("editor"),OS.has_feature("enable_debug_log"))

static func describe(active:bool,level:String,event:int,ordinal:=0) -> Dictionary:
	if not active or level not in LEVELS or event<0 or event>=MESSAGES.size():
		return {}
	var text:String = MESSAGES[event]
	if event==Event.SERVER_FIELD:
		if ordinal<1:
			return {}
		text = text.format([ordinal])
	return {"kind":level,"text":text}

static func exception(active:bool,failure:Variant) -> Dictionary:
	if failure==null:
		return {}
	return describe(active,"exception",Event.EXCEPTION)

static func report(level:String,event:int,ordinal:=0):
	var row := describe(enabled(),level,event,ordinal)
	if row:
		print("[",row.kind,"] ",row.text)

static func report_exception(failure:Variant):
	var row := exception(enabled(),failure)
	if row:
		print("[",row.kind,"] ",row.text)

# UTF-8 ':' cannot occur inside a multi-byte code point. Preserve empty
# fields without decoding or retaining any server-supplied text.
static func field_count(body:PackedByteArray) -> int:
	return 1+body.count(58)

static func receive_test(body:PackedByteArray):
	if not enabled():
		return
	report("error",Event.SERVER_TEST)
	for index in field_count(body):
		report("error",Event.SERVER_FIELD,index+1)
