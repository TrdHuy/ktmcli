extends RefCounted
# Ô vật phẩm trong bảng dựng từ prefab: cỡ và nền lấy từ mẫu UIItemBox, hình và số do item_box.gd vẽ.
const ItemBox = preload("item_box.gd")

static func make(window,template:String) -> ItemBox:
	var spec:Dictionary = window.specs[template]
	var cell := ItemBox.new()
	var extent := Vector2(spec.rect[2],spec.rect[3])
	cell.ready.connect(func(): cell.custom_minimum_size = extent)      # item_box.gd tự đặt cỡ mặc định khi vào cây
	var back:StyleBox = window.box(spec.image.get("sprite",""))
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		cell.add_theme_stylebox_override(state,back if back else StyleBoxEmpty.new())
	cell.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	if window.face:
		cell.add_theme_font_override("font",window.face)
	if window.kit:
		window.kit.cell(cell)
	return cell
