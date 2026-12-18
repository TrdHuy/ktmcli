extends RefCounted

const Route = preload("res://infra/network/driver/server_switch.gd")
const COMMAND = Route.COMMAND
const BLOCKED = Route.BLOCKED
enum Resume { RETRY, HOME, DROP, ENTER }

var bridge := KtmServerSwitch.new()
var target := {}
var pending := false
var announced := {}

func mark(step:String):
	if not announced.has(step):
		print("KTM_SWITCH native ",step)
		announced[step] = true

func local_port(settings:Dictionary) -> int:
	return bridge.local_port(settings)

# Empty means the configured game host.
func host(settings:Dictionary) -> String:
	return bridge.host(settings)

func allows(role:int) -> bool:
	return bridge.allows(role)

func suffix() -> String:
	return bridge.suffix()

func receive(body:PackedByteArray,role:int,settings:Dictionary) -> bool:
	var accepted := false
	if not pending and role>0 and Route.port(settings.get("game_port"))!=0:
		var raw := Route.Proto.unwrap(body)
		# An empty 14000 means home only if the original frame was empty.
		if raw or body.is_empty():
			accepted = bridge.receive(raw,role,settings,pending)
	if not accepted:
		return false
	pending = true
	var value := suffix()
	target = {} if value==Route.HOME else {"role":role,"endpoint":value.split(":",true,4)[4],"suffix":value}
	mark("HOME" if target.is_empty() else "CROSS")
	return true

func go_home() -> bool:
	var result:bool = bridge.go_home()
	if result:
		pending = true
		target = {}
		mark("HOME")
	return result

func request_body(uid:String,state:Dictionary,protocol:int,device:String) -> String:
	return bridge.request_body(uid,state,state.token,protocol,device)

func classify(code:String,retried:bool) -> int:
	var decision:int = bridge.resume(code,retried)
	mark("RESUME")
	return decision
