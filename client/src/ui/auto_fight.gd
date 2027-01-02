extends Button
# Nút tự đánh (KiemTheMobile#509). Chạm: bật theo chế độ chọn lần gần nhất, đang bật thì tắt. Giữ nửa giây: mở bảng chọn chế độ.

signal asked(intent:Dictionary)
signal lit(button:BaseButton,on:bool)                        # xem bottom_bar.gd

const HOLD := 0.5
const TRAIN := 7                                             # giá trị của skill_mode, xem contract/scene.gd
const PK := 8
const NAMES := {0:"Tắt",TRAIN:"Train",PK:"PK"}
const ROWS := [["Train",{"op":"auto_fight","mode":"train"}],["PK",{"op":"auto_fight","mode":"pk"}],
	["Tắt",{"op":"auto_fight","mode":""}],["Thiết lập",{"op":"auto_panel"}]]
const ROW := Vector2(200,68)                                 # theo khung 2230x1080
const BRIM := 20.0
const NOBODY := -2                                           # chuột là -1
# Hình của bộ Thủy Mặc nút này cần, xem kit.gd.
const ART := ["chung/khung_menu","chung/nut_nho","chung/nut_chinh"]
var menu := Panel.new()
var options := []
var mode := 0
var last := TRAIN
var finger := NOBODY
var waited := 0.0
var kit = null

func _init():
	focus_mode = FOCUS_NONE
	tooltip_text = "Tự đánh"
	menu.hide()
	menu.size = Vector2(ROW.x,ROW.y*ROWS.size())+Vector2.ONE*2*BRIM
	for i in ROWS.size():
		var option := Button.new()
		option.text = ROWS[i][0]
		option.focus_mode = FOCUS_NONE
		option.position = Vector2(BRIM,BRIM+ROW.y*i+3)
		option.size = ROW-Vector2(0,6)
		option.add_theme_font_size_override("font_size",26)
		option.pressed.connect(choose.bind(i))
		menu.add_child(option)
		options.append(option)
	hidden.connect(func():
		drop()
		menu.hide())

# Godot tự bật _process lúc nút vào cây, nên tắt ở đây chứ không tắt trong _init.
func _ready():
	set_process(false)

func dress(next):
	kit = next
	menu.add_theme_stylebox_override("panel",kit.box("chung/khung_menu",0.4))
	paint_options()

# next: skill_mode của khung này. Gọi mỗi khung, sau khi đặt chỗ cho nút.
func refresh(next:int,factor:float):
	if next:
		last = next
	if next!=mode:
		mode = next
		lit.emit(self,mode!=0)
		paint_options()
		queue_redraw()
	text = "" if icon else tooltip_text
	menu.scale = Vector2.ONE*factor
	menu.position = position+Vector2(0,size.y/2)-(menu.size+Vector2(12,0))*factor    # bên trái nút, trên dòng thông báo

func paint_options():
	if not kit:
		return
	for i in options.size():
		kit.button(options[i],"chung/nut_chinh" if options[i].text==NAMES[mode] else "chung/nut_nho",28)

func choose(index:int):
	if menu.visible:
		menu.hide()
		asked.emit(ROWS[index][1].duplicate())

# Nhận chạm theo ngón như các nút của bottom_bar.gd, để tay kia vẫn giữ cần điều khiển.
func _gui_input(event:InputEvent):
	var index := -1
	if event is InputEventScreenTouch:
		index = event.index
	elif not (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
		return
	accept_event()
	if event.device==InputEvent.DEVICE_ID_EMULATION:
		return
	if event.pressed and not event.canceled:
		if finger==NOBODY:
			finger = index
			waited = 0.0
			set_process(true)
			button_down.emit()
	elif finger==index:
		var tapped:bool = waited<HOLD and not event.canceled and Rect2(Vector2.ZERO,size).has_point(event.position)
		drop()
		if tapped:
			pressed.emit()
			menu.hide()
			asked.emit({"op":"auto_fight","mode":"" if mode else ("pk" if last==PK else "train")})

func drop():
	if finger!=NOBODY:
		finger = NOBODY
		set_process(false)
		button_up.emit()

func _process(delta:float):
	waited += delta
	if waited>=HOLD:
		set_process(false)
		menu.show()

# Chạm ra ngoài thì đóng bảng chọn, cú chạm vẫn tới nơi nó nhắm.
func _input(event:InputEvent):
	if menu.visible and event is InputEventScreenTouch and event.pressed and not get_global_rect().merge(menu.get_global_rect()).has_point(event.position):
		menu.hide()

func _draw():
	var points := maxi(roundi(size.x*0.25),1)
	var left := Vector2(-size.x*0.25,size.y+points*0.85)
	if kit:
		kit.inscribe(self,NAMES[mode],left,size.x*1.5,points)
	else:
		draw_string(ThemeDB.fallback_font,left,NAMES[mode],HORIZONTAL_ALIGNMENT_CENTER,size.x*1.5,points)
