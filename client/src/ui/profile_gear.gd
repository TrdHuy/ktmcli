extends "role_preview.gd"

const Spans = preload("name_spans.gd")
var reserve := CheckButton.new()
var state := {}
var identity:Label
var faction:Label
var scores:Label
var pictures := {}
var prompt = preload("advertise_item.gd").new()
# Khung dựng từ prefab (role_window.gd), null khi gói nội dung chưa có bảng này.
var window:Control
# Unity chụp nhân vật bằng camera thấy 200x200 đơn vị rồi kéo ảnh kín ô. Trong camera, gốc hình thấp hơn gốc ở bản đồ
# 20 đơn vị: Model của RolePreview.prefab nằm ở y=-160, còn hình trong gói tính theo y=-140.
const CAMERA := Vector2(200,200)
const CAMERA_DROP := Vector2(0,20)

func _ready():
	var background := StyleBoxFlat.new()
	background.bg_color = Color("201e1c")
	add_theme_stylebox_override("panel",background)
	hide()
	set_process(false)
	size = Vector2(318,465)
	position = Vector2(-320,0)
	identity = label_at(Vector2(6,2),Vector2(306,24),17)
	faction = label_at(Vector2(6,26),Vector2(306,21),16)
	scores = label_at(Vector2(6,47),Vector2(306,40),14)
	for i in GRID.size():
		var slot := ItemBox.new()
		add_child(slot)
		slot.focus_mode = Control.FOCUS_NONE
		slot.position = Vector2(22+55*GRID[i][0],90+55*GRID[i][1])
		slot.scale = Vector2.ONE*0.66
		slot.size = Vector2(80,80)
		slot.add_theme_font_size_override("font_size",17)
		slot.pressed.connect(show_item.bind(i))
		equipment.append(slot)
	add_child(reserve)
	reserve.text = "Xem bộ dự phòng"
	reserve.position = Vector2(21,419)
	reserve.size = Vector2(275,44)
	reserve.toggled.connect(func(_on): prompt.dismiss())
	add_child(prompt)
	hidden.connect(prompt.dismiss)
	prompt.ok.pressed.connect(confirm)

func preview_area() -> Rect2:
	return Rect2(77,145,162,218)

func fit(bounds:Rect2):
	if not window:
		super(bounds)
		return
	stretch = size/CAMERA
	origin = size/2+CAMERA_DROP*stretch

# Chuyển hình nhân vật và 17 ô trang bị vào đúng chỗ của khung.
func move_into(next:Control):
	window = next
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	for node in [identity,faction,scores,reserve]:
		node.hide()
	for i in equipment.size():
		var slot:ItemBox = equipment[i]
		remove_child(slot)
		if window.kit:                                       # ô trống để lộ viền và hình gợi ý của khung bên dưới
			slot.rims = [StyleBoxEmpty.new()]+window.kit.rims().slice(1)
		window.seat(window.GEAR+window.SLOTS[i],slot)
		for look in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			slot.add_theme_stylebox_override(look,StyleBoxEmpty.new())
		if window.face:
			slot.add_theme_font_override("font",window.face)
	window.seat(window.MODEL,self)
	window.turn(window.RESERVE,reserve.button_pressed)
	reserve.toggled.connect(func(on:bool): window.turn(window.RESERVE,on))
	window.press(window.RESERVE).toggled.connect(func(on:bool): reserve.button_pressed = on)

func reset():
	hide()
	if window:
		window.clear_role()
		for i in equipment.size():
			window.show_caption(i,true)
	state = {}
	release_model()
	slots = {}
	prompt.dismiss()
	pictures = {}
	for slot in equipment:
		slot.display({},{},false)

func display_own(card:Dictionary,textures:Dictionary,snapshot:Dictionary):
	if not card:
		reset()
		return
	update_model(card.id,card)
	state = snapshot.duplicate(true)
	identity.text = "%s   ·   Cấp %d"%[Spans.plain(card.name),card.level]
	faction.text = "%s   %s"%[card.school,card.element]
	faction.add_theme_color_override("font_color",card.color)
	scores.text = "Vinh dự  %d    Uy danh  %d\nTài phú  %d"%[state.world,state.prestige,state.wealth]
	if window:
		window.show_role(card,state)
	pictures = textures
	slots = card.slots
	for i in equipment.size():
		var cell:ItemBox = equipment[i]
		var data:Dictionary = slots.get(i,{})
		cell.display(data,textures,false)
		if window:
			window.show_caption(i,data.is_empty())
		elif not data:
			cell.text = POSITIONS[i]
		cell.tooltip_text = data.get("name",POSITIONS[i])
		cell.add_theme_color_override("font_color",data.get("color",Color.WHITE))
	show()

func show_item(index:int):
	if slots.has(index) and not prompt.visible and state.reserve==reserve.button_pressed:
		var item:Dictionary = slots[index]
		events.append({"op":"inspect_item","row":item.source,"actions":item.actions})

func act(intent:Dictionary,whisper:String=""):
	if not visible or state.reserve!=reserve.button_pressed:
		return
	var index:int = intent.item.using-(100 if state.reserve else 0)
	var cell:Dictionary = slots.get(index,{})
	if not cell or cell.actions[0].intent.item!=intent.item:
		return
	match intent.action:
		"unequip":
			events.append({"op":"bag_modify","action":"unequip","item":intent.item})
		"share":
			if intent.get("confirmed",false):
				events.append({"op":"warehouse","action":"advertise","item":intent.item,
					"db":intent.item.db,"site":intent.item.site,"channel":intent.channel,
					"to":intent.to,"content":intent.content})
			else:
				prompt.present(intent,cell,pictures,whisper)

func confirm():
	var action:Dictionary = prompt.result()
	if action:
		act(action)
