extends Node
# Một chỗ nghe tín hiệu của mọi nút và cửa sổ: báo tên tiếng, xin rung, và chạy hiệu ứng (KiemTheMobile#300, #416).
# Godot tự lo phần chạm: ngón thứ hai, kéo ra ngoài, nút mờ, nút bị ẩn hay cú chạm bị hủy đều kết thúc bằng `button_up`.
# Tiếng kêu ngay lúc chạm. Nút đóng, hủy và nút trong danh sách cuộn được thì kêu lúc bấm xong, để vuốt danh sách không kêu.
const Table = preload("motion_table.gd")
const PressMotion = preload("press_motion.gd")
const InkBloom = preload("ink_bloom.gd")
signal calmed

const PLAIN := "click"                                       # tiếng bấm cũ, dùng khi gói chưa có âm này
const WARM_SECONDS := 1.0
const PATIENCE := 2                                          # số khung chờ xem cửa sổ có đóng theo cú bấm không

var table:Dictionary = Table.TABLE.duplicate(true)
var grain := ImageTexture.create_from_image(Image.create_from_data(1,1,false,Image.FORMAT_RGB8,PackedByteArray([128,128,128])))
var motion := PressMotion.new()
var bloom := InkBloom.new(table,grain)
var voices := {}                                             # tên các âm gói đang có
var pending := PackedStringArray()
var late := []                                               # [tiếng, khung được kêu]
var buzz := 0
var held := []
var tapped := []                                             # [nút, chỗ chạm] của cú chạm thật vừa tới
var refused:BaseButton = null
var spots := []                                              # các điểm đang vẽ sẵn, xem warm()
var inked := []                                              # vật liệu của ô kỹ năng và thanh máu, cũng dùng vệt mực
var lit := {}                                                # nút bật tắt -> đang bật

func _ready():
	motion.nap(preload("nut.gdshader"),grain,table)
	add_child(motion)
	add_child(bloom)
	get_tree().node_added.connect(watch)

# Bộ hình vừa mở. Gói chưa có vệt mực thì mép loang trơn.
func dress(kit):
	voices = kit.groups.get("am",{})
	if kit.piece("chuyen-dong/vet_muc"):
		grain = kit.image("chuyen-dong/vet_muc")
		motion.ink(grain)
		bloom.ink(grain)
		for material in inked:
			material.set_shader_parameter("vet",grain)
	warm([motion.khuon,bloom.spare[0]])

# Vật liệu của mảnh khác trên màn chính: đổi sang vệt mực thật khi gói tới. warm() cho mỗi shader một lần.
func stain(material:ShaderMaterial):
	if not inked.any(func(old): return old.shader==material.shader):
		warm([material])
	inked.append(material)

# Shader biên dịch ở lần vẽ đầu. Vẽ sẵn một điểm gần như trong suốt lúc còn màn tải để cú bấm đầu tiên không khựng.
func warm(materials:Array):
	if not is_inside_tree():
		return
	var faint := Color(1,1,1,0.01)
	if not spots:
		get_tree().create_timer(WARM_SECONDS).timeout.connect(cool)
	for material in materials:
		var spot := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(spot,get_viewport().find_world_2d().canvas)
		RenderingServer.canvas_item_set_material(spot,material.get_rid())
		RenderingServer.canvas_item_add_texture_rect(spot,Rect2(0,0,1,1),grain.get_rid(),false,faint)
		RenderingServer.canvas_item_add_nine_patch(spot,Rect2(0,0,1,1),Rect2(0,0,1,1),grain.get_rid(),Vector2.ZERO,Vector2.ZERO,
			RenderingServer.NINE_PATCH_STRETCH,RenderingServer.NINE_PATCH_STRETCH,true,faint)
		spots.append(spot)

func cool():
	for spot in spots:
		RenderingServer.free_rid(spot)
	spots.clear()

func _exit_tree():
	cool()

func calm(on:bool):
	table.chung.giam_chuyen_dong = on
	for button in lit:
		glow(button,lit[button])
	calmed.emit()

# Nút đang bật có viền sáng chạy chậm. Giảm chuyển động thì không có, nút vẫn đổi màu.
func glow(button:BaseButton,on:bool):
	lit[button] = on
	name_traits(button)
	motion.bat(button,on and not table.chung.giam_chuyen_dong)
	if not button.item_rect_changed.is_connected(motion.follow.bind(button)):
		button.item_rect_changed.connect(motion.follow.bind(button))

func follow(layers):
	layers.appearing.connect(bloom.hold)
	layers.settled.connect(turn)

func watch(node:Node):
	if node is BaseButton and not node.button_down.is_connected(press.bind(node)):
		node.gui_input.connect(touch.bind(node))
		node.button_down.connect(press.bind(node))
		node.pressed.connect(finish.bind(node,true))
		node.button_up.connect(finish.bind(node,false))
		node.mouse_exited.connect(slip.bind(node))
	elif node is ScrollContainer and not node.scroll_started.is_connected(swipe):
		node.scroll_started.connect(swipe)

static func shown(button:BaseButton) -> Control:
	return button.get_meta("picture",button)

# Loại, dáng, "muon" của nút: theo hình nó đang mặc, không có thì đoán theo cách nút hoạt động.
static func trait_of(button:BaseButton,name:String):
	for node in [shown(button),button]:
		if node.has_meta(name):
			return node.get_meta(name)
	if name=="loai" and (button.button_group or button.toggle_mode):
		return "tab" if button.button_group else "bat"
	return Table.PLAIN[name]

# nut_phan_hoi.gd đọc thẳng trên nút.
static func name_traits(button:BaseButton):
	for name in ["loai","dang"]:
		button.set_meta(name,trait_of(button,name))

# Danh sách đang cuộn được chứa nút này.
static func in_list(button:BaseButton) -> bool:
	var node := button.get_parent_control()
	while node:
		if node is ScrollContainer:
			for bar in [node.get_v_scroll_bar(),node.get_h_scroll_bar()]:
				if bar.max_value>bar.page:
					return true
		node = node.get_parent_control()
	return false

# Cú chạm thật tới trước `button_down`. Ngón đầu tới dưới dạng chuột rồi lặp lại dưới dạng chạm, ngón sau chỉ có dạng chạm.
# Nút mờ thì chỉ có tín hiệu này.
func touch(event:InputEvent,button:BaseButton):
	var mouse:bool = event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT
	if not mouse and (not event is InputEventScreenTouch or event.device==InputEvent.DEVICE_ID_EMULATION) or button in held:
		return
	var echo:bool = not mouse and tapped==[button,event.position]
	tapped = [button,event.position] if event.pressed else []
	if event.pressed and button.disabled and not echo:
		if in_list(button):
			refused = button
		else:
			refuse(button)
	elif not event.pressed and refused==button:
		refused = null
		if not event.canceled:
			refuse(button)

func press(button:BaseButton):
	var finger:bool = tapped and is_same(tapped[0],button)
	var picture := shown(button)
	var at:Vector2 = tapped[1] if finger else button.size/2
	held.append(button)
	button.set_meta("cham",picture.get_global_transform().affine_inverse()*(button.get_global_transform()*at))
	name_traits(button)
	motion.bam(button)
	tapped = []
	if finger:
		buzz = table.chung.rung_ms
	if not waits(button):
		say(table.nut[trait_of(button,"loai")].am,PLAIN)

static func waits(button:BaseButton) -> bool:
	return trait_of(button,"muon") or in_list(button)

# `pressed` ngoài lúc giữ là do code phát, không phải người chơi bấm.
func finish(button:BaseButton,clicked:bool):
	if button in held:
		held.erase(button)
		motion.nha(button,clicked)
		if clicked and waits(button):
			late.append([table.nut[trait_of(button,"loai")].am,Engine.get_process_frames()+PATIENCE])

func slip(button:BaseButton):
	if button in held:
		motion.nha(button,false)

func swipe():
	refused = null
	for button in held:
		motion.nha(button,false)

func refuse(button:BaseButton):
	name_traits(button)
	motion.tu_choi(button)
	say(table.nut.loi.am)

# Chỗ chạm không phải nút, như bản đồ nhỏ.
func tap(kind:String):
	buzz = table.chung.rung_ms
	say(table.nut[kind].am,PLAIN)

func say(sound:String,instead:=""):
	if not voices.has(sound):
		sound = instead
	if sound:
		pending.append(sound)

# Cửa sổ đã mở hoặc đóng thật sau khung này. Cửa sổ đóng thì tiếng của nút vừa đóng nó không kêu nữa.
func turn(fresh:Array,gone:Array):
	for window in fresh:
		bloom.turn(window,false)
	for window in gone:
		bloom.turn(window,true)
	if voices.has(table.hien.cua_so.am_dong if gone else table.hien.cua_so.am):
		say(table.hien.cua_so.am_dong if gone else table.hien.cua_so.am)
		if gone:
			late.clear()

func take() -> PackedStringArray:
	while late and Engine.get_process_frames()>=late[0][1]:
		say(late.pop_front()[0],PLAIN)
	var result := pending
	pending = PackedStringArray()
	return result

func take_buzz() -> int:
	var result := buzz
	buzz = 0
	return result
