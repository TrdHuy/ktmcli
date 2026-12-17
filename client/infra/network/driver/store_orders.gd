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
const Core = preload("res://infra/network/driver/core_mode.gd")
var bridge := Core.create("orders",&"KtmOrders")
const STAGES := ["","Vui lòng đợi khởi tạo gói mua","Xác thực hóa đơn"]

func native() -> bool:
	return bridge!=null and Core.mode("orders")=="native"

# Compare one call in both implementations, including the loading text.
func compare(part:String,actual,expected):
	Core.check("orders",part,[actual,STAGES[bridge.stage()]],[expected,loading])

func initialize(ids,platform:String) -> Array:
	if not bridge:
		return script_initialize(ids,platform)
	var actual:Array = bridge.initialize(ids if ids else [],platform=="IOS")
	if native():
		return actual
	var expected := script_initialize(ids,platform)
	compare("initialize",actual,expected)
	return expected

func script_initialize(ids,platform:String) -> Array:
	if platform=="IOS" or not ids or catalog!=null:
		return []
	products.append_array(ids)
	return products.duplicate()

func initialized(rows:Dictionary,has_extensions:bool):
	if bridge:
		bridge.initialized(rows,has_extensions)
	catalog = rows
	extensions = has_extensions

func ready() -> bool:
	if native():
		return bridge.ready()
	var original:bool = catalog!=null and extensions
	if bridge:
		Core.check("orders","ready",bridge.ready(),original)
	return original

func price(id:String) -> String:
	if native():
		return bridge.price(id)
	var original:String = catalog.get(id,{}).get("price","") if catalog!=null else ""
	if bridge:
		Core.check("orders","price",bridge.price(id),original)
	return original

func failed():
	if bridge:
		bridge.failed()
	loading = ""

func request(id:String,context:Dictionary) -> PackedByteArray:
	if not bridge:
		return script_request(id,context)
	var message = bridge.request(id,context)
	var actual := Proto.encode("payment_request",message) if message!=null else PackedByteArray()
	if native():
		loading = STAGES[bridge.stage()]
		return actual
	var expected := script_request(id,context)
	compare("request",actual,expected)
	return expected

func script_request(id:String,context:Dictionary) -> PackedByteArray:
	if not (catalog!=null and extensions) or not catalog.get(id,{}).get("available",false) or context.platform=="IOS":
		loading = ""
		return []
	loading = "Vui lòng đợi khởi tạo gói mua"
	return Proto.encode("payment_request",{
		1:context.role,2:context.token,3:catalog[id].get("transaction"),4:id,
		5:context.server,6:context.device,7:context.platform})

func receipt(value:String,context:Dictionary) -> PackedByteArray:
	if not bridge:
		return script_receipt(value,context)
	var actual := Proto.encode("recipe_verify",bridge.receipt(value,context))
	if native():
		loading = STAGES[bridge.stage()]
		return actual
	var expected := script_receipt(value,context)
	compare("receipt",actual,expected)
	return expected

func script_receipt(value:String,context:Dictionary) -> PackedByteArray:
	loading = "Xác thực hóa đơn"
	return Proto.encode("recipe_verify",{1:context.role,2:context.token,
		3:transaction,4:value,5:context.zone})

func response(bytes:PackedByteArray,verify:bool,network_ok:=true) -> Dictionary:
	if not bridge:
		return script_response(bytes,verify,network_ok)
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
	if native():
		loading = ""
		if message.type==4:
			transaction = message.order
		return actual
	var expected := script_response(bytes,verify,network_ok)
	compare("response",actual,expected)
	return expected

func script_response(bytes:PackedByteArray,verify:bool,network_ok:=true) -> Dictionary:
	loading = ""
	if not network_ok:
		return {} if verify else {"title":"Lỗi thanh toán","text":"Không thể kết nối với máy chủ"}
	if bytes.is_empty():
		return {"title":"Lỗi xác thực" if verify else "Lỗi đăng nhập","text":MAINTENANCE}
	var row = Proto.decode("payment_verify_rep" if verify else "payment_request_rep",bytes)
	if row==null or row[1]>0:
		return {}
	if row[1]<0:
		return {"title":"Lỗi xác thực thanh toán" if verify else "Lỗi thanh toán","text":row[2]}
	if verify:
		return {"title":"Mua gói thành công","text":row[2]}
	if not row[3] or not row[4]:
		return {}
	transaction = row[4]
	return {"product":row[3],"order":transaction}
