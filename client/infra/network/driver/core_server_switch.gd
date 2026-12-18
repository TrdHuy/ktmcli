extends RefCounted

const Route = preload("res://infra/network/driver/server_switch.gd")
const SignIn = preload("res://infra/network/driver/sign_in.gd")
const Reply = preload("res://infra/network/driver/result_codes.gd")
const COMMAND = Route.COMMAND
const BLOCKED = Route.BLOCKED
enum Resume { RETRY, HOME, DROP, ENTER }

var mode := str(ProjectSettings.get_setting("ktmcore/server_switch","script"))
var bridge:RefCounted
var reference:Route
var target := {}
var pending := false
var announced := {}

func _init():
	if mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmServerSwitch"):
			bridge = ClassDB.instantiate(&"KtmServerSwitch")
		if not bridge:
			push_error("KTM_SWITCH missing extension")
	if mode!="native" or not bridge:
		reference = Route.new()

func mark(step:String):
	if bridge and not announced.has(step):
		print("KTM_SWITCH ",mode," ",step)
		announced[step] = true

func local_port(settings:Dictionary) -> int:
	if not bridge:
		return reference.local_port(settings)
	var result:int = bridge.local_port(settings)
	if reference:
		var original := reference.local_port(settings)
		if original!=result:
			push_error("KTM_SWITCH mismatch port")
		return original
	return result

# Empty means the configured game host.
func host(settings:Dictionary) -> String:
	if not bridge:
		return reference.host(settings)
	var result:String = bridge.host(settings)
	if reference:
		var original := reference.host(settings)
		if original!=result:
			push_error("KTM_SWITCH mismatch host")
		return original
	return result

func allows(role:int) -> bool:
	var original:bool = target.get("role",role)==role
	if not bridge:
		return original
	var result:bool = bridge.allows(role)
	if reference and original!=result:
		push_error("KTM_SWITCH mismatch role")
	return original if reference else result

func suffix() -> String:
	return reference.suffix() if reference else bridge.suffix()

func receive(body:PackedByteArray,role:int,settings:Dictionary) -> bool:
	var accepted := false
	if bridge and not pending and role>0 and Route.port(settings.get("game_port"))!=0:
		var raw := Route.Proto.unwrap(body)
		# An empty 14000 means home only if the original frame was empty.
		if raw or body.is_empty():
			accepted = bridge.receive(raw,role,settings,pending)
	if reference:
		reference.pending = pending
		var original := reference.receive(body,role,settings)
		if bridge and (original!=accepted or reference.suffix()!=bridge.suffix()):
			push_error("KTM_SWITCH mismatch route")
		accepted = original
	if not accepted:
		return false
	pending = true
	if reference:
		target = reference.target
	else:
		var value := suffix()
		target = {} if value==Route.HOME else {"role":role,"endpoint":value.split(":",true,4)[4],"suffix":value}
	mark("HOME" if target.is_empty() else "CROSS")
	return true

func go_home() -> bool:
	var result:bool = bridge.go_home() if bridge else false
	if reference:
		var original := reference.go_home()
		if bridge and original!=result:
			push_error("KTM_SWITCH mismatch redirect")
		result = original
	if result:
		pending = true
		target = {}
		mark("HOME")
	return result

func request_body(uid:String,state:Dictionary,protocol:int,device:String) -> String:
	if not bridge:
		return SignIn.game_request(uid,state,state.token,protocol,suffix(),device)
	var body:String = bridge.request_body(uid,state,state.token,protocol,device)
	if reference:
		var original := SignIn.game_request(uid,state,state.token,protocol,reference.suffix(),device)
		if original!=body:
			push_error("KTM_SWITCH mismatch command 100")
		return original
	return body

func classify(code:String,retried:bool) -> int:
	var decision := Resume.DROP
	if bridge:
		decision = bridge.resume(code,retried)
		mark("RESUME")
	if reference:
		var original := Resume.DROP
		if code in ["",str(Reply.Login.CLOSING),str(Reply.World.CLOSING)]:
			original = Resume.RETRY
		elif code==str(Reply.World.HOME) and not retried and target:
			original = Resume.HOME
		elif code.is_valid_int() and int(code)>=0:
			original = Resume.ENTER
		if bridge and decision!=original:
			push_error("KTM_SWITCH mismatch resume")
		return original
	return decision
