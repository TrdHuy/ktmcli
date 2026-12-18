extends RefCounted

# The coordinator owns the live role, clock, transfers and writes. This object
# returns request bodies and decisions for one 104 -> 105 -> 106 sequence.
var bridge := KtmEntry.new()
var selected := 0

func start(role:int,user:String,model:String,device:String) -> String:
	selected = role
	return bridge.start(role,user,model,device)

func sync_body(raw:PackedByteArray,ms:int) -> String:
	var body:String = bridge.role_reply(raw,ms)
	if body:
		print("KTM_ENTRY native 104")
	return body

func synchronized_reply(reply:String,ms:int) -> bool:
	var accepted:bool = bridge.synchronized_reply(reply,ms)
	if accepted:
		print("KTM_ENTRY native 105")
	return accepted

func play(role:int) -> String:
	return bridge.play() if role==selected else ""

func play_reply(reply:String,model:String,transfer:bool,pending:bool,now:int) -> Dictionary:
	return bridge.play_reply(reply,model,transfer,pending,now)
