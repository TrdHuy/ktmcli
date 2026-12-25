extends RefCounted

# Tiêu chí xong của network, không cần server. Giao thức do scripts/test_core_*.gd và client/tests kiểm.
const Network = preload("../module.gd")
var door:Script = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

func run(root:Node):
	var gate:Network.Gateway = door.call("make")
	root.add_child(gate)
	check(gate.trace()==gate.trace() and gate.speech()==gate.speech(),"trace() và speech() trả cùng một đối tượng")
	check(gate.address().is_empty() or gate.address().ends_with("/"),"address() rỗng hoặc kết thúc bằng /")
	check(gate.phase()=="guest" and not gate.spectating(),"mới dựng thì ở phase guest")
	check(gate.snapshot().get("phase")=="guest","bảng trạng thái có phase")
	check(gate.pending_map()==0,"chưa vào game thì không chờ map")
	await gate.finish_region(true)
	check(gate.phase()=="guest","không chờ map thì finish_region() không làm gì")
	await gate.perform("select",{"index":0})
	check(gate.phase()=="guest","chọn nhân vật ở phase guest không làm gì")
	check(not gate.take_switch() and gate.take_login().is_empty() and gate.take_version_warning().is_empty(),"chưa có tin nào để lấy")
	check(gate.item_rolls([]).is_empty() and gate.item_rolls([{1:4,8:"hỏng"}]).is_empty(),"dữ liệu món hỏng thì bỏ qua")
	gate.speech().open(true)
	gate.speech().open(false)
	check((await gate.speech().receive("")).has("notice"),"mã thoại sai thì có câu báo, không gửi yêu cầu")
	var log := gate.trace()
	if not log.enabled():
		log.begin("startup")
		log.mark("manifest_check")
		check(log.journey()==0,"đo tắt thì không mở chặng nào")
	gate.queue_free()
	return problems
