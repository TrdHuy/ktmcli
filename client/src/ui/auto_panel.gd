extends Control

const Fit = preload("fit_text.gd")
const Kit = preload("kit.gd")
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const ART := ["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_chinh","chung/nut_phu",
	"chung/nut_khoa","chung/tab_ngang","chung/tab_ngang_chon","chung/cong_tac_bat","chung/cong_tac_tat","chung/o_nhap","chung/nut_nho",
	"chung/mui_phai","chung/dong_ds","chung/cuon_nen","chung/cuon_num","hud/nen_ky_nang_trong"]
const RING_HINT := "Để trống cả 5 ô Chiêu thì dùng các chiêu đánh trên vòng nút."
const GROUPS := [
	["Hỗ trợ và PK",1,[
		[1,"Tự dùng thuốc"],[4,"Tự ăn thức ăn"],[2,"Sinh lực (%)",0,100],[3,"Nội lực (%)",0,100],
		[5,"Nga My tự hỗ trợ"],[6,"Ngưỡng hỗ trợ (%)",0,100],[7,"Tự hồi sinh đồng đội"],[8,"Tự phản kích"],
		[9,"Ưu tiên ít sinh lực"],[10,"Ưu tiên ngũ hành tương khắc"],[14,"Tự mời tổ đội"],[15,"Tự nhận lời mời"],
		[16,"Hiện địch gần đây"],[17,"Dùng chiêu cơ bản"],[18,"Đuổi theo mục tiêu"],[19,"Dùng chiêu theo thứ tự"]]],
	["Nhặt đồ",2,[
		[1,"Tự nhặt vật phẩm"],[2,"Phạm vi nhặt",0,1000],[3,"Nhặt Huyền Tinh"],[4,"Cấp Huyền Tinh",1,12],
		[5,"Nhặt trang bị"],[6,"Số sao trang bị",1,10],[7,"Tự sắp xếp túi"],[10,"Nhặt vật phẩm khác"],
		[8,"Tự về bán đồ"],[9,"Bán dưới số sao",1,10]]],
	["Luyện công",3,[
		[1,"Luyện quanh điểm"],[2,"Phạm vi tìm",0,1000],[3,"Đơn mục tiêu"],[5,"Tự đốt lửa trại"],
		[6,"Bỏ qua thủ lĩnh"],[7,"Ưu tiên ít sinh lực"],[8,"Tự uống rượu"],[9,"Dùng chiêu cơ bản"],[10,"Dùng chiêu theo thứ tự"]]]
]
class SettingNumber extends Button:
	var min_value:int
	var max_value:int
	var value:int:
		set(number):
			value = clampi(number,min_value,max_value)
			text = str(value)

var numbers := preload("number_popup.gd").new()
var selected_number:SettingNumber
var events := []
var launch := preload("auto_fight.gd").new()
var aim := CheckButton.new()                                 # cách nhắm khi tự bấm chiêu, game giữ riêng ngoài bộ thiết lập (KiemTheMobile#509)
var aimed := false
var panel := Panel.new()
var pages := []
var buttons := []
var headers := preload("tab_panel.gd").new()
var fields := []
var draft := {}
var arrows := []
var scroll := ScrollContainer.new()
var back := Button.new()
const INPUT_HINTS := {
	Vector2i(1,2):"Nhập mức sinh lực tối thiểu sẽ tự dùng thuốc.",
	Vector2i(1,3):"Nhập mức nội lực tối thiểu sẽ tự dùng thuốc.",
	Vector2i(1,6):"Nhập mức nội lực tối thiểu của đồng đội mà Nga My sẽ tự Buff.",
	Vector2i(2,2):"Nhập phạm vi nhặt.",
	Vector2i(2,4):"Nhập cấp độ Huyền Tinh sẽ nhặt.",
	Vector2i(2,6):"Nhập số sao trang bị sẽ nhặt.",
	Vector2i(2,9):"Nhập số sao trang bị sẽ tự bán khi về thành.",
	Vector2i(3,2):"Nhập phạm vi tìm mục tiêu.",
}

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	add_child(launch)
	launch.position = Vector2(670,130)
	launch.size = Vector2(126,45)
	launch.asked.connect(func(intent): events.append(intent))
	add_child(launch.menu)
	add_child(panel)
	panel.hide()
	add_child(numbers)
	numbers.dialog.accept.pressed.connect(save_number)
	numbers.dialog.cancel.pressed.connect(cancel_number)
	panel.hidden.connect(cancel_number)
	panel.size = Vector2(940,620)
	for i in GROUPS.size():
		var group:Array = GROUPS[i]
		var page := Control.new()
		panel.add_child(page)
		pages.append(page)
		var tab := Button.new()
		panel.add_child(tab)
		buttons.append(tab)
		tab.text = group[0]
		tab.size = Vector2(274,47)
		tab.position = Vector2(47+(2-i)*286,20)
		tab.toggle_mode = true
		tab.button_group = headers
		tab.toggled.connect(tab_changed.bind(i))
		tab.pressed.connect(select.bind(i))
		for j in group[2].size():
			var spec:Array = group[2][j]
			var pos := Vector2(32+446*(j%2),74+46*floori(j/2.0))
			var widget
			if spec.size()==2:
				widget = CheckButton.new()
				widget.text = spec[1]
				widget.size = Vector2(404,45)
				widget.position = pos
			else:
				var caption := Label.new()
				page.add_child(caption)
				caption.position = pos+Vector2(0,11)
				caption.text = spec[1]
				widget = SettingNumber.new()
				widget.pressed.connect(edit_number.bind(widget))
				widget.tooltip_text = INPUT_HINTS[Vector2i(group[1],spec[0])]
				widget.min_value = spec[2]
				widget.max_value = spec[3]
				widget.size = Vector2(158,44)
				widget.position = pos+Vector2(244,0)
			page.add_child(widget)
			fields.append([group[1],spec[0],widget])
	pages[2].add_child(aim)
	aim.text = "Đánh theo hướng, không nhắm"
	aim.tooltip_text = "Bật thì chiêu tự bấm đánh về hướng nhân vật đang nhìn, không tự chọn mục tiêu."
	aim.size = Vector2(404,45)
	aim.position = Vector2(478,258)
	build_slots()
	for save in [false,true]:
		var button := Button.new()
		panel.add_child(button)
		button.text = "Lưu" if save else "Đóng"
		button.position = Vector2(498 if save else 252,538)
		button.size = Vector2(190,52)
		button.pressed.connect(finish.bind(save))
	add_picker()

# Thay hình và font, không đổi chỗ hay cỡ của nút và ô. Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next:Kit):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.sheet(panel,"Tự Đánh")
	for tab in buttons:
		kit.tab(tab,25)
	for field in fields:
		if field[2] is CheckButton:
			kit.choice(field[2],21,30,Kit.INK,["chung/cong_tac_tat","chung/cong_tac_bat"])
		else:
			kit.button(field[2],"chung/o_nhap",24,Kit.INK)
	kit.choice(aim,21,30,Kit.INK,["chung/cong_tac_tat","chung/cong_tac_bat"])
	for page in pages:
		for line in page.get_children():
			if line is Label:
				kit.write(line,Kit.TEXT,21)
				line.position.y -= 4
	for slot in slots:
		kit.button(slot[4],"chung/nut_nho",18)
		indent(slot[4],7)
	for arrow in arrows:
		arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		arrow.position.y -= 7
		arrow.size.y = 25
	for button in panel.get_children():
		if button is Button and button not in buttons:
			kit.button(button,"chung/nut_chinh" if button.text=="Lưu" else "chung/nut_phu",27,Kit.CREAM if button.text=="Lưu" else Kit.INK)
	kit.sheet(picker,"Tự Đánh")
	kit.button(back,"chung/nut_phu",27,Kit.INK)
	kit.scrollbar(scroll.get_v_scroll_bar())

# Chừa chỗ cho viền của nút để icon không đè lên.
func indent(button:Button,margin:int):
	for state in Kit.STATES:
		button.get_theme_stylebox(state).content_margin_left = margin
		button.get_theme_stylebox(state).content_margin_right = margin

func edit_number(field:SettingNumber):
	if not field.is_visible_in_tree() or numbers.dialog.visible:
		return
	selected_number = field
	numbers.ask(field.tooltip_text,field.min_value,field.max_value,field.min_value)

func cancel_number():
	numbers.close()
	selected_number = null

func save_number():
	var entry := numbers.take()
	if selected_number and selected_number.is_visible_in_tree() and not entry.is_empty():
		selected_number.value = entry.to_int()
	selected_number = null

func tab_changed(active:bool,index:int):
	if active:
		select(index)

func select(index:int):
	cancel_number()
	headers.select(buttons,pages,index)

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func open(data:Dictionary,options:Dictionary={},directional:=false):
	if not data or panel.visible:
		return
	draft = data.duplicate(true)
	# The reference tabs hold the two live skill lists. Closing without
	# saving leaves those edits in memory, but sends no packet.
	for key in [[1,11],[3,4]]:
		var ids = data[key[0]][key[1]]
		if ids is Array:
			draft[key[0]][key[1]] = ids
	# The unrelated quick slots may change while this dialog is open.
	draft[4] = data[4]
	choices = options
	aimed = directional
	aim.button_pressed = directional
	picker.hide()
	refresh()
	for slot in fields:
		var value = draft[slot[0]][slot[1]]
		if slot[2] is CheckButton:
			slot[2].button_pressed = value==1 if slot[0]==3 and slot[1]==3 else bool(value)
		else:
			slot[2].value = value
	# The prefab orders training, pickup and support from left to right.
	select(2)
	panel.show()

func finish(save:bool):
	if not panel.visible or picker.visible or numbers.dialog.visible:
		return
	if save:
		for slot in fields:
			var widget = slot[2]
			if widget is CheckButton:
				var toggle:bool = widget.button_pressed
				if slot[0]==3 and slot[1]==3:
					draft[3][3] = 1 if toggle else 2
				else:
					draft[slot[0]][slot[1]] = toggle
			else:
				draft[slot[0]][slot[1]] = int(widget.value)
		events.append({"op":"save_auto","values":draft.duplicate(true),"from_panel":true})
		if aim.button_pressed!=aimed:
			events.append({"op":"aim","directional":aim.button_pressed})
	panel.hide()

var textures := {}
var slots := []
var choices := {}
var picker := Panel.new()
var kit:Kit                                                  # bộ Thủy Mặc, null thì giữ giao diện cũ
var grid := GridContainer.new()

func build_slots():
	for tab in [0,2]:
		var hint := Label.new()
		pages[tab].add_child(hint)
		hint.text = RING_HINT
		hint.position = Vector2(32,513 if tab==0 else 402)
		for i in (7 if tab==0 else 5):
			var button := Button.new()
			button.position = Vector2(32+i*125,451 if tab==0 else 330)
			button.size = Vector2(101 if i<4 else 120,66)
			button.clip_text = true
			button.add_theme_constant_override("icon_max_width",38)
			pages[tab].add_child(button)
			if i<4:
				var arrow := TextureRect.new()
				pages[tab].add_child(arrow)
				arrow.mouse_filter = MOUSE_FILTER_IGNORE
				arrow.position = button.position+Vector2(102,27)
				arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				arrow.size = Vector2(22,11)
				arrows.append(arrow)
			var kind := "skills" if i<5 else ("hp" if i==5 else "mp")
			var key := (11 if tab==0 else 4) if i<5 else (12 if i==5 else 13)
			var entry := [tab+1,key,i,kind,button]
			button.pressed.connect(show_choices.bind(entry))
			slots.append(entry)

func add_picker():
	panel.add_child(picker)
	picker.hide()
	picker.size = panel.size
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("24221d")
	picker.add_theme_stylebox_override("panel",surface)
	back.text = "Quay lại"
	back.position = Vector2(360,535)
	back.size = Vector2(220,55)
	back.pressed.connect(picker.hide)
	picker.add_child(back)
	scroll.position = Vector2(30,35)
	scroll.size = Vector2(880,470)
	picker.add_child(scroll)
	grid.columns = 3
	scroll.add_child(grid)

func fill(button:Button,data:Dictionary):
	var box:Array = data.icon
	button.text = data.title
	button.tooltip_text = data.title
	if not box:
		return
	button.icon = Kit.skill(textures,box) if box.size()==4 else Kit.item(textures,box)

func refresh():
	for arrow in arrows:
		arrow.texture = kit.image("chung/mui_phai") if kit else textures.get("auto_arrow")
	for slot in slots:
		var button:Button = slot[4]
		var value = draft[slot[0]][slot[1]]
		var id:int = value if slot[2]>=5 else (value[slot[2]] if value is Array and value.size()>slot[2] else -1)
		button.icon = null
		button.tooltip_text = ""
		button.text = "Chiêu %d"%(slot[2]+1) if slot[2]<5 else ("Thuốc HP" if slot[2]==5 else "Thuốc MP")
		var saved:Dictionary = choices.get("saved",{}).get(slot[3],{})
		if saved.has(id):
			fill(button,saved[id])
			continue
		for data in choices.get(slot[3],[]):
			if data.id==id:
				fill(button,data)
				break
	if kit:
		for slot in slots:
			spread(slot[4],Vector2(slot[4].size.x-(58 if slot[4].icon else 16),slot[4].size.y-6),18)

# Tên chiêu xuống dòng rồi mới nhỏ lại, trong phần còn lại của ô sau khi trừ icon.
func spread(button:Button,room:Vector2,largest:int):
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_constant_override("line_spacing",-7)
	button.add_theme_font_size_override("font_size",Fit.points(kit.font(Kit.TITLE),button.text,room,largest,10))

func show_choices(slot:Array):
	if not panel.visible or picker.visible or numbers.dialog.visible:
		return
	scroll.scroll_vertical = 0
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	# Unity không có cách bỏ một chiêu đã đặt (KiemTheMobile#402).
	var clear := [{"id":-1,"title":"Bỏ trống","icon":[]}] if slot[2]<5 else []
	for data in clear+choices.get(slot[3],[]):
		var option := Button.new()
		option.custom_minimum_size = Vector2(276,72)
		option.clip_text = true
		option.add_theme_constant_override("icon_max_width",48)
		if kit:
			kit.button(option,"chung/dong_ds",22,Kit.INK)
			indent(option,12)
		fill(option,data)
		if kit and data.id==-1:
			option.icon = kit.image("hud/nen_ky_nang_trong")
		if kit:
			spread(option,option.custom_minimum_size-Vector2(78 if option.icon else 26,6),22)
		option.pressed.connect(assign.bind(slot,data.id))
		grid.add_child(option)
	picker.show()

func assign(slot:Array,id:int):
	if not picker.visible:
		return
	var section:Dictionary = draft[slot[0]]
	if slot[2]<5:
		if not section[slot[1]] is Array:
			section[slot[1]] = []
		while section[slot[1]].size()<5:
			section[slot[1]].append(-1)
		section[slot[1]][slot[2]] = id
	else:
		section[slot[1]] = id
	refresh()
	picker.hide()
