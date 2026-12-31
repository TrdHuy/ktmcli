extends "upgrade_list.gd"

var recipe := ItemBox.new()
var rate:Label
var product := ItemBox.new()
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const ART := preload("kit.gd").RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/duong_ke","chung/nut_dong","chung/nut_chinh",
	"chung/nut_phu","chung/nut_khoa","chung/dong","chung/bac","chung/khoa","chung/o_tron","chung/o_tron_co",
	"chung/o_nhap","nhan-vat/lo_luyen"]
var kit = null

func _ready():
	hide()
	add_child(board)
	board.size = Vector2(1501,1022)
	board.scale = Vector2.ONE*2/3
	size = board.size*board.scale
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(backdrop,750,511,1501,1022)
	place(purse,1124,796,662,132)
	place(close,1455,45,60,60)
	place(submit,1300,928,312,66)
	place(scroll,1124,383,679,545)
	place(target,238,344,120,120)
	place(product,392,187,120,120)
	product.pressed.connect(inspect_product)
	product.focus_mode = FOCUS_NONE
	place(recipe,553,344,120,120)
	recipe.pressed.connect(inspect.bind(recipe,-3))
	caption("Trang bị sau khi luyện hóa",609,165,221,84,"fff100",27)
	caption("Trang bị cần luyện hóa",238,445,200,82,"fff100",26)
	caption("Luyện hóa đồ",561,429,189,42,"fff100",26)
	caption("Tỷ lệ",395,305,179,50,"00ff22")
	rate = board.get_child(-1)
	caption("Cần bạc khóa:",215,533,209,57,"53ff00",26)
	place(details,479,533,312,57)
	style(details,"0","fff100")
	place(estimate,395,361,179,50)
	estimate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	estimate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	estimate.scroll_active = false
	estimate.add_theme_color_override("default_color",Color("fff000"))
	estimate.add_theme_font_size_override("normal_font_size",30)
	var group := ButtonGroup.new()
	for i in 2:
		var tab := CheckBox.new()
		tab.text = "Loại %d"%(i+1)
		tab.button_group = group
		tab.add_theme_font_size_override("font_size",30)
		tab.pressed.connect(change.bind(i))
		place(tab,145,133+77*i,212,64)
		tabs.append(tab)
	build_grid(392,795)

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
			kit.relabel(line)
	var furnace:TextureRect = kit.picture("nhan-vat/lo_luyen",Rect2(267,207,256,256))
	board.add_child(furnace)
	board.move_child(furnace,0)
	kit.backdrop(board,"Luyện Hóa Trang Bị",Rect2(0,22,1501,1014),520.0)
	kit.rule(board,Rect2(752,102,22,880))
	kit.rule(board,Rect2(790,700,676,22))
	for tab in tabs:
		kit.choice(tab,34,48)
	kit.write(rate,kit.TEXT,30,kit.CREAM)
	kit.write(estimate,kit.TEXT,34,Color("ffe38a"))
	details.add_theme_stylebox_override("normal",kit.box("chung/o_nhap"))
	details.add_theme_color_override("font_color",kit.GOLD)
	submit.text = "Luyện hóa"
	kit.button(submit,"chung/nut_chinh",35)
	kit.symbol(close,"chung/nut_dong",60)
	for cell in [target,recipe,product]+slots.get_children():
		kit.cell(cell)
	bag.rims = kit.rims()
	bag.face = kit.font(kit.BRIGHT)
	purse.dress(kit)

func inspect_product():
	if visible and state.get("product"):
		inspections.append({"op":"inspect_item","row":state.product.row})

func artwork(sheet:Texture2D):
	if kit:
		return
	backdrop.texture = region(sheet,0,0,1501,1022)
	skin(close,"Đóng",region(sheet,0,1022,60,60))
	skin(submit,"Luyện hóa",region(sheet,60,1022,312,66))
	if sheet:
		for tab in tabs:
			tab.add_theme_icon_override("radio_unchecked",region(sheet,372,1022,57,57))
			tab.add_theme_icon_override("radio_checked",region(sheet,429,1022,57,57))
		var stylebox := StyleBoxTexture.new()
		stylebox.texture = region(sheet,486,1022,312,57)
		details.add_theme_stylebox_override("normal",stylebox)

func display(result:Dictionary,icons:Dictionary={},textures:Dictionary={},inventory:Dictionary={}):
	if result.get("close",false):
		inspections.clear()
		hide()
		return
	if not result.has("view"):
		return
	if result.get("opening",false) or not visible:
		artwork(textures.get("refine"))
		scroll.scroll_horizontal = 0
	state = result.view
	tabs[state.kind].button_pressed = true
	for i in 2:
		tabs[i].disabled = i>=state.count
	details.text = state.fee
	estimate.text = state.preview
	refresh_grid(icons,textures,inventory)
	fill(recipe,state.recipe,icons,textures,inventory)
	fill(product,state.product,icons,textures,{})
	submit.disabled = not state.ready
	submit.modulate = Color("999999") if submit.disabled else Color.WHITE
	show()
