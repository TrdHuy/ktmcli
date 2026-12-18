extends RefCounted

const Account = preload("res://infra/network/driver/account.gd")
static var session_core := KtmSession.new()
const CONNECT := "Không thể đăng nhập. Hãy kiểm tra kết nối mạng."
const FAILED := "Đăng nhập thất bại, vui lòng thử lại sau."
const MAINTENANCE := "Server đang bảo trì, vui lòng thử lại sau."
const INVALID := "Sai cấu trúc dữ liệu."
const UNREACHABLE := "Kết nối tới máy chủ thất bại, xin hãy thử lại sau."
const INTERRUPTED := "Kết nối tới máy chủ bị gián đoạn."

enum Access { NONE, CONNECTION, FAILED, MESSAGE, MAINTENANCE, CREDENTIALS, EXPIRED, INVALID, LOCKED,
	WAIT, INTERRUPTED, OLD_CLIENT, UNREACHABLE }

static func login_error(fields:Dictionary,reply:Dictionary,unavailable:bool) -> String:
	var result:Array = session_core.login(fields,unavailable)
	match result[0]:
		Access.NONE: return ""
		Access.CONNECTION: return CONNECT
		Access.MESSAGE: return result[1]
	return FAILED

static func verify(fields:Dictionary) -> Dictionary:
	var result:Dictionary = session_core.verify(fields)
	match result.error:
		Access.NONE: return {"identity":result.identity}
		Access.CREDENTIALS: return {"error":"Sai tài khoản hoặc mật khẩu."}
		Access.EXPIRED: return {"error":"Phiên đăng nhập đã hết hạn, hãy thử đăng nhập lại."}
		Access.INVALID: return {"error":INVALID}
		Access.LOCKED: return {"error":"Tài khoản hiện đang bị khóa, vui lòng liên hệ bộ phận hỗ trợ để được giúp đỡ."}
		Access.WAIT: return {"error":"Tài khoản hiện bị khóa đăng nhập, hãy thử lại sau %d giây nữa."%result.wait}
	return {"error":MAINTENANCE}

static func ticket(fields:PackedStringArray,expected:String) -> Dictionary:
	var result:Dictionary = session_core.ticket(fields,expected)
	match result.error:
		Access.NONE: return {"user":result.user,"ticket":result.ticket,"adult":result.adult}
		Access.CREDENTIALS: return {"error":"Tài khoản hoặc mật khẩu nhập vào không chính xác."}
		Access.OLD_CLIENT: return {"error":"Phiên bản Client đã cũ, hãy tiến hành cập nhật trước tiên."}
		Access.EXPIRED: return {"error":"Phiên đăng nhập đã hết hạn, hãy thoát và tiến hành đăng nhập lại."}
		Access.UNREACHABLE: return {"error":UNREACHABLE}
	return {"error":INTERRUPTED}

static func game_request(uid:String,state:Dictionary,nonce:int,protocol:int,suffix:String,device:String) -> String:
	return session_core.game_request(uid,state,nonce,protocol,suffix,device)

static func device_fields(platform:String,model:String) -> Array:
	return session_core.device_fields(platform,model)
