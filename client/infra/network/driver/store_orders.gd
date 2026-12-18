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

func initialize(ids,platform:String) -> Array:
	if platform=="IOS" or not ids or catalog!=null:
		return []
	products.append_array(ids)
	return products.duplicate()

func initialized(rows:Dictionary,has_extensions:bool):
	catalog = rows
	extensions = has_extensions

func ready() -> bool:
	return catalog!=null and extensions

func price(id:String) -> String:
	return catalog.get(id,{}).get("price","") if catalog!=null else ""

func failed():
	loading = ""

func request(id:String,context:Dictionary) -> PackedByteArray:
	if not ready() or not catalog.get(id,{}).get("available",false) or context.platform=="IOS":
		failed()
		return []
	loading = "Vui lòng đợi khởi tạo gói mua"
	return Proto.encode("payment_request",{
		1:context.role,2:context.token,3:catalog[id].get("transaction"),4:id,
		5:context.server,6:context.device,7:context.platform})

func receipt(value:String,context:Dictionary) -> PackedByteArray:
	loading = "Xác thực hóa đơn"
	return Proto.encode("recipe_verify",{1:context.role,2:context.token,
		3:transaction,4:value,5:context.zone})

func response(bytes:PackedByteArray,verify:bool,network_ok:=true) -> Dictionary:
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
