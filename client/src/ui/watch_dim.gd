# Đang xem bot: các nút làm thay đổi nhân vật, hoặc phải hỏi server mới có gì để xem, thì mờ đi và không nhận bấm.
# Được giao điều khiển thì trả lại như cũ (KiemTheMobile#295). Luật chặn thật nằm ở flow; file này chỉ là phần nhìn.
extends RefCounted

const FAINT := 0.4
# Hoạt động mở từ dữ liệu có sẵn, các nút khác của hàng trên đều hỏi server.
const LOCAL_FUNCTION := "agenda"

var view
# Nút đang mờ -> [độ đục, cách nhận bấm] trước đó.
var kept := {}

func _init(target):
	view = target

# Gọi mỗi khung hình: ô kỹ năng và nút của bộ hình mới được dựng lại lúc đang mở bảng.
func apply(viewing:bool):
	if not viewing:
		restore()
		return
	for node in controls():
		if not is_instance_valid(node) or kept.has(node):
			continue
		kept[node] = [node.modulate.a,node.mouse_filter if node is Control else 0]
		node.modulate.a = FAINT
		if node is Control:
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE

func restore():
	for node in kept:
		if is_instance_valid(node):
			node.modulate.a = kept[node][0]
			if node is Control:
				node.mouse_filter = kept[node][1]
	kept.clear()

func dimmed(node:Node) -> bool:
	return kept.has(node)

func controls() -> Array:
	var bottom = view.bottom
	var profile = view.profile
	var result := [view.hud.skill_bar,view.quick_items.bar,view.auto_panel.launch,view.mount,bottom.jump,bottom.setup,bottom.sit,bottom.lock_move,
		bottom.quick.friends,bottom.quick.guild,view.crafting.launch,view.guild.launch,view.family.launch,view.friends.launch,
		view.mail.launch,view.team.launcher,profile.mode]
	if view.hud.pad:
		result.append(view.hud.pad)
	for i in view.top_functions.buttons.size():
		if view.top_functions.ACTIONS[i]!=LOCAL_FUNCTION:
			result.append(view.top_functions.buttons[i])
	# Túi đồ, Nhân vật, Kỹ năng
	result.append_array([view.bag.sell,view.bag.sort_button,view.bag.deposits[1],view.bag.deposits[2],profile.swap,profile.face,
		profile.tabs.repair,profile.titles.apply,view.skill_tree.apply,view.skill_tree.keys])
	if profile.window:
		for path in [profile.window.CHANGE,profile.window.FACE,profile.window.CONFIRM]:
			result.append(profile.window.press(path))
	var points = profile.allocation
	result.append_array([points.accept,points.reset])
	for row in points.rows:
		result.append_array([row[1],row[2]])
	if points.window:
		for path in points.window.LESS+points.window.MORE+[points.window.ACCEPT,points.window.RESET]:
			result.append(points.window.press(path))
	for cell in view.skill_tree.cells:
		result.append_array([cell.more,cell.less])
	# Lưu thiết lập là gửi lên server.
	result.append(view.settings.save)
	return result.filter(func(node): return is_instance_valid(node))
