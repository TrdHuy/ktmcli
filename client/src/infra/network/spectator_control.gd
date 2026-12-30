# Điều khiển bot đang xem (KiemTheMobile#295): giữ trạng thái quyền theo bản ghi loại 4 và quyết định gói nào được đi.
# Giao thức nằm ở ktmbot src/viewer/AGENTS.md. Không ghi vé ra log.
extends RefCounted

const Grip = preload("../../../libs/gamedata/src/module.gd").Watch.Grip
const REFUSED := ["taken","busy","stopping","not_in_game","quarantined","invalid_ticket","disabled"]
# Worker bỏ im lặng các gói này, hoặc chỉ dùng lúc đăng nhập.
const NEVER := [23,105,106,124,675,688,14000]
const MAX_PACKET := 16384
const TICKET_LIMIT := 512
const NOTE_MS := 6000
# Bị thu quyền thì người chơi có thể đang không nhìn màn hình: giữ câu báo tới lần xin sau.
const TAKEN_BACK := ["idle","link_lost","stopped","session_ended"]
# Server trả lời 123 chậm hơn mức này thì thôi giữ gói; worker vẫn tự bỏ gói gửi lúc đang chuyển bản đồ.
const MOVE_WAIT_MS := 15000
# Khi chưa có bản ghi trạng thái nào thì chờ nối lại chừng này (link_grace_ms mặc định của worker).
const GRACE_MS := 30000
const LOST := "Mất kết nối, đang nối lại để điều khiển tiếp…"

# Trang có nút xin quyền. Không có thì client không gửi byte nào, như chế độ xem trước đây.
var offered := false
# Đã nhận loại 4 trên phiên xem này. Chưa có thì trang hoặc worker là bản cũ, không hiện nút.
var known := false
var state := ""
var mine := false
# Đã gửi TAKE, chưa có câu trả lời.
var asked := false
# Đã bấm trả hoặc hủy, chưa thấy bản ghi hết lượt. Từ lúc này không gói nào đi nữa.
var leaving := false
var grace_ms := GRACE_MS
var note := ""
var note_until := 0
# Vé chờ kết nối mới mở để gửi ngay sau HELLO.
var ticket := ""
var greeted := false
# Lúc mất kết nối khi đang giữ quyền, -1 khi không.
var lost_ms := -1
var moving_until := 0

func grip() -> int:
	if lost_ms>=0:
		return Grip.RETURNING if leaving else Grip.ASKING
	if not known:
		return Grip.NONE
	if leaving:
		return Grip.RETURNING
	if mine and state=="human":
		return Grip.MINE
	if asked or mine and state=="yielding":
		return Grip.ASKING
	match state:
		"bot": return Grip.BOT
		"returning": return Grip.RETURNING
	return Grip.OTHER

func driving() -> bool:
	return grip()==Grip.MINE

func say(text:String,now:int):
	if text:
		note = text
		note_until = now+NOTE_MS

func current_note(now:int) -> String:
	if lost_ms>=0 and not leaving:
		return LOST
	if note and now>=note_until:
		note = ""
	return note

# Một bản ghi loại 4. Trường lạ và mã lạ thì bỏ qua, chỉ hiện text.
func receive(content:PackedByteArray,now:int) -> Dictionary:
	var data = JSON.parse_string(content.get_string_from_utf8())
	if not data is Dictionary:
		return {}
	say(str(data.get("text","")),now)
	if note and data.get("code") in TAKEN_BACK:
		note_until = now+86400000
	if data.get("event")!="state" or not data.get("state") is String:
		return {}
	known = true
	state = data.state
	mine = data.get("mine",false)==true
	if data.get("link_grace_ms") is float and data.link_grace_ms>0:
		grace_ms = int(data.link_grace_ms)
	if mine or str(data.get("code","")) in REFUSED:
		asked = false
		lost_ms = -1
	if leaving and not mine and not asked:
		leaving = false
	return data

static func valid_ticket(value) -> bool:
	if not value is String or value.is_empty() or value.length()>TICKET_LIMIT:
		return false
	for ch in value:
		if ch.unicode_at(0)<=32 or ch.unicode_at(0)>126:
			return false
	return true

# Gửi HELLO ngay khi kết nối mở, và vé nếu đang nối lại. Bấm trả trong lúc nối lại thì nhận rồi trả luôn.
func greet(link):
	if greeted or not offered:
		return
	greeted = true
	link.post(link.Out.HELLO)
	if ticket:
		take(link,ticket)
		if leaving:
			link.post(link.Out.RETURN)

func take(link,value:String):
	ticket = ""
	note = ""
	asked = true
	link.post(link.Out.TAKE,value.to_ascii_buffer())

func give_back(link):
	leaving = true
	moving_until = 0
	if lost_ms<0:
		link.post(link.Out.RETURN)

# Kết nối đóng mà quyền còn là của mình, hoặc đang nối lại dở: giữ phiên để nối lại trong hạn.
func lose(now:int) -> bool:
	if lost_ms<0:
		if leaving or not (mine and state=="human"):
			return false
		lost_ms = now
	greeted = false
	moving_until = 0
	return now-lost_ms<grace_ms

func moving(now:int) -> bool:
	return now<moving_until

# Bản ghi PACKET từ command và body chưa đóng gói. Trả false khi gói không được đi.
func post(link,packet:PackedByteArray,now:int) -> bool:
	if not driving() or packet.size()<2 or packet.size()>MAX_PACKET:
		return false
	var command := packet.decode_u16(0)
	if command in NEVER or moving(now) and command!=123:
		return false
	if command==123:
		moving_until = now+MOVE_WAIT_MS
	return link.post(link.Out.PACKET,packet)
