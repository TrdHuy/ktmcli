extends RefCounted

var bridge := KtmRoles.new()

const Proto = preload("proto.gd")
const PERIOD := 120000
# Máy chủ dọn phiên đứng ở màn nhân vật quá 15 phút.
const STAY := 900000
const INVALID := "Không thể khởi tạo dữ liệu đăng nhập hệ thống."

var received := -1
var next_check := -1
var message := ""
var title := "Lỗi"
var waiting := false
var opened := -1
# Lỗi ở màn tạo nhân vật mà máy chủ vẫn giữ kết nối: báo xong thì ở lại màn đó.
var village_error := ""
var village_title := "Lỗi"

func start(now:int):
	bridge.start(now)
	opened = now
	received = now
	next_check = now+PERIOD

func acknowledge(now:int):
	bridge.acknowledge(now)
	if next_check>=0:
		received = now

func check(now:int) -> String:
	var action:String = ["","ping","close"][bridge.check(now)]
	if action!="":
		next_check = now+PERIOD
	return action

# Nhịp tim không có trả lời là rớt mạng, không phải đứng lâu.
func overstayed(now:int) -> bool:
	return now-opened>=STAY and now-received<=PERIOD+1000

func reject(text:String,heading:="Lỗi"):
	message = text
	title = heading

func keep(text:String,heading:="Lỗi"):
	village_error = text
	village_title = heading

# Ordinals of ktmcore GateError and PlayError.
enum Gate { NONE, FULL, LIST, LIMIT, LOCKED, TEMPORARY, WAIT, INVALID }
enum Play { NONE, MISSING, LOCKED, SUSPENDED, SECOND_PASSWORD, WAIT, RELOAD, INVALID }

func list_failed(reply:String):
	match bridge.list_error(reply):
		Gate.FULL:
			reject("Máy chủ hiện tại đã đầy, không thể thao tác được. Hãy chọn một máy chủ khác.","Thông báo")
		Gate.LIST:
			reject("Không thể tải danh sách nhân vật.","Lỗi thao tác")

# Rejections carry only the negative ID and optionally the lock duration.
func init_failed(raw:PackedByteArray):
	var row = Proto.decode("role_data",raw,[1])
	var code:int = row[1] if row!=null else 0
	var seconds:int = int(row[60]) if row!=null and row[60]!=null else 0
	var result:Array = bridge.init_error(code,seconds)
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
	var result:Array = bridge.play_error(row!=null,row[1] if row!=null else 0)
	if result[1]:
		reject(PLAY_TEXT[result[0]])
	return result
