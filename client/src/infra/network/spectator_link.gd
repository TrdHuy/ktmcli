extends "link.gd"

# Chế độ khán giả. Trang host cấp route ws:// hoặc wss:// và vé xem. Mỗi bản
# ghi là [u8 loại][u32 LE độ dài][nội dung]. write() của link game luôn trả lỗi
# trước khi chạm socket; chỉ post() gửi được, và chỉ spectator_control.gd gọi nó.
# Vé chỉ nằm trong bộ nhớ, không vào URL hay log.
const PROTOCOL := "ktm-watch"
enum Record { SERVER, BOT, LIVE, END, CONTROL }
# Bản ghi gửi đi (KiemTheMobile#295).
enum Out { HELLO = 16, TAKE, PACKET, RETURN }
# Khung game dài tối đa 4+131071 byte. Lý do kết thúc là một dòng ngắn.
const FRAME_LIMIT := 131075
const REASON_LIMIT := 512
const CONTROL_LIMIT := 1024
# Byte chưa xử lý, kể cả lúc client đang tải bản đồ. Ảnh chụp của hub tối đa
# 4 MiB cộng 1 MiB hàng đợi mỗi người xem.
const LIMIT := 8388608
# Dashboard chuyển tiếp từng đoạn TCP tới 64 KiB. Cả ảnh chụp có thể tới giữa
# hai lần poll, nên bộ đệm nhận phải chứa được trọn nó.
const INBOUND_BYTES := 16777216
const INBOUND_PACKETS := 524288
var channel = WebSocketPeer.new()
var endpoint := ""
var records:Array = []
# Đọc theo chỉ số: pop_front trên hàng đợi trăm nghìn bản ghi tốn O(n) mỗi lần.
var head := 0
var queued_bytes := 0
var pending := PackedByteArray()
var live := false
var refused := 0
# Time of the last message, to notice a quiet gap while the bot enters again.
var received_ms := -1
# Khi nào bản ghi vừa lấy tới máy này. Bản ghi có thể chờ lâu lúc đang tải bản đồ.
var taken_ms := 0
# Byte của riêng kênh xem này, cho tiến độ nạp ảnh chụp.
var received_bytes := 0
# Chẩn đoán khi kênh đóng (#240): số bản tin WebSocket và bản ghi đã nhận,
# lúc bắt đầu nối, lúc đóng và mã/lý do đóng do phía bên kia gửi. Mã -1 nghĩa
# là không nhận được khung đóng (trình duyệt tự đóng hoặc mạng đứt).
var messages := 0
var record_count := 0
var opened_ms := -1
var closed_ms := -1
var close_code := -1
var close_reason := ""

static func valid_route(route) -> bool:
	if not route is String or route.length()>2048:
		return false
	var scheme := ""
	for candidate in ["ws://","wss://"]:
		if route.begins_with(candidate):
			scheme = candidate
	if scheme.is_empty():
		return false
	var authority:String = route.substr(scheme.length()).get_slice("/",0)
	if authority.is_empty() or "@" in authority or "?" in authority:
		return false
	for ch in route:
		if ch.unicode_at(0)<=32 or ch.unicode_at(0)>126 or ch in ["#","\\"]:
			return false
	return true

# Mỗi giá trị giao thức con phải là token HTTP. Vé rỗng nghĩa là không có vé.
static func valid_ticket(ticket) -> bool:
	if ticket==null:
		return true
	if not ticket is String or ticket.length()>512:
		return false
	for ch in ticket:
		if not (ch>="a" and ch<="z" or ch>="A" and ch<="Z" or ch>="0" and ch<="9" or ch in ["-",".","_","~"]):
			return false
	return true

func configure(route,ticket) -> bool:
	if state!=State.NEW or not endpoint.is_empty() or not valid_route(route) or not valid_ticket(ticket):
		return false
	endpoint = route
	channel.supported_protocols = PackedStringArray([PROTOCOL,ticket] if ticket else [PROTOCOL])
	return true

func open(_port:int,now:int,_host:="") -> bool:
	if state!=State.NEW or endpoint.is_empty():
		return false
	remote = "watch"
	state = State.OPENING
	opened_ms = Time.get_ticks_msec()
	deadline = now+FIRST_BYTE_MS
	channel.inbound_buffer_size = INBOUND_BYTES
	channel.max_queued_packets = INBOUND_PACKETS
	if channel.connect_to_url(endpoint)!=OK:
		close("connect")
		return false
	return true

# Đọc hết các bản tin đã tới. Bản ghi có thể nằm gọn trong một bản tin hoặc
# trải qua nhiều bản tin; phần dư chờ bản tin sau.
func poll(now:int) -> bool:
	if state not in [State.OPENING,State.OPEN]:
		return false
	channel.poll()
	var status:int = channel.get_ready_state()
	if status==WebSocketPeer.STATE_OPEN:
		state = State.OPEN
	for i in channel.get_available_packet_count():
		var packet:PackedByteArray = channel.get_packet()
		received_ms = now
		messages += 1
		if channel.get_packet_error()!=OK or channel.was_string_packet():
			close("receive")
			return false
		if not receive(packet):
			return false
	if status>=WebSocketPeer.STATE_CLOSING:
		close_code = channel.get_close_code()
		close_reason = channel.get_close_reason()
		close("connect" if state==State.OPENING else "eof")
		return false
	# Không có byte nào trong hạn chờ: khác với bị từ chối kết nối.
	if deadline>=0 and now>=deadline:
		close("timeout")
		return false
	return true

func receive(packet:PackedByteArray) -> bool:
	if packet.is_empty():
		return true
	deadline = -1
	total_received += packet.size()
	received_bytes += packet.size()
	pending.append_array(packet)
	var offset := 0
	while pending.size()-offset>=5:
		var kind:int = pending[offset]
		var size:int = pending.decode_u32(offset+1)
		var most:int = {Record.END:REASON_LIMIT,Record.CONTROL:CONTROL_LIMIT}.get(kind,FRAME_LIMIT)
		if kind>Record.CONTROL or size>most or (kind<=Record.BOT and size<6):
			close("receive")
			return false
		if pending.size()-offset<5+size:
			break
		var content := pending.slice(offset+5,offset+5+size)
		offset += 5+size
		# The live marker keeps its place between the frames around it.
		live = live or kind==Record.LIVE
		records.append([kind,content,Time.get_ticks_msec()])
		record_count += 1
		queued_bytes += content.size()
		if queued_bytes>LIMIT:
			close("full")
			return false
	pending = pending.slice(offset)
	return true

func backlog() -> int:
	return records.size()-head

func take_record() -> Array:
	if head>=records.size():
		return []
	var record:Array = records[head]
	records[head] = null
	head += 1
	if head==records.size():
		records.clear()
		head = 0
	elif head>=4096 and head*2>=records.size():
		records = records.slice(head)
		head = 0
	queued_bytes -= record[1].size()
	taken_ms = record[2]
	return record.slice(0,2)

func draining() -> bool:
	return false

func read() -> PackedByteArray:
	return PackedByteArray()

func write(_bytes:PackedByteArray) -> Error:
	refused += 1
	return ERR_UNAUTHORIZED

# Một bản ghi trong đúng một message nhị phân.
func post(kind:Out,content:=PackedByteArray()) -> bool:
	if state!=State.OPEN:
		return false
	var packet := PackedByteArray([kind,0,0,0,0])
	packet.encode_u32(1,content.size())
	packet.append_array(content)
	if channel.put_packet(packet)!=OK:
		return false
	total_sent += packet.size()
	return true

# Bản ghi đã nhận vẫn được xử lý sau khi đóng từ xa. Chủ link bỏ chúng bằng
# discard() khi tự dừng xem.
func close(cause:="closed"):
	if state==State.CLOSED:
		return
	state = State.CLOSED
	reason = cause
	closed_ms = Time.get_ticks_msec()
	deadline = -1
	pending = PackedByteArray()
	channel.close(1000)

func discard():
	close()
	records.clear()
	head = 0
	queued_bytes = 0

func connected_ms() -> int:
	if opened_ms<0:
		return -1
	return (closed_ms if closed_ms>=0 else Time.get_ticks_msec())-opened_ms

# Một dòng cho console trình duyệt, sau tiền tố WATCH_END. Không chứa vé.
func diagnosis() -> String:
	return "reason=%s code=%d ws_reason=%s bytes=%d messages=%d records=%d connected_ms=%d"%[
		reason if reason else "open",close_code,JSON.stringify(close_reason),received_bytes,messages,
		record_count,connected_ms()]

# Cùng thông tin cho hộp "Kết thúc xem", để phân biệt lỗi dữ liệu với mất mạng.
func diagnosis_text() -> String:
	var code := "không nhận được khung đóng" if close_code<0 else str(close_code)
	if not close_reason.is_empty():
		code += " (%s)"%close_reason.substr(0,80).strip_escapes()
	var seconds := "?" if connected_ms()<0 else "%.1f giây"%(connected_ms()/1000.0)
	return "Lý do: %s\nMã đóng WebSocket: %s\nĐã nhận %d byte, %d khung, %d bản ghi\nThời gian kết nối: %s"%[
		reason if reason else "open",code,received_bytes,messages,record_count,seconds]

# Lý do hiển thị trên màn hình khi hết xem, luôn bằng tiếng Việt.
static func end_text(cause:String,message:="") -> String:
	if not message.is_empty():
		var lower := message.to_lower()
		if "chậm" in lower or "slow" in lower:
			return "Kết nối xem bị chậm"
		if "mất kết nối" in lower or "disconnect" in lower:
			return "Bot mất kết nối"
		if "không online" in lower or "offline" in lower:
			return "Bot không online"
		if "dừng" in lower or "stop" in lower:
			return "Bot đã dừng"
		var clean := ""
		for ch in message.substr(0,120):
			clean += ch if ch.unicode_at(0)>=32 else " "
		return "Kết thúc xem: "+clean.strip_edges()
	match cause:
		"connect":
			return "Không kết nối được kênh xem"
		"timeout":
			return "Kênh xem không phản hồi"
		"receive":
			return "Dữ liệu kênh xem bị lỗi"
		"full":
			return "Kết nối xem bị chậm"
	return "Mất kết nối kênh xem"
