extends RefCounted

# Pure state transitions for the inactive native store. No HTTP, platform
# purchases, receipt logging or client-side currency credits.
const Proto = preload("res://infra/network/driver/proto.gd")
const MAINTENANCE := "Hệ thống thanh toán đang bảo trì vui lòng quay lại sau"
var products := []
var catalog = null
var extensions := false
var loading := ""
var transaction := ""
var bridge := KtmOrders.new()
const STAGES := ["","Vui lòng đợi khởi tạo gói mua","Xác thực hóa đơn"]

func initialize(ids,platform:String) -> Array:
	return bridge.initialize(ids if ids else [],platform=="IOS")

func initialized(rows:Dictionary,has_extensions:bool):
	bridge.initialized(rows,has_extensions)
	catalog = rows
	extensions = has_extensions

func ready() -> bool:
	return bridge.ready()

func price(id:String) -> String:
	return bridge.price(id)

func failed():
	bridge.failed()
	loading = ""

func request(id:String,context:Dictionary) -> PackedByteArray:
	var message = bridge.request(id,context)
	var actual := Proto.encode("payment_request",message) if message!=null else PackedByteArray()
	loading = STAGES[bridge.stage()]
	return actual

func receipt(value:String,context:Dictionary) -> PackedByteArray:
	var actual := Proto.encode("recipe_verify",bridge.receipt(value,context))
	loading = STAGES[bridge.stage()]
	return actual

func response(bytes:PackedByteArray,verify:bool,network_ok:=true) -> Dictionary:
	var row = null
	if network_ok and not bytes.is_empty():
		row = Proto.decode("payment_verify_rep" if verify else "payment_request_rep",bytes)
	var message:Dictionary = bridge.response(verify,network_ok,network_ok and bytes.is_empty(),row)
	var actual := {}
	match message.type:
		1: actual = {"title":"Lỗi thanh toán","text":"Không thể kết nối với máy chủ"}
		2: actual = {"title":"Lỗi xác thực" if verify else "Lỗi đăng nhập","text":MAINTENANCE}
		3: actual = {"title":"Lỗi xác thực thanh toán" if verify else "Lỗi thanh toán","text":message.text}
		4: actual = {"product":message.product,"order":message.order}
		5: actual = {"title":"Mua gói thành công","text":message.text}
	loading = ""
	if message.type==4:
		transaction = message.order
	return actual
