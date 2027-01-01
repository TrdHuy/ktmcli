extends ScrollContainer

# Four cards per row. The upper half opens the item, the lower half buys it.
# The owner reads and clears events. Each row is {"op":"pick" or "inspect","index":card}.

const Art = preload("shop_art.gd")
const Cell = preload("item_box.gd")
const Fit = preload("fit_text.gd")
const Sale = preload("sale_limit.gd")
const Kit = preload("kit.gd")
const SIDE := 320
const PAPER := 155.0                                         # phần giấy của thẻ, bên dưới là nền mực có chữ
var kit = null                                               # bộ Thủy Mặc, xem dress() của shop.gd

var grid := GridContainer.new()
var cards := []
var events := []
var item_count:int:
	get: return cards.size()

func _init():
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",20)
	grid.add_theme_constant_override("v_separation",20)
	add_child(grid)

func clear():
	for card in cards:
		grid.remove_child(card.node)
		card.node.queue_free()
	cards.clear()
	events.clear()
	scroll_vertical = 0

# Cuộn tới món của nhiệm vụ: món đó có thể nằm cuối tiệm, người mới mở ra không thấy.
func show_goal():
	if not cards.any(func(card): return card.row.get("goal",0)>0):
		return
	await get_tree().process_frame                              # lưới xếp xong mới biết chỗ của thẻ
	for card in cards:
		if card.row.get("goal",0)>0:
			ensure_control_visible(card.node)
			return

func get_item_text(index:int) -> String:
	var card:Dictionary = cards[index]
	return card.price.get_parsed_text()+(" · "+card.limit.text if card.limit.text else "")

func add_offer(row:Dictionary,item:Dictionary,textures:Dictionary,price:Dictionary):
	var index := cards.size()
	var node := Control.new()
	node.custom_minimum_size = Vector2(SIDE,SIDE)
	grid.add_child(node)
	if kit:
		var ground:Panel = kit.panel("hoat-dong/the_hang",Rect2(0,0,SIDE,SIDE),PAPER/201)
		ground.get_theme_stylebox("panel").sides = [43,201,43,43]    # chỉ kéo giãn phần nền mực
		node.add_child(ground)
	else:
		Art.picture(node,Rect2(0,0,SIDE,SIDE)).texture = Art.image(textures,"Backgorund_show")
	var buy := Button.new()
	buy.flat = kit or textures.has("shop")
	if kit:
		kit.hush(buy)
	buy.focus_mode = FOCUS_NONE
	buy.tooltip_text = item.name
	buy.pressed.connect(func():events.append({"op":"pick","index":index}))
	Art.place(node,buy,Rect2(0,155,SIDE,165))
	var icon := Cell.new()
	icon.focus_mode = FOCUS_NONE
	if kit:
		kit.cell(icon)
	icon.display(item,textures,false)
	icon.pressed.connect(func():events.append({"op":"inspect","index":index}))
	Art.place(node,icon,Rect2(100,23,120,120))
	var title := Art.caption(node,Rect2(12,164,SIDE-24,72),item.color)
	if kit:
		title.position.x += 6
		title.size.x -= 12
		kit.write(title,kit.TEXT,30,Kit.lift(item.color))
	Fit.fit(title,item.name,30 if kit else 26)
	var limit := Art.caption(node,Rect2(12,237,SIDE-24,33),Color("ff00cb"))
	var line := price_line(node,Rect2(8,272,SIDE-16,42))
	if kit:
		kit.write(limit,kit.TEXT,28,Color("ff9ae6"))
		kit.write(line,kit.TEXT,30,kit.CREAM)
	draw_price(line,"Giá: ",price,30 if kit else 26,HORIZONTAL_ALIGNMENT_CENTER,INK if kit else ORIGINAL)
	var clock:TextureRect
	if row.get("limit",-1)==3 and (kit or textures.has("shop")):
		clock = Art.picture(node,Rect2(271,10,39,43))
		clock.texture = kit.image("hoat-dong/dong_ho") if kit else Art.image(textures,"Icon_Time")
	cards.append({"node":node,"icon":icon,"buy":buy,"title":title,"limit":limit,"price":line,"clock":clock,"row":row})
	advance(index,0)

func advance(index:int,seconds:int):
	var card:Dictionary = cards[index]
	card.limit.text = Sale.caption(card.row,seconds,false)

static func price_line(parent:Control,area:Rect2) -> RichTextLabel:
	var line := RichTextLabel.new()
	line.bbcode_enabled = true
	line.scroll_active = false
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.autowrap_mode = TextServer.AUTOWRAP_OFF
	Art.place(parent,line,area)
	return line

# Dòng giá của bộ Thủy Mặc nằm trên nền mực hoặc trên giấy, màu gốc phải đổi mới đọc được.
enum {ORIGINAL,INK,PAPERED}

static func suit(color:Color,ground:int) -> Color:
	if ground==ORIGINAL:
		return color
	return Kit.lift(color) if ground==INK else Kit.shade(color,Kit.GOLD)

static func draw_price(line:RichTextLabel,caption:String,price:Dictionary,size:=26,align:=HORIZONTAL_ALIGNMENT_CENTER,ground:=ORIGINAL):
	var tint:Color = price.get("color",Color("ffdf3d"))
	var past := Color("ff0a0a")
	var font := line.get_theme_font("normal_font")
	var plain:String = caption+price.now+(" "+price.unit if price.unit else "")+(" "+price.old if price.old else "")
	var room := line.size.x-(60 if price.icon else 0)
	line.add_theme_font_size_override("normal_font_size",Fit.points(font,plain,Vector2(room,line.size.y),size,10,false))
	line.clear()
	line.push_paragraph(align)
	line.add_text(caption)
	line.push_color(suit(tint,ground))
	line.add_text(price.now+(" "+price.unit if price.unit else ""))
	line.pop()
	if price.old:
		line.add_text(" ")
		line.push_color(suit(past,ground))
		line.push_strikethrough()
		line.add_text(price.old)
		line.pop()
		line.pop()
	if price.icon:
		line.add_text(" ")
		line.add_image(price.icon,47,37,Color.WHITE,INLINE_ALIGNMENT_CENTER)
	line.pop()
