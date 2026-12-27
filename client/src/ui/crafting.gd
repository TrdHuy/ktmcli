extends Control

var launch := Button.new()
var panel := Panel.new()
var events := []
var menus := []
const Cell = preload("item_box.gd")
const PROMPTS := ["--- Danh mục ---","--- Loại chế ---","--- Cấp độ ---"]
var list := ScrollContainer.new()
var recipes := VBoxContainer.new()
var products := VBoxContainer.new()
var materials := VBoxContainer.new()
var cost := Label.new()
var gain := Label.new()
var summary := Label.new()
var experience := preload("progress_text.gd").new()
var progress := preload("progress_text.gd").new()
var once := Button.new()
var all := Button.new()
var stop := Button.new()
var close := Button.new()
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const Kit = preload("kit.gd")
const ART := Kit.RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_chinh","chung/nut_phu",
	"chung/nut_khoa","chung/nut_nguy_hiem","chung/nut_mui_ten_xuong","chung/o_nhap","chung/khung_menu","chung/o_tron","chung/o_tron_co",
	"chung/dong_ds","chung/dong_ds_chon","chung/tien_do_khung","chung/tien_do_ruot"]
var kit = null
var headers := []

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.text = "Chế tạo"
	launch.position = Vector2(1190,180)
	launch.size = Vector2(86,45)
	launch.pressed.connect(action.bind("open",1))
	add_child(panel)
	panel.size = Vector2(950,556)
	panel.hide()
	var tab := OptionButton.new()
	tab.add_item("Thu thập",1)
	tab.add_item("Chế tạo",0)
	panel.add_child(tab)
	menus.append(tab)
	for i in 3:
		var menu := OptionButton.new()
		menus.append(menu)
		panel.add_child(menu)
	for i in 4:
		menus[i].position = Vector2(18+i*202,14)
		menus[i].size = Vector2(192,48)
		menus[i].item_selected.connect(changed.bind(i))
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.add_child(recipes)
	for column in [[products,437,"Thành phẩm"],[materials,692,"Nguyên liệu"]]:
		var title := Label.new()
		panel.add_child(title)
		headers.append(title)
		title.text = column[2]
		title.position = Vector2(column[1],118)
		title.add_theme_color_override("font_color",Color("ffdf92"))
		var scroll := ScrollContainer.new()
		panel.add_child(scroll)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.position = Vector2(column[1],146)
		scroll.size = Vector2(237,220)
		scroll.add_child(column[0])
		column[0].add_theme_constant_override("separation",3)
	close.text = "Đóng"
	once.text = "Chế"
	all.text = "Chế tất cả"
	stop.text = "Dừng"
	for entry in [[close,834,14,98,48],[summary,18,77,584,42],[experience,608,78,317,34],
			[list,18,123,398,405],[cost,437,368,238,35],[gain,692,368,237,35],[progress,437,408,488,32],
			[once,437,450,144,59],[all,600,450,325,59],[stop,600,450,325,59]]:
		var control:Control = entry[0]
		panel.add_child(control)
		control.position = Vector2(entry[1],entry[2])
		control.size = Vector2(entry[3],entry[4])
	close.pressed.connect(action.bind("close",0))
	once.pressed.connect(action.bind("once",0))
	all.pressed.connect(action.bind("all",0))
	stop.pressed.connect(action.bind("stop",0))

# Thay hình và font, không đổi chỗ hay cỡ của nút, danh sách. Khung nhô lên trên bảng cũ để biển tiêu đề không che hàng chọn.
# Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var ground := Control.new()
	ground.scale = Vector2.ONE*2/3                            # backdrop() đo theo khung 2230x1080
	ground.position = Vector2(-10,-50)
	ground.size = Vector2(1455,935)
	panel.add_child(ground)
	panel.move_child(ground,0)
	kit.backdrop(ground,"Kỹ Năng Sống",Rect2(Vector2.ZERO,ground.size))
	for choice in menus:
		kit.menu(choice,21)
	for title in headers:
		kit.write(title,kit.TITLE,23,kit.ACCENT)
		title.position.y -= 6
	for node in [summary,cost,gain]:
		kit.write(node,kit.TEXT,21)
	kit.progress(experience,experience.report,20)
	kit.progress(progress,progress.report,20)
	kit.symbol(close,"chung/nut_dong",46)
	kit.button(once,"chung/nut_chinh",25)
	kit.button(all,"chung/nut_phu",25,kit.INK)
	kit.button(stop,"chung/nut_nguy_hiem",25)

func action(op:String,id:int):
	events.append({"op":"production","action":op,"id":id})

func changed(index:int,depth:int):
	var menu:OptionButton = menus[depth]
	var id := -1 if depth>0 and index==menu.item_count-1 else menu.get_item_id(index)
	action(["tab","category","kind","level"][depth],id)

func clear_rows(container:Control):
	for child in container.get_children():
		child.free()

func refresh(data:Dictionary,depth:int,textures:Dictionary={}):
	if depth==0:
		menus[0].select(1-data.gene)
	for i in range(depth,3):
		var menu:OptionButton = menus[i+1]
		menu.clear()
		var choices:Dictionary = [data.categories,data.kinds,data.levels][i]
		for key in choices:
			menu.add_item(choices[key],key)
		menu.add_item(PROMPTS[i])
		menu.select(menu.item_count-1)
		menu.disabled = not [true,data.can_choose_kind,data.can_choose_level][i]
	clear_rows(recipes)
	clear_rows(products)
	clear_rows(materials)
	list.scroll_vertical = 0
	var group := ButtonGroup.new()
	for card in data.cards:
		var button := Button.new()
		button.custom_minimum_size = Vector2(372,78)
		button.toggle_mode = true
		button.button_group = group
		button.tooltip_text = card.name
		button.pressed.connect(action.bind("select",card.recipe))
		recipes.add_child(button)
		var icon := Cell.new()
		if kit:
			kit.cell(icon)
			for state in ["normal","hover","pressed","hover_pressed"]:
				button.add_theme_stylebox_override(state,kit.box("chung/dong_ds_chon" if "pressed" in state else "chung/dong_ds",0.5))
			button.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
		button.add_child(icon)
		icon.display(card,textures,false)
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.focus_mode = FOCUS_NONE
		icon.scale = Vector2.ONE*0.8
		icon.position = Vector2(6,7)
		line(button,card.name,Vector2(80,11 if card.element else 24),282,Color.WHITE)
		if card.element:
			line(button,card.element,Vector2(80,41),282,card.hue)

func line(parent:Control,value:String,at:Vector2,width:int,color:Color):
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.position = at
	label.size = Vector2(width,28)
	label.text = value
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_color",color)
	if kit:
		kit.write(label,kit.TEXT,20,kit.tone(color))
	parent.add_child(label)

func display_components(data:Dictionary,textures:Dictionary):
	for pair in [[products,data.products],[materials,data.materials]]:
		var parent:VBoxContainer = pair[0]
		clear_rows(parent)
		for card in pair[1]:
			var box := Cell.new()
			if kit:
				kit.cell(box)
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(216,70)
			parent.add_child(holder)
			holder.add_child(box)
			box.custom_minimum_size = Vector2(80,80)
			box.scale = Vector2.ONE*0.85
			box.display(card,textures,false)
			box.tooltip_text = card.name
			box.pressed.connect(inspect.bind(card.source))
			line(holder,card.name,Vector2(73,8),143,card.color)
			var detail:String = "%d%%"%card.rate if card.has("rate") else "× %d"%card.count
			line(holder,detail,Vector2(73,35),143,Color.WHITE)

func inspect(row:Dictionary):
	events.append({"op":"inspect_item","row":row})

func update_status(status:Dictionary):
	summary.text = status.summary
	experience.experience(status.experience,status.threshold)
	progress.set_progress(status.percent)
	cost.visible = status.selected
	cost.text = "Tiêu hao %d"%status.cost
	var tint := Color.GREEN if status.sufficient else Color.RED
	cost.add_theme_color_override("font_color",kit.tone(tint) if kit else tint)
	gain.text = "Kinh nghiệm +%d"%status.gain
	close.disabled = status.pending
	once.disabled = not status.ready
	all.disabled = not status.ready
	all.visible = not status.automatic
	stop.visible = status.automatic
