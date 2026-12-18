extends RefCounted

const Reply = preload("res://infra/network/driver/result_codes.gd")
const Account = preload("res://infra/network/driver/account.gd")
const Roster = preload("res://infra/network/driver/roster.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const SPACES := "\t\n\u000b\f\r \u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000"
const CONNECT := "Không thể đăng nhập. Hãy kiểm tra kết nối mạng."
const FAILED := "Đăng nhập thất bại, vui lòng thử lại sau."
const MAINTENANCE := "Server đang bảo trì, vui lòng thử lại sau."
const INVALID := "Sai cấu trúc dữ liệu."
const UNREACHABLE := "Kết nối tới máy chủ thất bại, xin hãy thử lại sau."
const INTERRUPTED := "Kết nối tới máy chủ bị gián đoạn."

static func script_login_error(fields:Dictionary,reply:Dictionary,unavailable:bool) -> String:
	if unavailable:
		return CONNECT
	if reply.is_empty():
		return FAILED
	if reply.code!=0:
		return reply.message if reply.message else FAILED
	return "" if fields.has(3) and reply.access else FAILED

static func script_verify(fields:Dictionary) -> Dictionary:
	var data := Account.decode("reply",fields)
	if not data or not fields.has(1):
		return {"error":MAINTENANCE}
	var uid:String = data.uid
	match uid:
		"-1":
			return {"error":"Sai tài khoản hoặc mật khẩu."}
		"-2":
			return {"error":"Phiên đăng nhập đã hết hạn, hãy thử đăng nhập lại."}
		"-10":
			return {"error":INVALID}
		"-4":
			return {"error":"Tài khoản hiện đang bị khóa, vui lòng liên hệ bộ phận hỗ trợ để được giúp đỡ."}
	if uid.begins_with("-3"):
		var part := uid.get_slice(":",1).lstrip(SPACES).rstrip(SPACES) if uid.contains(":") else ""
		var wait := part.to_int() if part.is_valid_int() and Roster.fits_integer(part) else 0
		return {"error":"Tài khoản hiện bị khóa đăng nhập, hãy thử lại sau %d giây nữa."%wait}
	# Never let a missing flag silently inherit the model's default.
	if not fields.has_all([2,3,4,5]) or data.mode not in ["0","1"]:
		return {"error":INVALID}
	for field in ["uid","account","ticket"]:
		data[field] = data[field].replace(":","")
		if data[field].is_empty():
			return {"error":INVALID}
	if data.uid.begins_with("-"):
		return {"error":INVALID}
	return {"identity":data}

# The same error numbers have different meanings at the login and game stages.
static func script_ticket(fields:PackedStringArray,expected:String) -> Dictionary:
	if fields.is_empty():
		return {"error":INTERRUPTED}
	match fields[0]:
		"-1":
			return {"error":"Tài khoản hoặc mật khẩu nhập vào không chính xác."}
		_ when fields[0]==str(Reply.Ticket.OLD_CLIENT):
			return {"error":"Phiên bản Client đã cũ, hãy tiến hành cập nhật trước tiên."}
		_ when fields[0]==str(Reply.Ticket.EXPIRED):
			return {"error":"Phiên đăng nhập đã hết hạn, hãy thoát và tiến hành đăng nhập lại."}
		_ when fields[0]==str(Reply.World.DISABLED):
			return {"error":UNREACHABLE}
	if fields.size()!=4 or fields[0]!=expected or not fields[1] or not fields[2] or fields[3] not in ["0","1"]:
		return {"error":INTERRUPTED}
	return {"user":fields[1],"ticket":fields[2],"adult":fields[3]}

static func script_game_request(uid:String,state:Dictionary,nonce:int,protocol:int,suffix:String,device:String) -> String:
	if not state.has_all(["user","ticket","adult"]) or state.adult not in ["0","1"]:
		return ""
	return "%s:%s:%s:%d:%d:%s:%s:%s"%[uid,state.user,state.ticket,nonce,protocol,state.adult,device,suffix]

# TCPGame sends model in 104 and the platform's generation name in 688.
# Unknown iOS generations keep the QA fallback until mapped against Unity.
static func script_device_fields(platform:String,model:String) -> Array:
	if platform=="Android":
		return [model,model]
	if platform=="iOS":
		return [model,"iPhone8Plus" if model in ["iPhone10,2","iPhone10,5"] else "-1"]
	return ["Unknow","-1"]

enum Access { NONE, CONNECTION, FAILED, MESSAGE, MAINTENANCE, CREDENTIALS, EXPIRED, INVALID, LOCKED,
	WAIT, INTERRUPTED, OLD_CLIENT, UNREACHABLE }

static func route(part:String,native:Callable,script:Callable):
	return Core.route("session",&"KtmSession",part,native,script)

static func login_error(fields:Dictionary,reply:Dictionary,unavailable:bool) -> String:
	return route("login",func(core):
		var result:Array = core.login(fields,unavailable)
		match result[0]:
			Access.NONE: return ""
			Access.CONNECTION: return CONNECT
			Access.MESSAGE: return result[1]
		return FAILED,
		func(): return script_login_error(fields,reply,unavailable))

static func verify(fields:Dictionary) -> Dictionary:
	return route("verify",func(core):
		var result:Dictionary = core.verify(fields)
		match result.error:
			Access.NONE: return {"identity":result.identity}
			Access.CREDENTIALS: return {"error":"Sai tài khoản hoặc mật khẩu."}
			Access.EXPIRED: return {"error":"Phiên đăng nhập đã hết hạn, hãy thử đăng nhập lại."}
			Access.INVALID: return {"error":INVALID}
			Access.LOCKED: return {"error":"Tài khoản hiện đang bị khóa, vui lòng liên hệ bộ phận hỗ trợ để được giúp đỡ."}
			Access.WAIT: return {"error":"Tài khoản hiện bị khóa đăng nhập, hãy thử lại sau %d giây nữa."%result.wait}
		return {"error":MAINTENANCE},
		func(): return script_verify(fields))

static func ticket(fields:PackedStringArray,expected:String) -> Dictionary:
	return route("ticket",func(core):
		var result:Dictionary = core.ticket(fields,expected)
		match result.error:
			Access.NONE: return {"user":result.user,"ticket":result.ticket,"adult":result.adult}
			Access.CREDENTIALS: return {"error":"Tài khoản hoặc mật khẩu nhập vào không chính xác."}
			Access.OLD_CLIENT: return {"error":"Phiên bản Client đã cũ, hãy tiến hành cập nhật trước tiên."}
			Access.EXPIRED: return {"error":"Phiên đăng nhập đã hết hạn, hãy thoát và tiến hành đăng nhập lại."}
			Access.UNREACHABLE: return {"error":UNREACHABLE}
		return {"error":INTERRUPTED},
		func(): return script_ticket(fields,expected))

static func game_request(uid:String,state:Dictionary,nonce:int,protocol:int,suffix:String,device:String) -> String:
	return route("game request",func(core): return core.game_request(uid,state,nonce,protocol,suffix,device),
		func(): return script_game_request(uid,state,nonce,protocol,suffix,device))

static func device_fields(platform:String,model:String) -> Array:
	return route("device",func(core): return core.device_fields(platform,model),
		func(): return script_device_fields(platform,model))
