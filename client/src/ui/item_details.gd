extends Control

const Markup = preload("markup.gd")
const Region = preload("recharge_card.gd")
const Kit = preload("kit.gd")
const Stars = preload("item_stars.gd")
const WIDTH := 800.0
const BODY_TOP := 199.25
const MAX_BODY := 700.0
const BUTTON_SIZE := Vector2(92.12,147.394)
const STEP := 197.394
# Hình của bộ Thủy Mặc khung này cần, xem kit.gd.
const ART := Kit.RIMS+["chung/khung_chi_tiet","chung/nut_dong","chung/nut_nho","chung/nhan_nho","chung/sao_vang","chung/sao_trong",
	"chung/duong_ke","chung/day_treo","chung/cuon_nen","chung/cuon_num"]
const QUALITY := ["","green","blue","purple","orange","yellow"]
const HEADER := 159.0                                        # phần mực trên đầu hình khung_chi_tiet, theo điểm của hình
const TIGHT := 10                                            # dòng của font này rộng, khít lại để hiện đủ dòng như trước
const PAUSE := 80                                            # mili giây đứng yên thì coi như đã dừng cuộn
const INSET := 16.0                                          # chữ lùi vào khỏi viền khung
var kit = null
var events := []
var cards := []
var actions := Control.new()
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

func caption(parent:Control,rect:Rect2,points:int,color:Color) -> Label:
	var node := Label.new()
	node.clip_text = true
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.add_theme_font_size_override("font_size",points)
	node.add_theme_color_override("font_color",color)
	place(parent,node,rect)
	return node

func create_card(current:bool) -> Dictionary:
	var box := ColorRect.new()
	box.color = Color(0,0,0,0.8784314)
	box.size.x = WIDTH
	group.add_child(box)
	var title := caption(box,Rect2(20,20,647,93.5),36,Color.WHITE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.clip_text = false
	var stars := Stars.new()
	place(box,stars,Rect2(25,122.25,340,22))
	stars.scale = Vector2.ONE*(45.0/24)
	var short := caption(box,Rect2(20,122.25,647,40),26,Color("adadad"))
	var backing := image(box,Rect2(667,67,120,120))
	var icon := image(box,Rect2(677,77,100,100))
	var worn:Label
	if current:
		worn = caption(box,Rect2(653,7,169.72,47),36,Color("ff00d9"))
		worn.text = "Hiện tại"
		worn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		worn.rotation_degrees = 30
	else:
		place(box,close,Rect2(697.47,0,102.53,103.81))
		close.tooltip_text = "Đóng"
		close.pressed.connect(hide)
		close_icon = image(close,Rect2(41.5,13.76,45.66,51.49))
	var body := RichTextLabel.new()
	Markup.resize(body,30)
	body.selection_enabled = false
	body.scroll_active = true
	place(box,body,Rect2(20,BODY_TOP+20,760,MAX_BODY-20))
	var footer := Control.new()
	place(box,footer,Rect2(0,0,WIDTH,100))
	var line := image(footer,Rect2(150,0,500,6))
	var author := caption(footer,Rect2(28.4,0,350.4,100),30,Color("00ff0f"))
	author.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	author.clip_text = false
	author.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var price := caption(footer,Rect2(378.8,0,393.4,100),30,Color("e5ff00"))
	price.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	price.clip_text = false
	price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var card := {"box":box,"worn":worn,"icon":icon,"backing":backing,"title":title,"stars":stars,
		"short":short,"body":body,"author":author,"price":price,"footer":footer,"line":line,
		"room":body.size.y,"moved":0,"glide":null}           # room: chỗ dành cho chữ, moved: lúc cuộn gần nhất, 0 là đã đứng yên, glide: đang tự đưa về mép dòng
	body.get_v_scroll_bar().value_changed.connect(func(_value): roll(card))
	return card

# Dừng cuộn thì phần chữ chỉ mở từ mép dòng này tới mép dòng kia, không dòng nào hiện nửa chữ (KiemTheMobile#431). Đang cuộn thì mở hết.
func roll(card:Dictionary):
	if card.glide:
		return
	card.moved = Time.get_ticks_msec()
	open(card.body,card.room)
	set_process(true)

# Thanh cuộn chỉ tự biết chiều cao mới ở lượt vẽ sau, đặt luôn để không kẹp nhầm chỗ đang cuộn tới.
static func open(body:RichTextLabel,height:float):
	body.size.y = height
	body.get_v_scroll_bar().page = height

func _process(_dt:float):
	var now := Time.get_ticks_msec()
	var held := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	for card in cards:
		if card.moved and not held and now-card.moved>=PAUSE:
			card.moved = 0
			settle(card)
	set_process(cards.any(func(card): return card.moved>0))

# Mép của từng dòng trong cả đoạn chữ, từ đầu tới cuối. Dòng khít thì mép dòng cuối vượt quá phần cuộn tới được nên bỏ.
static func edges(body:RichTextLabel) -> Array:
	var lap := TIGHT if body.has_theme_constant_override("line_separation") else 0       # chân chữ dòng trên thò xuống bấy nhiêu
	var inner := range(1,body.get_line_count()).map(func(i): return body.get_line_offset(i)+lap)
	var end := body.get_v_scroll_bar().max_value
	return [0.0]+inner.filter(func(y): return y<end)+[end]

func settle(card:Dictionary):
	var body:RichTextLabel = card.body
	var bar := body.get_v_scroll_bar()
	var all := edges(body)
	var last:float = all.back()-card.room                    # cuộn hết: lấy mép dưới gần nhất để dòng cuối còn đủ
	if last<=0:
		return
	var top:float = all.filter(func(y): return y>=last).min() if bar.value>=last-1 else \
		all.reduce(func(best,y): return y if absf(y-bar.value)<absf(best-bar.value) else best,0.0)
	open(body,all.filter(func(y): return y<=top+card.room).max()-top)
	card.glide = create_tween()
	card.glide.tween_property(bar,"value",top,0.12)
	card.glide.tween_callback(func(): card.glide = null)

func _ready():
	hide()
	set_process(false)
	hidden.connect(clear_cards)
	add_child(group)
	group.mouse_filter = MOUSE_FILTER_IGNORE
	cards.append(create_card(false))
	cards.append(create_card(true))
	rail = image(group,Rect2(0,0,13.58,1))
	tassel = image(group,Rect2(0,0,63,165.82))
	group.add_child(actions)
	actions.mouse_filter = MOUSE_FILTER_IGNORE
	layout(Vector2(1280,720))

# Tên và sao nằm trên nền mực ở đầu khung, thuộc tính trên giấy. Nút giữ nguyên chỗ và cỡ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for card in cards:
		card.box.color = Color.TRANSPARENT
		card.paper = Panel.new()
		card.box.add_child(card.paper)
		card.box.move_child(card.paper,0)
		card.paper.mouse_filter = MOUSE_FILTER_IGNORE
		card.paper.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		card.ground = kit.box("chung/khung_chi_tiet",1.0)
		card.paper.add_theme_stylebox_override("panel",card.ground)
		card.stars.drawn = [kit.image("chung/sao_vang"),kit.image("chung/sao_trong")]
		kit.write(card.title,kit.TITLE,42,kit.CREAM)
		kit.write(card.short,kit.TEXT,31,kit.CREAM)
		kit.write(card.body,kit.TEXT,34)
		card.body.add_theme_constant_override("line_separation",-TIGHT)
		for label in [card.author,card.price]:
			kit.write(label,kit.TEXT,34,kit.GOLD)
		kit.scrollbar(card.body.get_v_scroll_bar())
		for node in [card.title,card.short,card.stars,card.body,card.author]:
			node.position.x += INSET
			node.size.x -= INSET
		for node in [card.body,card.price]:
			node.size.x -= INSET
		card.line.texture = kit.image("chung/duong_ke")
		card.line.position.y = -8
		card.line.size.y = 18
		if card.worn:
			kit.write(card.worn,kit.TITLE,28,kit.CREAM)
			card.worn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			card.worn.add_theme_stylebox_override("normal",kit.box("chung/nhan_nho"))
	close.text = ""
	close.flat = true
	close_icon.texture = kit.image("chung/nut_dong")
	close_icon.position = Vector2(34,10)
	close_icon.size = Vector2(59,60)
	rail.texture = kit.upright_image("chung/cuon_nen")
	tassel.texture = kit.image("chung/day_treo")
	tassel.size.y = 229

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

func draw_card(card:Dictionary,data:Dictionary,icons:Dictionary,textures:Dictionary):
	# Font metrics differ from the original prefab. Keep its minimum heights,
	# then allow enough room for every line on either comparison card.
	card.title.text = data.name
	var extra := maxf(0,card.title.get_minimum_size().y-93.5)
	card.title.size.y = 93.5+extra
	card.stars.position.y = 122.25+extra
	card.short.position.y = 122.25+extra
	card.body.position.y = BODY_TOP+20+extra
	card.title.add_theme_color_override("font_color",data.color)
	card.stars.configure(data.units,data.quality,data.color,textures,true)
	card.short.text = data.get("short","")
	if kit:
		card.ground.ratio = (BODY_TOP+extra)/HEADER
		card.paper.queue_redraw()
	card.icon.texture = item_icon(data,icons,textures)
	var skill:bool = data.get("skill",false)
	card.backing.visible = not skill
	if kit:
		card.backing.texture = kit.image(Kit.RIMS[clampi(QUALITY.find(data.quality),0,4)])
	else:
		card.backing.texture = Region.region(textures.tooltip,Rect2(16,174,120,120)) if textures.get("tooltip") else null
	var native:Vector2 = card.icon.texture.get_size() if card.icon.texture and not skill else Vector2(100,100)
	card.icon.size = native
	card.icon.position = Vector2(727,127)-native/2
	card.footer.visible = data.get("show_bottom",true)
	if not kit:
		card.line.texture = Region.region(textures.tooltip,Rect2(16,300,498,5)) if textures.get("tooltip") else null
	card.author.text = data.author
	card.author.add_theme_color_override("font_color",tone(Color.RED if data.get("unmet",false) else Color("00ff0f")))
	card.price.text = data.price
	var footer_height := maxf(100,maxf(card.author.get_minimum_size().y,card.price.get_minimum_size().y))
	card.footer.size.y = footer_height
	card.author.size.y = footer_height
	card.price.size.y = footer_height
	var content:RichTextLabel = card.body
	if card.glide:
		card.glide.kill()
		card.glide = null
	content.clear()
	for row in data.lines:
		content.push_color(tone(Color(row[1])))
		if row.size()>2:
			var words:String = Markup.colors(row[2])
			content.append_text((kit.on_paper(words,Kit.GOLD) if kit else words)+"\n")
		else:
			content.add_text(row[0]+"\n")
		content.pop()
	# Dòng khít thì chân chữ của dòng cuối thò xuống dưới phần chữ đã tính.
	var descent := TIGHT if kit else 0
	if kit and content.get_content_height()+descent>MAX_BODY-20:
		content.add_text("\n")
	content.scroll_to_line(0)
	var height := fit_target(content.size,Vector2(0,content.get_content_height()+20+descent),Vector2(0,MAX_BODY),false,true).y
	if kit:                                                  # thẻ dài phải cuộn: đáy khung nằm giữa hai dòng, không cắt chân chữ
		for i in range(1,content.get_line_count()):
			if content.get_line_offset(i)+TIGHT>MAX_BODY-20:
				height = content.get_line_offset(i-1)+TIGHT+20
				break
	content.size.y = height-20
	card.room = content.size.y
	card.moved = 0
	card.footer.position.y = BODY_TOP+extra+height+50
	card.box.size.y = card.footer.position.y+footer_height if card.footer.visible else BODY_TOP+extra+height

# Màu thuộc tính trên giấy. Vàng thành nâu vàng chứ không thành đỏ, vì đỏ ở đây là chưa đạt yêu cầu.
func tone(color:Color) -> Color:
	return Kit.shade(color,Kit.GOLD) if kit else color

func button(item:Dictionary,sheet:Texture2D):
	var action := Button.new()
	action.text = item.label
	action.set_meta("action",item.intent.get("action",""))
	action.tooltip_text = item.label
	action.clip_text = true
	action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action.add_theme_font_size_override("font_size",26)
	if kit:
		kit.button(action,"chung/nut_nho",28)
		for state in kit.STATES:
			var plate = kit.box("chung/nut_nho",0.45)
			plate.set_content_margin_all(8)
			action.add_theme_stylebox_override(state,plate)
	elif sheet:
		var style := StyleBoxTexture.new()
		style.texture = sheet
		style.region_rect = Rect2(84,0,95,152)
		for key in ["normal","pressed","hover"]:
			action.add_theme_stylebox_override(key,style)
		action.add_theme_color_override("font_color",Color.YELLOW)
	place(actions,action,Rect2(Vector2(13.94,50+STEP*actions.get_child_count()),BUTTON_SIZE))
	action.pressed.connect(func():
		if visible and not action.is_queued_for_deletion():
			choose(item.intent))

func display(data:Dictionary,icons:Dictionary,textures:Dictionary):
	if data.is_empty():
		return
	show()
	cards[1].box.visible = not data.other.is_empty()
	draw_card(cards[0],data.main,icons,textures)
	if data.other:
		draw_card(cards[1],data.other,icons,textures)
	var skin:Texture2D = textures.get("tooltip")
	if not kit:
		close_icon.texture = Region.region(skin,Rect2(182,0,42,50)) if skin else null
		close.flat = skin!=null
		close.text = "" if skin else "Đóng"
	for child in actions.get_children():
		child.free()
	for item in data.actions:
		button(item,skin)
	actions.visible = not data.actions.is_empty()
	rail.visible = actions.visible and (skin!=null or kit!=null)
	tassel.visible = rail.visible
	if skin and not kit:
		rail.texture = Region.region(skin,Rect2(0,0,14,759))
		tassel.texture = Region.region(skin,Rect2(16,0,65,171))
	layout(size)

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
	# Retire old buttons even when close was triggered inside a pressed callback.
	for action in actions.get_children():
		actions.remove_child(action)
		action.queue_free()
	for card in cards:
		card.body.clear()
		card.icon.texture = null
		for label in [card.title,card.short,card.author,card.price]:
			label.text = ""

func choose(intent:Dictionary):
	events.append(intent)
	if intent.get("op","") not in ["enhance_item","signet_item","level_up_item"]:
		hide()
