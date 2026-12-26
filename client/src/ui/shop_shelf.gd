extends ScrollContainer

# Four cards per row. The upper half opens the item, the lower half buys it.
# The owner reads and clears events. Each row is {"op":"pick" or "inspect","index":card}.

const Art = preload("shop_art.gd")
const Cell = preload("item_box.gd")
const Fit = preload("fit_text.gd")
const Sale = preload("sale_limit.gd")
const SIDE := 320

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

func get_item_text(index:int) -> String:
	var card:Dictionary = cards[index]
	return card.price.get_parsed_text()+(" · "+card.limit.text if card.limit.text else "")

func add_offer(row:Dictionary,item:Dictionary,textures:Dictionary,price:Dictionary):
	var index := cards.size()
	var node := Control.new()
	node.custom_minimum_size = Vector2(SIDE,SIDE)
	grid.add_child(node)
	Art.picture(node,Rect2(0,0,SIDE,SIDE)).texture = Art.image(textures,"Backgorund_show")
	var buy := Button.new()
	buy.flat = textures.has("shop")
	buy.focus_mode = FOCUS_NONE
	buy.tooltip_text = item.name
	buy.pressed.connect(func():events.append({"op":"pick","index":index}))
	Art.place(node,buy,Rect2(0,155,SIDE,165))
	var icon := Cell.new()
	icon.focus_mode = FOCUS_NONE
	icon.display(item,textures,false)
	icon.pressed.connect(func():events.append({"op":"inspect","index":index}))
	Art.place(node,icon,Rect2(100,23,120,120))
	var title := Art.caption(node,Rect2(12,164,SIDE-24,72),item.color)
	Fit.fit(title,item.name,26)
	var limit := Art.caption(node,Rect2(12,237,SIDE-24,33),Color("ff00cb"))
	var line := price_line(node,Rect2(8,272,SIDE-16,42))
	draw_price(line,"Giá: ",price)
	var clock:TextureRect
	if row.get("limit",-1)==3 and textures.has("shop"):
		clock = Art.picture(node,Rect2(271,10,39,43))
		clock.texture = Art.image(textures,"Icon_Time")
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

static func draw_price(line:RichTextLabel,caption:String,price:Dictionary,size:=26,align:=HORIZONTAL_ALIGNMENT_CENTER):
	var font := line.get_theme_font("normal_font")
	var plain:String = caption+price.now+(" "+price.unit if price.unit else "")+(" "+price.old if price.old else "")
	var room := line.size.x-(60 if price.icon else 0)
	line.add_theme_font_size_override("normal_font_size",Fit.points(font,plain,Vector2(room,line.size.y),size,10,false))
	line.clear()
	line.push_paragraph(align)
	line.add_text(caption)
	line.push_color(price.get("color",Color("ffdf3d")))
	line.add_text(price.now+(" "+price.unit if price.unit else ""))
	line.pop()
	if price.old:
		line.add_text(" ")
		line.push_color(Color("ff0a0a"))
		line.push_strikethrough()
		line.add_text(price.old)
		line.pop()
		line.pop()
	if price.icon:
		line.add_text(" ")
		line.add_image(price.icon,47,37,Color.WHITE,INLINE_ALIGNMENT_CENTER)
	line.pop()
