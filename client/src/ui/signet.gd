extends "upgrade_list.gd"

var effect := TextureRect.new()
var elapsed := -1.0
var frames := []
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const Kit = preload("kit.gd")
const ART := Kit.RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/duong_ke","chung/nut_dong","chung/nut_chinh",
	"chung/nut_khoa","chung/o_tron","chung/o_tron_co","chung/dong","chung/bac","chung/khoa"]
var kit = null

func item_operation() -> String:
	return "signet_item" if is_signet() else "enhance_item"

func is_signet() -> bool:
	return true

func _ready():
	hide()
	add_child(board)
	board.size = Vector2(1588,1080)
	board.scale = Vector2.ONE*2/3
	size = board.size*board.scale
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(backdrop,794,540,1588,1080)
	var seal := is_signet()
	var group := ButtonGroup.new()
	for i in 2:
		var tab := CheckBox.new()
		tab.text = ["Cường hóa ngũ hành tương khắc","Nhược hóa ngũ hành tương khắc"][i] if seal else ["Dùng bạc khóa","Dùng bạc thường"][i]
		tab.button_group = group
		tab.add_theme_font_size_override("font_size",27)
		tab.add_theme_constant_override("outline_size",4)
		tab.add_theme_color_override("font_color",Color("ffa700") if seal else Color.WHITE)
		tab.pressed.connect(change.bind(i))
		tabs.append(tab)
		if seal:
			place(tab,414,476+i*69,720,60)
		else:
			place(tab,583-i*350,352,338,64)
	if seal:
		caption("Đặt vào Ngũ Hành Ấn",426,132,355,52,"fff000")
		place(target,422,228,120,120)
		place(details,428,361,671,71)
		style(details,"","05ff00")
		place(estimate,428,416,671,59)
		place(submit,1379,958,330,70)
		place(scroll,1193,404,702,545)
	else:
		caption("Cường hóa",794,48,455,50,"00ff77",36)
		caption("Đặt vào trang bị muốn cường hóa",410,142,768,50,"fff800")
		place(target,410,240,120,120)
		caption("Bạc cần:",260,424,270,40,"40ffdc")
		caption("Tỷ lệ thành công:",260,470,280,40,"40ffdc")
		caption("Chú ý: Khi sử dụng Bạc khóa hoặc Huyền Tinh Khóa, trang bị sẽ khóa sau khi cường hóa bất kể thất bại hay thành công.",410,551,646,112,"ffffff",25)
		place(details,558,424,347,40)
		style(details,"0","fdff00")
		place(estimate,558,470,349,40)
		place(submit,1002,992,330,70)
		place(scroll,1192,398,710,599)
	estimate.add_theme_font_size_override("normal_font_size",29)
	estimate.add_theme_constant_override("outline_size",5)
	estimate.add_theme_color_override("font_outline_color",Color("292727"))
	estimate.add_theme_color_override("default_color",Color.WHITE if seal else Color.GREEN)
	estimate.scroll_active = false
	estimate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	estimate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place(purse,1192,847,705,137)
	place(close,1538,49,64,64)
	build_grid(414,807 if seal else 826)
	effect.mouse_filter = MOUSE_FILTER_IGNORE
	effect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(effect,410,240,512,512)
	reset_effect()

# Thay hình và font, không đổi chỗ hay cỡ của nút và ô. Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	backdrop.hide()
	for line in board.get_children():
		if line is Label:
			line.visible = line.text!="Cường hóa"            # tiêu đề đã nằm trên biển
			kit.relabel(line,line.text if line!=details else tabs[0].text)
	kit.backdrop(board,"Cường Hóa Ngũ Hành Ấn" if is_signet() else "Cường Hóa",Rect2(0,22,1588,1056),560.0 if is_signet() else 460.0)
	kit.rule(board,Rect2(796,102,22,936))
	kit.rule(board,Rect2(834,736,714,22))
	for tab in tabs:
		kit.choice(tab,32,50)
	kit.write(estimate,kit.TEXT,35,kit.INK if is_signet() else kit.shade(Color.GREEN))
	estimate.add_theme_constant_override("outline_size",0)
	submit.text = "Cường hóa"
	kit.button(submit,"chung/nut_chinh",35)
	kit.symbol(close,"chung/nut_dong",64)
	for cell in [target]+slots.get_children():
		kit.cell(cell)
	bag.rims = kit.rims()
	bag.face = kit.font(kit.BRIGHT)
	purse.dress(kit)

func artwork(textures:Dictionary):
	var seal := is_signet()
	var sheet:Texture2D = textures.get("enhance")
	var common:Texture2D = textures.get("crystals")
	frames.clear()
	if sheet:
		for i in 30:
			frames.append(region(sheet,150*(i%10),1151+150*(i/10),150,150))
	if kit:
		return
	backdrop.texture = region(sheet,0,0,1589,1081) if seal else region(common,0,0,1501,1022)
	skin(close,"Đóng",region(sheet,0,1081,64,64) if seal else region(common,0,2044,64,64))
	skin(submit,"Cường hóa",region(sheet,64 if seal else 514,1081,330,70))
	for tab in tabs:
		if seal and sheet:
			tab.add_theme_icon_override("radio_unchecked",region(sheet,394,1081,60,60))
			tab.add_theme_icon_override("radio_checked",region(sheet,454,1081,60,60))
		elif common:
			tab.add_theme_icon_override("radio_unchecked",region(common,714,2044,60,60))
			tab.add_theme_icon_override("radio_checked",region(common,774,2044,60,60))

func reset_effect():
	effect.hide()
	elapsed = -1
	set_process(false)

func _process(delta:float):
	elapsed += delta
	if elapsed>=1.0 or not visible or not frames:
		reset_effect()
		return
	effect.texture = frames[floori(elapsed*30)]

func display(result:Dictionary,icons:Dictionary={},textures:Dictionary={},inventory:Dictionary={}):
	if result.get("close",false):
		reset_effect()
		inspections.clear()
		hide()
		return
	if not result.has("view"):
		return
	if result.get("opening",false) or not visible:
		artwork(textures)
		scroll.scroll_horizontal = 0
		reset_effect()
	state = result.view
	tabs[state.kind].button_pressed = true
	details.text = tabs[state.kind].text if is_signet() else state.fee
	estimate.clear()
	var parts:PackedStringArray = state.preview.split(" => ",true,1)
	estimate.add_text(parts[0])
	if parts.size()==2:
		estimate.add_text(" => ")
		estimate.push_color(kit.ACCENT if kit else Color("ffe224"))
		estimate.add_text(parts[1])
		estimate.pop()
	refresh_grid(icons,textures,inventory)
	show()
	if result.get("flash",false) and frames:
		elapsed = 0
		effect.texture = frames[0]
		effect.show()
		set_process(true)
