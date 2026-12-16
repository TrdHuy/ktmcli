extends RefCounted

const Reply = preload("res://infra/network/driver/result_codes.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
var mode := str(ProjectSettings.get_setting("ktmcore/pulse","script"))
var bridge:RefCounted
var token := -1:
	set(value):
		token = value
		if bridge:
			bridge.sign_in(str(value))
var last := -60000
var delta := 0

func _init():
	if mode in ["compare","native"]:
		if ClassDB.class_exists(&"KtmTiming"):
			bridge = ClassDB.instantiate(&"KtmTiming") as RefCounted
		if not bridge:
			push_error("KTM_PULSE missing extension")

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
	if bridge:
		var candidate:PackedByteArray = bridge.heartbeat(role,now)
		if mode=="native":
			if not candidate.is_empty():
				last = now
			return candidate
		var reference := script_due(role,now)
		if candidate!=reference:
			push_error("KTM_PULSE mismatch heartbeat")
		return reference
	return script_due(role,now)

func script_due(role:int,now:int) -> PackedByteArray:
	if token<0 or role<=0 or now-last<60000:
		return []
	last = now
	return Proto.encode("scclient_heart",{1:role,2:token,4:now*10000})

func sync(role:int,body:PackedByteArray,now:int):
	if bridge:
		bridge.sync_heartbeat(role,body,now)
		var candidate:int = bridge.status().delta
		if mode=="native":
			delta = candidate
			return
		script_sync(role,body,now)
		if delta!=candidate:
			push_error("KTM_PULSE mismatch time")
		return
	script_sync(role,body,now)

func script_sync(role:int,body:PackedByteArray,now:int):
	var heart = Proto.decode("scclient_heart",body,[1,3])
	if heart!=null and heart[1]==role:
		delta = heart[3]-now
