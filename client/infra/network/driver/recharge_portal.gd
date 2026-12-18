extends RefCounted

# PlayZone_Network.cs:4266. Accepting "Xu không đủ" opens the account website
# with base64("account;token"). Unity hard-codes the address. Here the operator
# sets recharge_url in session.json, and without it nothing leaves the client.
const Endpoint = preload("res://infra/network/driver/endpoint.gd")
const TITLE := "Nạp tiền"
const MISSING := "Chưa cấu hình cổng nạp trên máy chủ này."

static func page(value) -> String:
	if not value is String:
		return ""
	var start:int = value.find("://")
	var slash:int = value.find("/",start+3) if start>0 else -1
	if slash<0 or Endpoint.parse(value.substr(0,slash)).is_empty():
		return ""
	# The address carries the session token. Plain http is only for a LAN test host.
	if value.begins_with("http://") and not Endpoint.parse(value.substr(0,slash)).host.is_valid_ip_address():
		return ""
	var path:String = value.substr(slash)
	return value if RegEx.create_from_string("^[A-Za-z0-9._~/-]+$").search(path) else ""

# Base64 may hold "+" and "/", which a query string would otherwise change.
static func address(value,account:String,token:String) -> String:
	var base := page(value)
	if base.is_empty() or account.is_empty() or token.is_empty():
		return ""
	return base+"?data="+Marshalls.utf8_to_base64(account+";"+token).uri_encode()

static func account(reply:String) -> String:
	var fields := reply.split(":")
	return fields[1] if fields.size()>1 else ""

static func refused(value) -> Dictionary:
	return {1:0,2:0,3:TITLE,4:"Xu của bạn không đủ, vui lòng nạp thêm tại %s"%page(value),5:["1"]}
