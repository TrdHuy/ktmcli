extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const COMMAND := 14000
const HOME := "0:0:0:0::0"
const BLOCKED := "Không thể chuyển máy chủ. Hãy kiểm tra kết nối QA."
var target := {}
var pending := false

static func port(value) -> int:
	if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(value) or value<1 or value>65535 or int(value)!=value:
		return 0
	return int(value)

# Without direct_servers the advertised address is only a lookup key. With it,
# an address that has no configured forward is the destination, as in Unity.
# ServerId identifies the original database, not the forwarded destination.
static func direct(settings:Dictionary) -> bool:
	var value = settings.get("direct_servers")
	return value is bool and value

static func forwarded(settings:Dictionary,endpoint:String) -> int:
	var allowed = settings.get("cross_forwards")
	return port(allowed.get(endpoint)) if allowed is Dictionary else 0

func local_port(settings:Dictionary) -> int:
	if target.is_empty():
		return port(settings.get("game_port"))
	var number := forwarded(settings,target.endpoint)
	return number if number or not direct(settings) else int(target.endpoint.get_slice(":",1))

func host(settings:Dictionary) -> String:
	if target.is_empty() or not direct(settings) or forwarded(settings,target.endpoint):
		return ""
	return target.endpoint.get_slice(":",0)

func receive(body:PackedByteArray,role:int,settings:Dictionary) -> bool:
	if pending or role<=0 or port(settings.get("game_port"))==0:
		return false
	var raw := Proto.unwrap(body)
	if raw.is_empty() and not body.is_empty():
		return false
	# The server constructs the return message with RoleId=0. Protobuf can
	# omit that default and can still include the GameType initializer (1).
	if raw.is_empty() or raw in [PackedByteArray([16,0]),PackedByteArray([32,1]),PackedByteArray([16,0,32,1])]:
		return go_home()
	# Ignore the embedded web token and keep using the authenticated session.
	var row = Proto.parse(PackedStringArray(["-","long","long","long","-","-","long","bytes","long"]),
		{4:1},raw,[2,3,7,8,9])
	if row==null or row[2]!=role or row[3]<=0 or row[4]<=0 or row[4]>2147483647 or row[7]<=0 or row[7]>2147483647 or port(row[9])==0:
		return false
	var address:PackedByteArray = row[8]
	if address.size()<7 or address.size()>15:
		return false
	for byte in address:
		if byte!=46 and (byte<48 or byte>57):
			return false
	var host := address.get_string_from_ascii()
	if not host.is_valid_ip_address() or host.count(".")!=3:
		return false
	for part in host.split("."):
		if str(int(part))!=part:
			return false
	var endpoint := "%s:%d"%[host,row[9]]
	if not direct(settings) and not forwarded(settings,endpoint):
		return false
	target = {"endpoint":endpoint,"role":role,"suffix":"%d:%d:%d:%d:%s"%[role,row[3],row[4],row[7],endpoint]}
	pending = true
	return true

func go_home() -> bool:
	if target.is_empty():
		return false
	target = {}
	pending = true
	return true

func suffix() -> String:
	return target.get("suffix",HOME)
