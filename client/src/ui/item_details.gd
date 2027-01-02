extends Control

const Region = preload("recharge_card.gd")
const Kit = preload("kit.gd")
const Card = preload("item_card.gd")
const WIDTH := Card.WIDTH
const BUTTON_SIZE := Vector2(92.12,147.394)
const STEP := 197.394
# Hình của bộ Thủy Mặc khung này cần, xem kit.gd. Các hình mới của thẻ (KiemTheMobile#447) không khai ở đây, xem item_skin.gd.
const ART := Kit.RIMS+["chung/khung_chi_tiet","chung/nut_dong","chung/nut_nho","chung/nhan_nho","chung/sao_vang","chung/sao_trong",
	"chung/duong_ke","chung/day_treo","chung/cuon_nen","chung/cuon_num"]
const WARM := 1500                                           # micro giây mỗi khung dành cho việc dựng nét chữ trước
const SPARE := 3
const PAUSE := 80                                            # mili giây đứng yên thì coi như đã dừng cuộn
var kit = null
var calm := false:                                           # người chơi chọn giảm chuyển động
	set(value):
		calm = value
		shine()
var events := []
var cards := []
var actions := Control.new()
var spare := []                                              # nút thao tác dựng sẵn ở các khung rảnh, mỗi nút dùng một lần
var sheet:Texture2D                                             # tấm hình cũ của nút, dùng khi chưa có bộ hình
var cold := []                                               # nét chữ chưa dựng, xem item_skin.glyphs()
var close := Button.new()
var close_icon:TextureRect
var group := Control.new()
var rail:TextureRect
var tassel:TextureRect

func place(parent:Control,node:Control,rect:Rect2):
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size

func image(parent:Control,rect:Rect2) -> TextureRect:
	var node := TextureRect.new()
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.mouse_filter = MOUSE_FILTER_IGNORE
	place(parent,node,rect)
	return node

func create_card(current:bool) -> Card:
	var card := Card.new(current)
	group.add_child(card.box)
	if not current:
		place(card.box,close,Rect2(697.47,0,102.53,103.81))
		close.tooltip_text = "Đóng"
		close.pressed.connect(hide)
		close_icon = image(close,Rect2(41.5,13.76,45.66,51.49))
	card.body.get_v_scroll_bar().value_changed.connect(func(_value): roll(card))
	return card

# Dừng cuộn thì phần chữ chỉ mở từ mép dòng này tới mép dòng kia, không dòng nào hiện nửa chữ (KiemTheMobile#431). Đang cuộn thì mở hết.
func roll(card:Card):
	if card.glide:
		return
	card.moved = Time.get_ticks_msec()
	open(card.body,card.room)
	set_process(true)

# Thanh cuộn chỉ tự biết chiều cao mới ở lượt vẽ sau, đặt luôn để không kẹp nhầm chỗ đang cuộn tới.
static func open(body:ScrollContainer,height:float):
	body.size.y = height
	body.get_v_scroll_bar().page = height

func _process(_dt:float):
	var now := Time.get_ticks_msec()
	var held := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	for card in cards:
		if card.moved and not held and now-card.moved>=PAUSE:
			card.moved = 0
			settle(card)
	if kit and spare.size()<SPARE:
		spare.append(make_button())
	elif cold:
		warm()
	set_process(cold.size()>0 or (kit!=null and spare.size()<SPARE) or cards.any(func(card): return card.moved>0))

func warm():
	var limit := Time.get_ticks_usec()+WARM
	var server := TextServerManager.get_primary_interface()
	while cold and Time.get_ticks_usec()<limit:
		var row:Array = cold.pop_back()
		server.font_render_glyph(row[0],row[1],row[2])
		if row[3]:                                            # hết một cỡ chữ: nạp luôn bảng nét của cỡ đó, để khung sau làm tiếp
			server.font_get_glyph_texture_rid(row[0],row[1],row[2])
			return

func settle(card:Card):
	var bar := card.body.get_v_scroll_bar()
	var all:Array = card.body.stops
	var last:float = all.back()-card.room                    # cuộn hết: lấy mép dưới gần nhất để dòng cuối còn đủ
	if last<=0:
		return
	var top:float = all.filter(func(y): return y>=last).min() if bar.value>=last-1 else \
		all.reduce(func(best,y): return y if absf(y-bar.value)<absf(best-bar.value) else best,0.0)
	open(card.body,all.filter(func(y): return y<=top+card.room).max()-top)
	card.glide = create_tween()
	card.glide.tween_property(bar,"value",top,0.12)
	card.glide.tween_callback(func(): card.glide = null)

func _ready():
	hide()
	set_process(false)
	hidden.connect(clear_cards)
	visibility_changed.connect(shine)                        # cả khi lớp cha ẩn
	add_child(group)
	group.mouse_filter = MOUSE_FILTER_IGNORE
	cards.append(create_card(false))
	cards.append(create_card(true))
	rail = image(group,Rect2(0,0,13.58,1))
	tassel = image(group,Rect2(0,0,63,165.82))
	group.add_child(actions)
	actions.mouse_filter = MOUSE_FILTER_IGNORE
	layout(Vector2(1280,720))

# Hình thay trong từng thẻ. Nút giữ nguyên chỗ và cỡ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var skin := Card.Look.new(kit)                                  # hai thẻ dùng chung một kho chữ và khung
	skin.warm()
	for card in cards:
		card.dress(skin)
	close.text = ""
	close.flat = true
	close_icon.texture = kit.image("chung/nut_dong")
	close_icon.position = Vector2(34,10)
	close_icon.size = Vector2(59,60)
	rail.texture = kit.upright_image("chung/cuon_nen")
	tassel.texture = kit.image("chung/day_treo")
	tassel.size.y = 229
	for action in spare:                                     # nút dựng trước khi có bộ hình
		action.free()
	spare.clear()
	cold = skin.glyphs()
	set_process(true)

func item_icon(data:Dictionary,icons:Dictionary,textures:Dictionary) -> Texture2D:
	if data.get("skill",false):
		var picture := Kit.skill(textures,icons.get(data.icon,[]))
		if picture:
			return picture
		return Kit.item(textures,data.get("fallback_icon",[]))
	var found := Kit.item(textures,icons.get(data.icon,[]))
	return found if found else Kit.item(textures,icons.get("Icon/EquipIcon1.unity3d/hoicham",[]))

# The four fitters in UISuperToolTip follow content height only.
# Their width belongs to the local frame, even if a max width is specified.
static func fit_target(current:Vector2,target:Vector2,limit:Vector2,width:bool,height:bool) -> Vector2:
	if width:
		current.x = minf(target.x,limit.x) if limit.x>0 else target.x
	if height:
		current.y = minf(target.y,limit.y) if limit.y>0 else target.y
	return current

func button(item:Dictionary):
	var action:Button = spare.pop_back() if spare else make_button()
	action.text = item.label
	action.set_meta("action",item.intent.get("action",""))
	action.tooltip_text = item.label
	action.pressed.connect(func():
		if visible and action.is_inside_tree():
			choose(item.intent))
	place(actions,action,Rect2(Vector2(13.94,50+STEP*actions.get_child_count()),BUTTON_SIZE))

func make_button() -> Button:
	var action := Button.new()
	action.clip_text = true
	action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action.add_theme_font_size_override("font_size",26)
	if kit:
		kit.button(action,"chung/nut_nho",28)
		for state in kit.STATES:
			var plate = kit.box("chung/nut_nho",0.45)
			plate.set_content_margin_all(8)
			action.add_theme_stylebox_override(state,plate)
	elif sheet:                                              # chưa có bộ hình
		var style := StyleBoxTexture.new()
		style.texture = sheet
		style.region_rect = Rect2(84,0,95,152)
		for key in ["normal","pressed","hover"]:
			action.add_theme_stylebox_override(key,style)
		action.add_theme_color_override("font_color",Color.YELLOW)
	return action

# Nút của món trước bỏ hẳn, để lần bấm còn treo không chạy sang món mới. Nút có thể đang báo bấm nên gỡ ra trước, xóa sau.
func retire():
	for action in actions.get_children():
		actions.remove_child(action)
		action.queue_free()
	set_process(true)

func _notification(what:int):
	if what==NOTIFICATION_PREDELETE:
		for action in spare:
			action.free()

func display(data:Dictionary,icons:Dictionary,textures:Dictionary):
	if data.is_empty():
		return
	show()
	cards[1].box.visible = not data.other.is_empty()
	for card in cards:                                       # màn cao hơn khung 2230x1080 thì thẻ dài thêm, bớt phải cuộn
		card.limit = maxf(1080,size.y*2230/size.x)-1080+Card.LIMIT
	cards[0].fill(data.main,item_icon(data.main,icons,textures),textures)
	if data.other:
		cards[1].fill(data.other,item_icon(data.other,icons,textures),textures)
	var skin:Texture2D = textures.get("tooltip")
	sheet = skin
	if not kit:
		close_icon.texture = Region.region(skin,Rect2(182,0,42,50)) if skin else null
		close.flat = skin!=null
		close.text = "" if skin else "Đóng"
	retire()
	for item in data.actions:
		button(item)
	actions.visible = not data.actions.is_empty()
	rail.visible = actions.visible and (skin!=null or kit!=null)
	tassel.visible = rail.visible
	if skin and not kit:
		rail.texture = Region.region(skin,Rect2(0,0,14,759))
		tassel.texture = Region.region(skin,Rect2(16,0,65,171))
	layout(size)
	shine(true)

# Ánh sáng ở đầu thẻ, chỉ cho món có sao hoặc đã cường hóa. again: mở món khác thì chạy lại từ đầu.
func shine(again:=false):
	for card in cards:
		if card.shine:
			if again:
				card.shine.play(false)
			card.shine.play(not calm and is_visible_in_tree() and card.box.visible and (card.stars.visible or card.forge.visible))

# Nút của một thao tác ("use", "equip"), null khi món này không có.
func action(op:String) -> Button:
	for node in actions.get_children():
		if node.get_meta("action")==op and not node.is_queued_for_deletion():
			return node
	return null

func layout(view:Vector2):
	size = view
	var extra := 820.0 if cards[1].box.visible else 0.0
	var buttons := Vector2(120,STEP*actions.get_child_count())
	actions.size = fit_target(buttons,cards[0].box.size,Vector2(130,0),false,true)
	var height:float = actions.size.y
	if actions.visible:
		height = maxf(height,buttons.y)
	group.size = Vector2(extra+WIDTH+(120 if actions.visible else 0),height)
	var factor := minf(view.x/2230.0,view.y/maxf(1080,height))
	group.scale = Vector2.ONE*factor
	group.position = (view-group.size*factor)/2
	cards[0].box.position = Vector2(extra,0)
	cards[1].box.position = Vector2(0,(height-cards[1].box.size.y)/2)
	actions.position = Vector2(extra+WIDTH,23.24)
	rail.position = Vector2(extra+WIDTH+53.21,0)
	rail.size.y = fit_target(rail.size,buttons,Vector2(0,1000),false,true).y+70
	tassel.position = Vector2(extra+WIDTH+26.5,rail.size.y-20)

func clear_cards():
	retire()
	shine()
	for card in cards:
		card.clear()

func choose(intent:Dictionary):
	events.append(intent)
	if intent.get("op","") not in ["enhance_item","signet_item","level_up_item"]:
		hide()
