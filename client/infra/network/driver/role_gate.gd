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

func list_failed(reply:String):
	match reply.get_slice(":",0):
		"-1","":
			return
		"-2":
			reject("Máy chủ hiện tại đã đầy, không thể thao tác được. Hãy chọn một máy chủ khác.","Thông báo")
		_:
			reject("Không thể tải danh sách nhân vật.","Lỗi thao tác")

func init_failed(raw:PackedByteArray):
	# Rejections carry only the negative ID and optionally the lock duration.
	var row = Proto.decode("role_data",raw,[1])
	var code:int = row[1] if row!=null else 0
	match code:
		-1:
			reject("Số lượng tài khoản cho phép trên thiết bị đã đạt ngưỡng tối đa!")
		-2:
			reject("Máy chủ hiện đã đầy, hãy chọn một máy chủ khác và tiến hành đăng nhập lại!")
		-10:
			reject("Tài khoản đã bị khóa bởi Admin!")
		-20,-50,-80:
			var minutes := int(float(row[60])/60.0)
			reject("Hệ thống phát hiện hành vi phi pháp của tài khoản. Tạm thời bị khóa trong %d phút."%minutes)
		-30,-60:
			return
		-40:
			# This status returns without a dialog or a transition in the original.
			waiting = true
		_:
			reject(INVALID)
