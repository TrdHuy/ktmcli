extends RefCounted

const Reply = preload("res://infra/network/driver/result_codes.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
var token := -1
var last := -60000
var delta := 0

func sign_in(reply:String) -> String:
	reset()
	if not reply.is_valid_int():
		return "Đăng nhập thất bại."
	var code := int(reply)
	match code:
		Reply.Login.EXPIRED: return "Phiên đăng nhập đã hết hạn, hãy thoát Game và đăng nhập lại..."
		Reply.Login.CLOSING,Reply.World.CLOSING: return "Tài khoản hiện đang Online, hãy thử đăng nhập lại!"
		Reply.Login.OLD_CLIENT: return "Không đăng nhập được vào server game, phiên bản client quá cũ, vui lòng cập nhật client và đăng nhập lại!"
		-10: return "Tài khoản bị hệ thống chặn, hãy liên hệ với hỗ trợ!"
		Reply.Login.FULL: return "Máy chủ hiện đã đầy, hãy chọn máy chủ khác!"
	if code<0:
		return "Đăng nhập thất bại, mã lỗi: %d"%code
	token = code
	return ""

func reset():
	token = -1
	last = -60000
	delta = 0

func due(role:int,now:int) -> PackedByteArray:
	if token<0 or role<=0 or now-last<60000:
		return []
	last = now
	return Proto.encode("scclient_heart",{1:role,2:token,4:now*10000})

func sync(role:int,body:PackedByteArray,now:int):
	var heart = Proto.decode("scclient_heart",body,[1,3])
	if heart!=null and heart[1]==role:
		delta = heart[3]-now
