extends GridContainer

const Sale = preload("sale_limit.gd")
const Cell = preload("item_box.gd")
const Fit = preload("fit_text.gd")
const Kit = preload("kit.gd")
const PRICE_POINTS := 14
const COIN := 20
const OLD := Color("ff0a0a")
const MONEY := ["bạc khóa","bạc","đồng","đồng khóa"]

var timers := []
var item_count:int:
	get: return get_child_count()

func clear():
	timers.clear()
	set_process(false)
	for child in get_children():
		child.free()

func get_item_text(index:int) -> String:
	return get_child(index).tooltip_text

static func atlas(box:Array,textures:Dictionary) -> Texture2D:
	if not box or not textures.has("items%d"%int(box[0])):
		return null
	var image := AtlasTexture.new()
	image.atlas = textures["items%d"%int(box[0])]
	image.region = Rect2(box[1],box[2],box[3],box[4])
	return image

static func payment_icon(row:Dictionary,textures:Dictionary) -> Texture2D:
	if row.guild_cost>0:
		return null
	if row.shop.listing[11]>0:
		return atlas(row.exchange_icon,textures)
	var kind:int = row.shop.currency
	return preload("money_box.gd").sprite(kind,textures)

static func price(row:Dictionary,quantity:int=0,coupon:int=-1) -> String:
	if row.guild_cost>0:
		return "%d Bang cống"%[row.guild_cost*maxi(1,quantity)]
	if row.shop.listing[11]>0:
		return "%d %s"%[row.shop.listing[12]*maxi(1,quantity),row.exchange]
	var kind:int = row.shop.currency
	if kind<0 or kind>=MONEY.size():
		return "%d điểm"%row.price
	var amount:String = str(row.prices[coupon]*quantity) if quantity else row.display_prices[coupon]
	return "%s %s"%[amount,MONEY[kind]]

static func cost_label(parent:Control,at:Vector2,width:int) -> RichTextLabel:
	var line := RichTextLabel.new()
	line.position = at
	line.size = Vector2(width,28)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.scroll_active = false
	line.bbcode_enabled = true
	line.add_theme_font_size_override("normal_font_size",PRICE_POINTS)
	parent.add_child(line)
	return line

# paper: dòng giá nằm trên giấy của bộ Thủy Mặc, chữ to hơn và màu cho nền tối phải đổi.
static func draw_price(label:RichTextLabel,row:Dictionary,textures:Dictionary,coupon:int=-1,old:bool=true,paper:=false):
	label.clear()
	var sprite := payment_icon(row,textures)
	var reduced:bool = old and row.discount and row.guild_cost<=0 and row.shop.listing[11]<=0
	var amount := price(row,0,coupon)
	# Dòng giá chỉ cao một dòng: số dài thì thu nhỏ chữ, nếu xuống dòng sẽ mất phần cuối.
	var room := Vector2(label.size.x-(COIN if sprite else 0)-2,INF)
	label.add_theme_font_size_override("normal_font_size",
		Fit.points(label.get_theme_font("normal_font"),amount+(" "+row.old_text if reduced else ""),room,18 if paper else PRICE_POINTS,7,false))
	if sprite:
		label.add_image(sprite,COIN,0 if paper else COIN)
	label.push_color(Kit.GOLD if paper else Color("ffdf3d"))
	label.add_text(amount)
	label.pop()
	if reduced:
		label.append_text(" [s][color=#%s]%s[/color][/s]"%[(Kit.shade(OLD) if paper else OLD).to_html(false),row.old_text])

func product(row:Dictionary,textures:Dictionary) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(280,144)
	var picture := TextureRect.new()
	picture.texture = textures.get("token_"+str(row.icon))
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.position = Vector2(6,38)
	picture.size = Vector2(68,68)
	card.add_child(picture)
	add_child(card)
	# Tên gói, quà tặng và giá là số người chơi dựa vào để nạp: xuống dòng hoặc thu nhỏ, không cắt.
	var lines := PackedStringArray()
	for part in [[("★ " if row.recommended else "")+row.name,14,26],[row.hint,42,50],[row.amount,96,26]]:
		if part[0].is_empty():
			continue
		var line := Label.new()
		line.mouse_filter = MOUSE_FILTER_IGNORE
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.position = Vector2(80,part[1])
		card.add_child(line)
		line.size = Vector2(194,part[2])
		Fit.fit(line,part[0],16)
		lines.append(part[0])
	card.tooltip_text = "\n".join(lines)
	if row.recommended and textures.has("token_icon_tiencu"):
		var mark := TextureRect.new()
		mark.texture = textures.token_icon_tiencu
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		mark.size = Vector2(40,40)
		card.add_child(mark)
	return card

func offer(row:Dictionary,textures:Dictionary) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(284,100)
	add_child(card)
	if not row.exists:
		card.disabled = true
		card.modulate = Color.TRANSPARENT
		return card
	var icon := Cell.new()
	card.add_child(icon)
	icon.position = Vector2(6,10)
	icon.display(row.card,textures,false)
	var title := Label.new()
	title.mouse_filter = MOUSE_FILTER_IGNORE
	title.position = Vector2(91,2)
	card.add_child(title)
	title.size = Vector2(184,36)
	Fit.fit(title,row.name,16)
	draw_price(cost_label(card,Vector2(91,37),190),row,textures)
	card.tooltip_text = row.name+" · "+price(row)
	if row.discount:
		card.tooltip_text += " · "+row.old_text
	var limit := Label.new()
	limit.mouse_filter = MOUSE_FILTER_IGNORE
	limit.position = Vector2(91,68)
	limit.add_theme_font_size_override("font_size",13)
	card.add_child(limit)
	if row.limit==3:
		var clock := Sale.new()
		clock.start(row.duration_ms)
		timers.append([clock,limit])
		limit.text = "Thời gian "+clock.text
		set_process(true)
	else:
		limit.text = Sale.caption(row,0,true)
	var buy := Label.new()
	buy.text = "Mua"
	buy.position = Vector2(238,68)
	buy.mouse_filter = MOUSE_FILTER_IGNORE
	buy.add_theme_color_override("font_color",Color("ffdf3d"))
	card.add_child(buy)
	return card

func _process(delta:float):
	for pair in timers:
		var timer = pair[0]
		var label:Label = pair[1]
		timer.advance(delta)
		label.text = "Thời gian "+timer.text
		label.visible = timer.visible
	if timers.all(func(pair):return pair[0].timed_out):
		set_process(false)
