extends RefCounted

const SignIn = preload("res://infra/network/driver/sign_in.gd")
const Roster = preload("res://infra/network/driver/roster.gd")
const Route = preload("res://infra/network/driver/server_switch.gd")
var mode := str(ProjectSettings.get_setting("ktmcore/world_login",ProjectSettings.get_setting("ktmcore/entry","script")))
var bridge:RefCounted

func authorize(verified:Dictionary,server:int,protocol:int,device:String) -> String:
	if mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmWorldLogin"):
			bridge = ClassDB.instantiate(&"KtmWorldLogin") as RefCounted
		if not bridge:
			push_error("KTM_WORLD_LOGIN missing extension")
			return ""
	var candidate := ""
	if bridge:
		candidate = bridge.authorize(verified.uid,verified.account,verified.mode,verified.ticket,verified.timestamp,server,protocol,device)
		if mode=="native":
			return candidate
	var original := "%d:%s:%s:%d:%s:%s"%[protocol,verified.uid,verified.account,verified.timestamp,verified.mode,verified.ticket]
	if bridge and original!=candidate:
		push_error("KTM_WORLD_LOGIN mismatch 20 request")
	return original

func decide(command:int,original:Dictionary,candidate:Dictionary) -> Dictionary:
	if not bridge:
		return original
	if mode=="native":
		return candidate
	if original!=candidate:
		push_error("KTM_WORLD_LOGIN mismatch "+str(command))
	return original

func token(reply:String,user:String,parsed:Dictionary,protocol:int,suffix:String,device:String) -> Dictionary:
	var candidate:Dictionary = bridge.receive(20,reply,0) if bridge else {}
	var valid := not parsed.has("error")
	# WorldLogin starts at home. A previously redirected session uses the
	# existing host route instead of replacing the suffix with a home route.
	if suffix!=Route.HOME:
		if valid and candidate.get("next",0)==100:
			candidate.body = SignIn.game_request(user,parsed,-1,protocol,suffix,device)
	if bridge and mode=="native":
		return candidate
	var body:String = SignIn.game_request(user,parsed,-1,protocol,suffix,device) if valid else ""
	return decide(20,{"next":100 if valid else 0,"body":body,"delay_ms":150 if valid else 0},candidate)

func authenticated(reply:String,ok:bool,user:String,server:int,now:int) -> Dictionary:
	var candidate:Dictionary = bridge.receive(100,reply,now) if bridge else {}
	if bridge and mode=="native":
		return candidate
	return decide(100,{"next":101 if ok else 0,"body":user+":"+str(server) if ok else "","delay_ms":0},candidate)

func roster(reply:String,identity:String) -> Dictionary:
	var candidate:Dictionary = bridge.receive(101,reply,0) if bridge else {}
	if bridge and mode=="native":
		return candidate
	var empty := reply.get_slice(":",0)=="0"
	var rows:Array = [] if empty else Roster.decode(reply)
	return decide(101,{"next":40000 if empty else 0,"body":identity if empty else "","delay_ms":0,
		"rows":rows,"role":maxi(0,Roster.selected_id(rows,0))},candidate)
