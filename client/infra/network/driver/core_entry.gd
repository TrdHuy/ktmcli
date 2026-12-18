extends RefCounted

# The coordinator owns the live role, clock, transfers and writes. This object
# returns request bodies and decisions for one 104 -> 105 -> 106 sequence.
var mode := str(ProjectSettings.get_setting("ktmcore/entry","script"))
var bridge:RefCounted
var selected := 0

func checked(command:int,original:String,candidate:String) -> String:
	if mode=="native":
		return candidate
	if original!=candidate:
		push_error("KTM_ENTRY mismatch "+str(command))
	return original

func start(role:int,user:String,model:String,device:String) -> String:
	selected = role
	if mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmEntry"):
			bridge = ClassDB.instantiate(&"KtmEntry") as RefCounted
		if not bridge:
			push_error("KTM_ENTRY missing extension")
			return ""
	var original := "%s:%d:%s:%s" % [user,role,device,model]
	if not bridge:
		return original
	return checked(104,original,bridge.start(role,user,model,device))

func sync_body(raw:PackedByteArray,ms:int) -> String:
	var original := "%d:%d"%[selected,ms*10000]
	if not bridge:
		return original
	var candidate:String = bridge.role_reply(raw,ms)
	if not candidate.is_empty() and candidate==original:
		print("KTM_ENTRY ",mode," 104")
	return checked(105,original,candidate)

func synchronized_reply(reply:String,ms:int) -> bool:
	var valid := reply.get_slice(":",0)==str(selected)
	if not bridge:
		return valid
	var candidate:bool = bridge.synchronized_reply(reply,ms)
	if mode=="compare" and valid!=candidate:
		push_error("KTM_ENTRY mismatch sync")
	if valid and candidate:
		print("KTM_ENTRY ",mode," 105")
	return candidate if mode=="native" else valid

func play(role:int) -> String:
	# A preloaded host snapshot can start directly at 106.
	if not bridge:
		return str(role)
	if role!=selected:
		return ""
	return checked(106,str(role),bridge.play())

func play_reply(role:int,reply:String,model:String,transfer:bool,pending:bool,now:int) -> Dictionary:
	var matched := reply==str(role)
	var active := matched and not transfer
	var announce := active and not pending
	var original := {"accepted":active if pending else matched,"active":active,"announce":announce,
		"device":"%d:%s"%[role,model] if announce else ""}
	if not bridge:
		return original
	var candidate:Dictionary = bridge.play_reply(reply,model,transfer,pending,now)
	if mode=="compare" and original!=candidate:
		push_error("KTM_ENTRY mismatch play")
	if mode=="native":
		return candidate
	return original
