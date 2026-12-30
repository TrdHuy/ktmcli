# Bàn chung của các phần trong module: dữ liệu khung hình này, và ba hàng đợi đi ra (lệnh, bảng, phiếu tải).
# Mỗi khung hình Simulation.step() gọi begin() rồi đưa lần lượt cho các phần; không phần nào giữ Frame.
extends RefCounted

const Order = preload("contract/order.gd")
const View = preload("contract/view.gd")
const Load = preload("contract/load.gd")
const Surface = preload("contract/surface.gd")
const Data = preload("../../libs/gamedata/src/module.gd")
const Bag = preload("bag_items.gd")

var field
var opened := false
# Chỉ xem bot. Người xem được giao điều khiển thì false, xem game_simulation.gd.
var watching := false
var surface := Surface.new()
# Mọi trường của Frame trải phẳng, khóa như bảng session() cũ mà field.gd và các hàm game đang nhận. Chỉ gán tham
# chiếu, không chép bảng nào.
var session := {"phase":"guest"}
# Chỉ số của bot đang xem (#237).
var bot_attributes := {}
# Phase đã xử lý ở khung trước.
var phase := ""
var server_ms := 0
# Thiết lập tự đánh, và phần của nhân vật mà nhiều bảng cùng cần.
var options := {}
var context := {}
# Cảnh map chưa đủ hình, màn vẫn bị che.
var entering := false

var intents := []
var orders:Array[Order] = []
var views:Array[View] = []
var loads:Array[Load] = []
# Bảng game vừa mở hoặc đóng mà Surface chưa kịp biết.
var changed := {}

# [tên trường, tên phần của Frame] của mọi trường.
static var layout := []

static func fields() -> Array:
	if layout.is_empty():
		var frame := Data.Frame.new()
		for part in ["link","hero","world","events","replies"]:
			for property in frame.get(part).get_property_list():
				if property.usage&PROPERTY_USAGE_SCRIPT_VARIABLE:
					layout.append([property.name,part])
	return layout

func read(frame:Data.Frame):
	var parts := {"link":frame.link,"hero":frame.hero,"world":frame.world,"events":frame.events,"replies":frame.replies}
	for pair in fields():
		session[pair[0]] = parts[pair[1]].get(pair[0])
	session.phase = frame.phase
	bot_attributes = frame.watch.attributes

func playing() -> bool:
	return session.phase=="playing"

# Lệnh gửi server. Đang xem bot mà không giữ quyền điều khiển thì không có lệnh nào.
func order(op:String,data:Dictionary={}):
	if watching:
		return
	var next := Order.new()
	next.op = op
	next.data = data
	orders.append(next)

func take_orders() -> Array[Order]:
	var result := orders
	orders = []
	return result

# Cập nhật một bảng. Bảng đang đóng thì ui bỏ qua.
func view(panel:String,data:Dictionary):
	var next := View.new()
	next.panel = panel
	next.data = data
	views.append(next)

# Mở hoặc cập nhật một bảng.
func show(panel:String,data:Dictionary):
	changed[panel] = true
	view(panel,data)

func close(panel:String):
	changed[panel] = false
	view("close",{"panel":panel})

func notice(text:String):
	if text:
		view("notice",{"text":text})

func take_views() -> Array[View]:
	var result := views
	views = []
	changed.clear()
	return result

func showing(panel:String) -> bool:
	return changed.get(panel,surface.panels.has(panel))

func ask(kind:Load.Kind,request:Dictionary) -> Load:
	var next := Load.new()
	next.kind = kind
	next.request = request
	loads.append(next)
	return next

func take_loads() -> Array[Load]:
	var result := loads
	loads = []
	return result

# Bước đi còn chờ dáng quay thì chưa gửi, field gửi lại khi quay xong.
func move(packet:Dictionary):
	if not packet.get("held_for_pose",false):
		order("motion",packet)

# Kết quả tìm đường của nhiệm vụ: vẽ đường trong khung chat, lên ngựa nếu cần.
func quest_feedback(packet:Dictionary):
	if packet.has("quest_route"):
		view("quest_path",{"route":packet.quest_route})
	if packet.get("quest_mount",false):
		order("mount")

func item_context() -> Dictionary:
	var result := context.duplicate()
	result.sex = int(field.female)
	result.reserve = surface.reserve_gear
	result.factions = field.visuals.get("factions",{})
	result.fallback_icon = field.icons.get("Icon/EquipIcon1.unity3d/hoicham",[])
	return result

# Mọi ô trong túi kèm ảnh, tên và thao tác được phép.
func bag_cells() -> Dictionary:
	return Bag.decorate(field.bag(),field.items,item_context())

# Cách vẽ một món trang bị chưa thuộc về ai (phần thưởng, vòng quay). Món thường thì rỗng.
func gear_look(id:int) -> Dictionary:
	var item:Dictionary = field.items.get(str(id),{})
	if not item.get("IsEquip",false):
		return {}
	var score:Dictionary = field.rating.calculate(item,0,{})
	return {"tier":clampi((int(score.get("StarLevel",0))-11)/2,0,4),"blocked":not Bag.eligible(item,item_context())}
