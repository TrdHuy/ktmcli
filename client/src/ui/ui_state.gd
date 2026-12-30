# Phần chung của ba cửa: view.gd, khung hình đang vẽ và dữ liệu đã nhận ở Screen.open().
extends RefCounted

const Data = preload("../../libs/gamedata/src/module.gd")
const ELEMENTS := ["Metal","Wood","Water","Fire","Earth"]
# Bảng chặn cảnh, ngoài các bảng trong nodes().
const BLOCKING := ["bonus","level_up","enhance","signet","warehouse","submission","crystals","crafting","profile","book",
	"shells","rounds","draw","prayer","trade","stall","shop","skills","hotkeys","tokens","guild","mail","bag","local_map",
	"confirm","auto_panel","settings","agenda","item","inspection","team"]

var view = preload("view.gd").new()
# infra dùng lại Frame, nên chỉ đọc trong khung vừa nhận.
var frame := Data.Frame.new()
var opened := false
# Chế độ khán giả (#237).
# Mở bằng kênh xem bot, và lúc này chỉ xem. Được giao điều khiển thì watching là false (KiemTheMobile#295).
var spectator := false
var watching := false
var size := Vector2.ZERO
var margin := 0.0
# Cài đặt nhớ trên máy (KiemTheMobile#416). buzz là số mili giây cần rung trong khung này.
var vibration := true
var calm := false
var buzz := 0

var textures := {}
var icons := {}
var skill_icons := {}
var items := {}
var symbols := {}
var tables := {}
var visuals := {}
var elements := {}
var map_id := 0
var target_role := 0
# false: túi đồ từ chối dùng, mặc, vứt.
var can_act := true
# Tăng mỗi lần đổi phase; bảng của lần chơi trước không còn giá trị.
var visit := 0
# Người chơi vừa bấm "Kết nối lại".
var reconnecting := false
# Món đang chờ game trả chi tiết: mở từ hộp thoại NPC, hay từ bảng nhập đồ.
var inspected := {"npc":false,"submission":false}
# Vừa bấm "Đặt lên" từ chi tiết món, chưa biết game có nhận không.
var putting := false

func open(assets:Data.Assets):
	textures = assets.textures.duplicate()
	textures.erase("config_back")
	icons = assets.icons
	skill_icons = assets.effects.get("icons",{})
	items = assets.items
	symbols = assets.symbols
	tables = assets.tables
	visuals = assets.visuals
	elements = read_elements(visuals.get("elements",{}))
	opened = true

# Tên và ba cỡ ảnh của ngũ hành, khóa 1 đến 5 như server gửi.
static func read_elements(table:Dictionary) -> Dictionary:
	var result := {}
	for index in ELEMENTS.size():
		var row:Dictionary = table.get(ELEMENTS[index],{})
		if row:
			result[index+1] = {"type":index+1,"name":row.Name,"icons":[row.SmallImage,row.NormalImage,row.BigImage]}
	return result

# Mã danh hiệu đang đeo của một người chơi trong cảnh, -1 là không có.
func title_code(id:int) -> int:
	for group in [frame.world.nearby,frame.world.bot_headers]:
		if group.has(id):
			return int(group[id].get(64,-1))
	return int(frame.hero.chosen)

func playing() -> bool:
	return frame.phase=="playing"

func factions() -> Dictionary:
	return visuals.get("factions",{})

func portraits() -> Dictionary:
	return visuals.get("portraits",{})

func now() -> int:
	return Time.get_ticks_msec()

var known := {}

# Tên bảng trong PanelView.PANELS -> Control cho biết bảng đang mở. Các Control này sống cùng view.gd.
func nodes() -> Dictionary:
	if known.is_empty():
		known = collect_nodes()
	return known

func collect_nodes() -> Dictionary:
	return {"confirm":view.message_box,"bag":view.bag,"item":view.item_details,"warehouse":view.warehouse,
		"submission":view.submission,"shop":view.shop,"tokens":view.tokens.panel,"stall":view.stalls,"trade":view.trade,
		"level_up":view.level_up,"enhance":view.enhance,"signet":view.signet,"crystals":view.crystals,
		"crafting":view.crafting.panel,"profile":view.profile.panel,"skills":view.skill_tree.panel,"hotkeys":view.hotkeys,
		"auto_panel":view.auto_panel.panel,"settings":view.settings.panel,"dialogue":view.dialogue,"book":view.book.panel,
		"agenda":view.agenda.panel,"mail":view.mail.panel,"nearby":view.nearby.panel,"inspection":view.inspection,
		"team":view.team.panel,"guild":view.guild.panel,"local_map":view.local_map,"world_map":view.local_map.world_map,
		"shells":view.shells.panel,"draw":view.draw_panel,"rounds":view.rounds,"prayer":view.prayer.panel,
		"bonus":view.resource_bonus.box}

# true khi chạm được vào cảnh. Hộp thoại NPC không nằm trong danh sách vì tự nó giữ phần chạm của mình.
func click_ready() -> bool:
	if not opened or watching or view.admin_visible() or view.cover.visible or not view.in_scene:
		return false
	for node in [view.quick_items.picker,view.board.chart,view.welfare.panel,view.family.panel,view.friends.panel,
			view.client_dialog,view.offline,view.challenge,view.revival,view.pin_box,view.chat.panel,view.people.panel,
			view.team.dialog]:
		if node.visible:
			return false
	if view.access.covering():
		return false
	var open := nodes()
	return not BLOCKING.any(func(key): return open[key].visible)
