extends Control

const HintButton = preload("hint_button.gd")
const Glint = preload("glint.gd")
const LABELS := ["Kỳ trân các","Vỏ sò","Nạp đầu","Phúc lợi","Hoạt động","Xếp hạng","Chúc phúc"]
const CAPTIONS := ["CỬA\nHÀNG","QUAY\nSÒ","QUÀ\nNẠP ĐẦU","PHÚC\nLỢI","HOẠT\nĐỘNG","BẢNG\nXẾP HẠNG","CHÚC\nPHÚC"]
const ACTIONS := ["shop","shells","first_recharge","welfare","agenda","rank","prayer"]
# The prefab orders children independently of the server's function identifiers.
const GRID := [0,6,3,2,5,1,4]
const DURATION := 0.2
const SHOWN_Y := 42.0
const HIDDEN_Y := -248.0
const CELL := Vector2(130,140)                               # một nút: hình rồi tới nhãn
const PITCH := Vector2(142,146)
const EDGE := 371.0                                          # từ mép phải tới cụm nút, bên trái bản đồ nhỏ
# Nút có vệt sáng lướt (KiemTheMobile#300) -> [nhịp, chờ lần đầu] tính bằng giây. Ba nhịp khác nhau nên các nút không sáng cùng lúc mãi.
const GLINTS := {2:[6.1,4.9],3:[7.3,2.3],4:[5.2,1.8]}
var glints := {}
var calm := false:                                           # người chơi chọn giảm chuyển động
	set(value):
		calm = value
		shine()
var covered := false:                                        # có cửa sổ hoặc hộp thoại đang mở
	set(value):
		if covered!=value:
			covered = value
			shine()
var away := false                                            # app đang ở nền
var sheet:Texture2D
var buttons := []
var strip := Control.new()
var fold := Button.new()
var unfold := Button.new()
var events := []
var expanded := true
var elapsed := 0.0
var offset_y := SHOWN_Y

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(PITCH.x*3+CELL.x,PITCH.y+CELL.y)
	strip.size = size
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(strip)
	for i in LABELS.size():
		var button := HintButton.new()
		button.pressed.connect(select.bind(i))
		buttons.append(button)
		strip.add_child(button)
		button.size = CELL
	strip.visibility_changed.connect(shine)                  # cụm thu gọn, màn chính ẩn
	for toggle in [fold,unfold]:
		toggle.size = Vector2(84,84)
		toggle.position = Vector2(size.x-110,size.y+4)
		toggle.focus_mode = FOCUS_NONE
		toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		toggle.tooltip_text = "Thu gọn" if toggle==fold else "Mở rộng"
		toggle.pressed.connect(slide.bind(toggle==unfold))
		add_child(toggle)
	reset()
	paint()

func shine():
	var on:bool = kit and strip.is_visible_in_tree() and not (calm or covered or away)
	for id in glints:
		glints[id].play(on and buttons[id].visible and not buttons[id].disabled)

func _notification(what:int):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]:
		away = what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]
		shine()

func arrange():
	var order := []
	for id in GRID:
		if buttons[id].visible:
			order.append(id)
	var columns := ceili(order.size()/2.0)
	for i in order.size():
		var column := i%columns
		var row := floori(float(i)/columns)
		buttons[order[i]].position = size-CELL-PITCH*Vector2(column,row)

func region(index:int,edge:int) -> AtlasTexture:
	var sprite := AtlasTexture.new()
	sprite.atlas = sheet
	sprite.region = Rect2(index*110,0,edge,edge)
	sprite.filter_clip = true
	return sprite

func set_art(texture:Texture2D):
	if texture==sheet:
		return
	sheet = texture if texture and texture.get_size()==Vector2(1100,110) else null
	if buttons:
		paint()

# Cùng thứ tự với LABELS.
const PICTURES := ["hud/cn_cua_hang","hud/cn_quay_so","hud/cn_nap_dau","hud/cn_phuc_loi","hud/cn_hoat_dong","hud/cn_xep_hang","hud/cn_chuc_phuc"]
const TITLES := ["Cửa hàng","Quay sò","Quà nạp đầu","Phúc lợi","Hoạt động","Xếp hạng","Chúc phúc"]
const ART := PICTURES+["hud/nut_mo_rong","chung/nut_mui_ten_xuong","chung/cham_do","hud/bang_muc_chat"]
var kit = null

func dress(next):
	kit = next
	var brush:Texture2D = kit.image("hud/bang_muc_chat")
	for i in buttons.size():
		buttons[i].kit = kit
		buttons[i].brush = brush
		buttons[i].set_meta("dang","tron")
		buttons[i].set_meta("vung",Vector2(CELL.y-24,-12))    # hình nằm trên, chữ nằm dưới, xem hint_button.gd
		buttons[i].set_art(kit.image(PICTURES[i]),kit.image("chung/cham_do"),TITLES[i],LABELS[i])
	for id in GLINTS:
		if not glints.has(id):
			glints[id] = Glint.new(GLINTS[id][0],GLINTS[id][1])
			buttons[id].add_child(glints[id])
		glints[id].picture = buttons[id].picture
		glints[id].area = buttons[id].frame()
	kit.symbol(fold,"hud/nut_mo_rong",60)
	kit.symbol(unfold,"chung/nut_mui_ten_xuong",60)
	shine()

func paint():
	if kit:
		return
	var indicator := region(7,32) if sheet else null
	for i in buttons.size():
		buttons[i].set_art(region(i,110) if sheet else null,indicator,CAPTIONS[i],LABELS[i])
	for toggle in [fold,unfold]:
		toggle.icon = region(8 if toggle==fold else 9,50) if sheet else null
		toggle.text = "" if sheet else ("▲" if toggle==fold else "▼")
		for key in ["normal","hover","pressed"]:
			if sheet:
				toggle.add_theme_stylebox_override(key,StyleBoxEmpty.new())
			else:
				toggle.remove_theme_stylebox_override(key)

func layout(view:Vector2,margin:=0.0):
	var factor := minf(view.x/2230.0,view.y/1080.0)
	scale = Vector2.ONE*factor
	position = Vector2(view.x-margin-(EDGE+size.x)*factor,offset_y*factor)

func reset():
	set_process(false)
	expanded = true
	offset_y = SHOWN_Y
	position.y = scale.y*offset_y
	strip.show()
	fold.show()
	unfold.hide()
	events.clear()
	for button in buttons:
		button.change(0)
	arrange()
	shine()

func apply(states:Dictionary):
	var reflow := false
	for id in states:
		if id is int and id>=0 and id<5 and states[id] is int:
			var before:bool = buttons[id].visible
			buttons[id].change(states[id])
			reflow = reflow or before!=buttons[id].visible
	if reflow:
		arrange()
	shine()

func select(index:int):
	if buttons[index].is_visible_in_tree() and not buttons[index].disabled:
		events.append({"op":"top_function","action":ACTIONS[index]})

func drain() -> Array:
	var batch := events
	events = []
	return batch

func slide(show_bar:bool):
	if expanded==show_bar or is_processing():
		return
	fold.hide()
	unfold.hide()
	strip.show()
	elapsed = 0
	set_process(true)

func _process(delta:float):
	if not is_processing():
		return
	elapsed = minf(DURATION,elapsed+delta)
	var part := elapsed/DURATION
	offset_y = lerpf(SHOWN_Y,HIDDEN_Y,part if expanded else 1-part)
	position.y = scale.y*offset_y
	if elapsed>=DURATION:
		set_process(false)
		expanded = not expanded
		strip.visible = expanded
		fold.visible = expanded
		unfold.visible = not expanded
