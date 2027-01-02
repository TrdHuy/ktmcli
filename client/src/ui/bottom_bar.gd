extends Control

signal lit(button:BaseButton,on:bool)                        # nút bật tắt vừa đổi trạng thái

# Bottom-right anchors in canvas coordinates. The control group is positioned
# by its lower-right corner, its launchers by the group's upper-left corner.
const CANVAS := Vector2(2230,1080)
const DURATION := 0.2
const PANEL := Vector2(833.8078,487.9756)
const INSIDE := Vector2(-19,-9)
const OUTSIDE := Vector2(0,650)
const SkillBar = preload("skill_bar.gd")
const Hole = preload("camera_hole.gd")
const Face = preload("bottom_skin.gd")
const JumpFace = preload("jump_face.gd")
# Nút mở bảng gán kỹ năng vào ô (KiemTheMobile#509): dưới nút đánh, bên phải hai ô dùng nhanh. Tâm tính từ góc dưới phải.
const SETUP := Vector2(278,58)
const SETUP_SIDE := 84.0
const SETUP_INTENT := {"op":"tree","action":"keys"}
const SLOTS := {
	"profile":Vector2(660,-108),"bag":Vector2(660,7),"skills":Vector2(782,7),
	"crafting":Vector2(660,116),"guild":Vector2(782,116),
	"family":Vector2(660,225),"friends":Vector2(782,225),
	"book":Vector2(660,331),"people":Vector2(782,331),
	"mail":Vector2(660,439),"settings":Vector2(782,439)
}
const ART := {
	"profile":"NhanVat","bag":"TuiDo","skills":"KyNang","crafting":"KyNangSong",
	"guild":"BangHoi","family":"GiaToc","friends":"HaoHuu","book":"NhiemVu",
	"people":"TimNguoiChoi_2","mail":"HopThu","settings":"CaiDat"
}
const CAPTIONS := {
	"profile":"Nhân vật","bag":"Túi đồ","skills":"Kỹ năng","crafting":"Kỹ n.sống",
	"guild":"Bang hội","family":"Gia tộc","friends":"Hảo hữu","book":"Nhiệm vụ",
	"people":"Tìm n.chơi","mail":"Hộp thư","settings":"Cài đặt","nearby":"Gần"
}
const LOCKED := Color(1.0,0.72,0.28)
# FunctionButtonType 0..4 are owned by the top menu. Family has no entry.
const FUNCTIONS := ["settings","friends","guild","book","people","mail","bag","profile","skills","crafting"]
enum Action { SHOW, HIDE, ENABLE, DISABLE, HINT }
var states := {}
var bag := Button.new()
var admin := Button.new()
var mount_area := Rect2()
var config_area := Rect2()
var authorized := false
var jump := Disc.new()
var setup := Disc.new()
var sit := Button.new()
var lock_move := Button.new()
var lock_icons := []
# Hàng nút dưới cần điều khiển: Tu Luyện (sit), Hảo Hữu, Bang Hội, Lân cận (nearby). Hai nút giữa là lối tắt của hai mục cùng tên trong menu.
const ROW := {"sit":90.0,"friends":230.0,"guild":370.0,"nearby":510.0}
const ROW_Y := 68.0
const ROW_SIDE := 112.0
const ROW_ART := {"friends":["hud/nut_hao_huu","hud/menu_hao_huu"],"guild":["hud/nut_bang_hoi","hud/menu_bang_hoi"]}
var quick := {"friends":Button.new(),"guild":Button.new()}
var skins := {}
var pending := []
var fingers := {}
var toggle := Button.new()
var emblem := TextureRect.new()
var controls := false
var elapsed := DURATION
var skill_shift := Vector2.ZERO
var holes := []                                                # lỗ camera, xem camera_hole.gd
var cells := {}
var nearby := Rect2()
var available := true

# Nằm sát các ô kỹ năng tròn nên bốn góc của khung không nhận chạm.
class Disc extends Button:
	func _has_point(point:Vector2) -> bool:
		return point.distance_to(size/2)<=size.x/2

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for key in [bag,admin]:
		add_child(key)
		key.focus_mode = FOCUS_NONE
	bag.hide()
	admin.hide()
	admin.text = "GM"
	admin.tooltip_text = "GM"
	admin.pressed.connect(request_admin)
	bag.text = "Túi đồ"
	bag.pressed.connect(request_bag)
	attach_action(jump,"jump","Khinh công")
	attach_action(setup,"setup","Thiết lập")
	attach_action(sit,"sit","Ngồi")
	attach_action(lock_move,"lock_move","Khóa di chuyển")
	for key in quick:
		add_child(quick[key])
		quick[key].focus_mode = FOCUS_NONE
		quick[key].text = CAPTIONS[key]
		quick[key].tooltip_text = CAPTIONS[key]
		quick[key].clip_text = true
		quick[key].add_theme_font_size_override("font_size",13)
	add_child(toggle)
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.pressed.connect(switch)
	toggle.add_child(emblem)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	select(false,true)

func request_bag():
	if visible_key("bag") and not disabled_key("bag") and bag.is_visible_in_tree():
		pending.append({"op":"open_bag"})

func request_admin():
	if authorized and available and admin.is_visible_in_tree():
		pending.append({"op":"open_admin"})

func sync_access(data:Dictionary):
	authorize(data.get("gm_auth",0) if data.get("phase")=="playing" else 0)

func authorize(level:int):
	if authorized==(level==1):
		return
	authorized = level==1
	admin.visible = available and authorized
	if not authorized:
		pending = pending.filter(func(item): return item.op!="open_admin")

func reset():
	states.clear()
	pending.clear()
	fingers.clear()
	authorize(0)
	select(false,true)

# The network dispatcher in the pinned client targets the top row only.
func change_button_state(id:int,action:int):
	if id>=5 and id<5+FUNCTIONS.size() and action>=Action.SHOW and action<=Action.HINT:
		states[FUNCTIONS[id-5]] = action

func visible_key(key:String) -> bool:
	return showing_menu() and states.get(key)!=Action.HIDE

func disabled_key(key:String) -> bool:
	return states.get(key) in [Action.HIDE,Action.DISABLE]

func marked(key:String) -> bool:
	return states.get(key)==Action.HINT

func attach_action(button:Button,op:String,caption:String):
	add_child(button)
	button.focus_mode = FOCUS_NONE
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.clip_text = true
	button.add_theme_font_size_override("font_size",11)
	button.tooltip_text = caption
	button.text = caption.replace(" ","\n")
	button.gui_input.connect(action_input.bind(button,op))
	button.hidden.connect(func():
		fingers.erase(op)
		button.button_up.emit())

func action_input(event:InputEvent,button:Button,op:String):
	if not available or not button.is_visible_in_tree():
		return
	var finger := -1
	if event is InputEventScreenTouch:
		finger = event.index
	elif not (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
		return
	button.accept_event()
	# Mouse and touch emulation can deliver a second copy of one press.
	# Track the real finger so another finger can keep moving the joystick.
	if event.device==InputEvent.DEVICE_ID_EMULATION:
		return
	if event.pressed and not event.canceled:
		if not fingers.has(op):
			fingers[op] = finger
			button.button_down.emit()    # nút tự nhận chạm nên Godot không phát, button_audio.gd cần nghe
	elif fingers.get(op)==finger:
		fingers.erase(op)
		if not event.canceled and Rect2(Vector2.ZERO,button.size).has_point(event.position):
			pending.append(SETUP_INTENT.duplicate() if op=="setup" else {"op":op})
			button.pressed.emit()
		button.button_up.emit()

func drain() -> Array:
	var out := pending
	pending = []
	return out

func set_locked(value:bool) -> String:
	if lock_icons:
		lock_move.icon = lock_icons[int(value)]
	lock_move.flat = lock_move.icon!=null
	lock_move.tooltip_text = "Mở khóa di chuyển" if value else "Khóa di chuyển"
	if kit:                                                  # bộ mới chỉ có một hình, đang khóa thì ngả vàng
		lock_move.self_modulate = LOCKED if value else Color.WHITE
	lock_move.text = "" if lock_move.icon else ("Mở khóa" if value else "Khóa")
	lit.emit(lock_move,value)
	return ("Mở" if value else "Tắt")+" chức năng dùng JoyStick chỉ đổi hướng nhân vật."

var kit = null

func dress(next):
	kit = next
	emblem.hide()
	for key in quick:
		var pair:Array = ROW_ART[key]
		skins[key] = Face.new()
		quick[key].add_child(skins[key])
		quick[key].text = ""
		quick[key].flat = true
		kit.hush(quick[key])
		skins[key].setup(null,kit.image(pair[0] if kit.ready([pair[0]]) else pair[1]),kit.image("chung/cham_do"))
		skins[key].write(kit,{"friends":"Hảo Hữu","guild":"Bang Hội"}[key])
	jump.add_child(JumpFace.new(kit,"hud/vong_phu" if kit.ready(["hud/vong_phu"]) else "hud/vong_ky_nang"))
	jump.text = ""
	jump.flat = true
	kit.hush(jump)
	skins.sit = Face.new()
	sit.add_child(skins.sit)
	skins.sit.write(kit,"Tu Luyện")

func artwork(textures:Dictionary):
	admin.icon = textures.get("Btn_GM")
	admin.flat = admin.icon!=null
	admin.expand_icon = true
	admin.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	admin.text = "" if admin.icon else "GM"
	lock_icons = [textures.get("btn_dung"),textures.get("btn_dung_active")]
	set_locked(false)
	jump.icon = null if kit else textures.get("Btn_Support_KhinhCong")   # bộ mới vẽ bằng jump_face.gd
	sit.icon = textures.get("Btn_Support_Thien")
	setup.icon = textures.get("Bottom_Icon_CaiDat")
	for button in [sit,setup] if kit else [jump,sit,setup]:
		button.flat = button.icon!=null
		button.text = "" if button.icon else button.tooltip_text.replace(" ","\n")
	toggle.icon = textures.get("bottom_base")
	toggle.expand_icon = true
	toggle.flat = toggle.icon!=null
	toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	emblem.texture = textures.get("bottom_toggle")
	refresh()

func refresh():
	toggle.tooltip_text = "Kỹ năng" if controls else "Chức năng"
	toggle.text = "" if emblem.texture else ("Đánh" if controls else "Menu")

func switch():
	select(not controls)

func select(menu:bool,instant:=false):
	controls = menu
	elapsed = DURATION if instant else 0.0
	refresh()

func layout(view:Vector2,margin:float,delta:float):
	elapsed = minf(DURATION,elapsed+delta)
	var ratio := elapsed/DURATION if controls else 1.0-elapsed/DURATION
	var factor := minf(view.x/CANVAS.x,view.y/CANVAS.y)
	var side := Vector2.ONE*100*factor
	var right := Vector2(view.x-margin,view.y)
	var corner := right+(OUTSIDE.lerp(INSIDE,ratio)-PANEL)*factor
	# Lỗ camera nằm giữa cạnh phải che nút mở menu và cột ngoài của menu.
	var rest := right+(INSIDE-PANEL)*factor-side*0.5
	corner.x -= ratio*SLOTS.values().map(func(slot): return Hole.from_right(Rect2(rest+slot*factor,side),holes)).max()
	for key in SLOTS:
		cells[key] = Rect2(corner+SLOTS[key]*factor-side*0.5,side)
	var places := {}
	for key in ROW:
		places[key] = Rect2(Vector2(margin,view.y)+(Vector2(ROW[key],-ROW_Y)-Vector2.ONE*ROW_SIDE/2)*factor,Vector2.ONE*ROW_SIDE*factor)
	nearby = places.nearby
	for key in quick:
		quick[key].position = places[key].position
		quick[key].size = places[key].size
		quick[key].visible = available and states.get(key)!=Action.HIDE
		quick[key].disabled = disabled_key(key)
		if skins:
			skins[key].update(quick[key].disabled,marked(key))
	admin.visible = available and authorized
	admin.position = Vector2(margin,view.y)+Vector2(10,-325)*factor
	admin.size = side
	# Hai nút thoi nằm trên một cung ngoài cung kỹ năng: tự đánh, lên ngựa. Khinh công là chỗ cuối của cung trong.
	var hub := SkillBar.hub(view,margin)
	var spots := range(2).map(func(i): return hub+SkillBar.outer(i)*factor)
	var extent := Vector2.ONE*112*factor
	config_area = Rect2(spots[0]-extent/2,extent)
	mount_area = Rect2(spots[1]-extent/2,extent)
	toggle.position = right+Vector2(-124,-650)*factor
	toggle.size = side
	toggle.position.x -= Hole.from_right(toggle.get_rect(),holes)
	skill_shift = Vector2(0,580*ratio*factor)
	# Sit is anchored to the bottom bar, independent of the sliding skill group.
	lock_move.visible = available
	lock_move.size = Vector2.ONE*ROW_SIDE*factor
	lock_move.position = Vector2(margin,view.y)+Vector2(690,-212)*factor-lock_move.size/2
	sit.visible = available
	sit.size = places.sit.size
	sit.position = places.sit.position
	jump.visible = showing_skills()
	jump.size = Vector2.ONE*2*SkillBar.REACH*factor
	jump.position = hub+SkillBar.inner(4)*factor+skill_shift-jump.size/2
	setup.visible = jump.visible
	setup.size = Vector2.ONE*SETUP_SIDE*factor
	setup.position = right+skill_shift-SETUP*factor-setup.size/2

func showing_menu() -> bool:
	return available and (controls or elapsed<DURATION)

func showing_skills() -> bool:
	return available and (not controls or elapsed<DURATION)

func blocks_attack(point:Vector2,view:Vector2,margin:float) -> bool:
	# The field input layer keeps its primary attack hit circle at rest.
	return visible and (controls or elapsed<DURATION) and point.distance_to(SkillBar.hub(view,margin))<=SkillBar.HUB_REACH*minf(view.x/CANVAS.x,view.y/CANVAS.y)
