extends RefCounted

const Friends = preload("res://infra/network/driver/friends.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
enum Notice { NONE, ADDED, MISSING, FULL, REMOVED, DECLINED, INVITED }

var bridge:RefCounted
var reference:Friends
var mode := ""
var announced := false
var sent := false
var pending := false
var received := false
var latest := {}
var indexed := {}

# Existing diagnostics inspect the two indexed collections between packets.
# Peeking must not consume either the pending update or the list-open flag.
var contacts:Dictionary:
	get: return reference.contacts if reference else by_id("contacts",1)
var requests:Dictionary:
	get: return reference.requests if reference else by_id("requests",2)

func _init():
	mode = str(ProjectSettings.get_setting("ktmcore/contacts","script"))
	if mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmContacts"):
			bridge = ClassDB.instantiate(&"KtmContacts") as RefCounted
		if not bridge:
			push_error("KTM_CONTACTS missing extension")
	if mode!="native" or not bridge:
		reference = Friends.new()

func clear():
	if bridge:
		bridge.clear()
	if reference:
		reference.clear()
	pending = false
	received = false
	latest = {}
	indexed.clear()

func request(intent:Dictionary,me:int) -> Array:
	if not bridge:
		return Friends.request(intent,me)
	var packet:Array = bridge.request(intent,me)
	if reference:
		var original := Friends.request(intent,me)
		if original!=packet:
			push_error("KTM_CONTACTS mismatch request")
		packet = original
	if not sent and not packet.is_empty():
		print("KTM_CONTACTS ",mode," REQUEST")
		sent = true
	return packet

func receive(code:int,body:PackedByteArray,me:int) -> String:
	if not bridge:
		return reference.receive(code,body,me)
	received = true
	var event := []
	var row
	match code:
		142:
			row = Proto.parse(PackedStringArray(["*friend_data"]),{1:[]},Proto.unwrap(body))
		143:
			row = Proto.decode("friend_data",Proto.unwrap(body),[1])
		144,145:
			event = bridge.notice(code,body.get_string_from_utf8(),me)
		146:
			row = Proto.decode("role_data_mini",Proto.unwrap(body),[2,3])
	if row!=null:
		event = bridge.receive(code,row)
	var message := describe(event,row)
	if reference:
		var original := reference.receive(code,body,me)
		if original!=message:
			push_error("KTM_CONTACTS mismatch notice "+str(code))
		return original
	return message

func describe(event:Array,row) -> String:
	if event.is_empty():
		return ""
	var title:String = Friends.TITLES[event[2]]
	match event[1]:
		Notice.ADDED:
			return "Thêm %s vào danh sách %s thành công!"%[row[3],title]
		Notice.MISSING:
			return "Người chơi không tồn tại!"
		Notice.FULL:
			return "Danh sách %s đã đầy!"%title
		Notice.REMOVED:
			return "Xóa quan hệ với %s!"%event[0]
		Notice.DECLINED:
			return "%s từ chối lời mời kết bạn của bạn."%event[0]
		Notice.INVITED:
			return "%s muốn kết hảo hữu với bạn!"%event[0]
	return ""

func refresh():
	if not received:
		return
	received = false
	var update:Dictionary = bridge.snapshot()
	if update.is_empty():
		return
	if pending and latest.open:
		update.open = true
	latest = update
	indexed.clear()
	pending = true

func by_id(key:String,tag:int) -> Dictionary:
	refresh()
	if not indexed.has(key):
		var result := {}
		for row in latest.get(key,[]):
			result[row[tag]] = row
		indexed[key] = result
	return indexed[key]

func snapshot() -> Dictionary:
	if not bridge:
		return reference.snapshot()
	refresh()
	var result := latest if pending else {}
	pending = false
	if reference:
		var original := reference.snapshot()
		if original!=result:
			push_error("KTM_CONTACTS mismatch snapshot")
		result = original
	if not announced and not result.is_empty():
		print("KTM_CONTACTS ",mode," SNAPSHOT")
		announced = true
	return result
