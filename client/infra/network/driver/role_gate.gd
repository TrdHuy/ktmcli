extends RefCounted

const Core = preload("res://infra/network/driver/core_roles.gd")
var bridge := Core.create()

const Proto = preload("res://infra/network/driver/proto.gd")
const PERIOD := 120000
const INVALID := "Không thể khởi tạo dữ liệu đăng nhập hệ thống."

var received := -1
var next_check := -1
var message := ""
var title := "Lỗi"
var waiting := false
var village_error := ""

func start(now:int):
	if bridge:
		bridge.start(now)
	received = now
	next_check = now+PERIOD

func acknowledge(now:int):
	if bridge:
		bridge.acknowledge(now)
	if next_check>=0:
		received = now

func check(now:int) -> String:
	if bridge:
		var action:String = ["","ping","close"][bridge.check(now)]
		if Core.mode=="native":
			if action!="":
				next_check = now+PERIOD
			return action
		var expected := script_check(now)
		Core.check("gate timer",action,expected)
		return expected
	return script_check(now)

func script_check(now:int) -> String:
	if next_check<0 or now<next_check:
		return ""
	next_check = now+PERIOD
	# The original compares whole elapsed seconds with a strict > 120.
	return "close" if now-received>=PERIOD+1000 else "ping"

func reject(text:String,heading:="Lỗi"):
	message = text
	title = heading

# Ordinals of ktmcore GateError and PlayError.
enum Gate { NONE, FULL, LIST, LIMIT, LOCKED, TEMPORARY, WAIT, INVALID }
enum Play { NONE, MISSING, LOCKED, SUSPENDED, SECOND_PASSWORD, WAIT, RELOAD, INVALID }

func list_failed(reply:String):
	var error := script_list_error(reply)
	if bridge:
		var decided:int = bridge.list_error(reply)
		if Core.mode=="native":
			error = decided
		else:
			Core.check("list error",decided,error)
	match error:
		Gate.FULL:
			reject("Máy chủ hiện tại đã đầy, không thể thao tác được. Hãy chọn một máy chủ khác.","Thông báo")
		Gate.LIST:
			reject("Không thể tải danh sách nhân vật.","Lỗi thao tác")

static func script_list_error(reply:String) -> int:
	match reply.get_slice(":",0):
		"-1","":
			return Gate.NONE
		"-2":
			return Gate.FULL
	return Gate.LIST

# Rejections carry only the negative ID and optionally the lock duration.
func init_failed(raw:PackedByteArray):
	var row = Proto.decode("role_data",raw,[1])
	var code:int = row[1] if row!=null else 0
	var seconds:int = int(row[60]) if row!=null and row[60]!=null else 0
	var result := script_init_error(code,seconds)
	if bridge:
		var decided:Array = bridge.init_error(code,seconds)
		if Core.mode=="native":
			result = decided
		else:
			Core.check("init error",decided,result)
	match result[0]:
		Gate.LIMIT:
			reject("Số lượng tài khoản cho phép trên thiết bị đã đạt ngưỡng tối đa!")
		Gate.FULL:
			reject("Máy chủ hiện đã đầy, hãy chọn một máy chủ khác và tiến hành đăng nhập lại!")
		Gate.LOCKED:
			reject("Tài khoản đã bị khóa bởi Admin!")
		Gate.TEMPORARY:
			reject("Hệ thống phát hiện hành vi phi pháp của tài khoản. Tạm thời bị khóa trong %d phút."%result[1])
		Gate.WAIT:
			# This status returns without a dialog or a transition in the original.
			waiting = true
		Gate.INVALID:
			reject(INVALID)

static func script_init_error(code:int,seconds:int) -> Array:
	match code:
		-1: return [Gate.LIMIT,0]
		-2: return [Gate.FULL,0]
		-10: return [Gate.LOCKED,0]
		-20,-50,-80: return [Gate.TEMPORARY,int(float(seconds)/60.0)]
		-30,-60: return [Gate.NONE,0]
		-40: return [Gate.WAIT,0]
	return [Gate.INVALID,0]

const PLAY_TEXT := {
	Play.MISSING:"Không tìm thấy dữ liệu nhân vật. Hãy thử ấn OK và khởi động lại trò chơi.",
	Play.LOCKED:"Tài khoản đã bị khóa vĩnh viễn do vi phạm quy định của trò chơi.",
	Play.SUSPENDED:"Tài khoản tạm thời bị khóa. Hãy liên lạc với BQT để được hỗ trợ.",
	Play.SECOND_PASSWORD:"Mật khẩu cấp 2 chưa được kiểm chứng.",
	Play.INVALID:"Khởi tạo dữ liệu đăng nhập thất bại.",
}

# Entry rejected while reconnecting inside the game, handled by
# PlayZone_Network.cs instead of the pre-game handler. Returns
# [PlayError, fatal]; a fatal error carries its dialog text and title.
func play_failed(raw:PackedByteArray) -> Array:
	var row = Proto.decode("role_data",raw,[1])
	var result := script_play_error(row!=null,row[1] if row!=null else 0)
	if bridge:
		var decided:Array = bridge.play_error(row!=null,row[1] if row!=null else 0)
		if Core.mode=="native":
			result = decided
		else:
			Core.check("play error",decided,result)
	if result[1]:
		reject(PLAY_TEXT[result[0]])
	return result

static func script_play_error(decoded:bool,code:int) -> Array:
	var error := Play.NONE
	if not decoded:
		error = Play.MISSING
	elif code<0:
		error = {-10:Play.LOCKED,-70:Play.SUSPENDED,-30:Play.SECOND_PASSWORD,-40:Play.WAIT,-60:Play.RELOAD}.get(code,Play.INVALID)
	return [error,error not in [Play.NONE,Play.WAIT,Play.RELOAD]]
