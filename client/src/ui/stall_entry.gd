extends HBoxContainer

const Item = preload("item_box.gd")
const Format = preload("recharge.gd")
var icon := Item.new()
var caption := Label.new()
var cost := Label.new()
var buy := Button.new()
var kit = null                                               # bộ Thủy Mặc, gán trước khi vào cây

func _ready():
	add_child(icon)
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(labels)
	for line in [caption,cost]:
		labels.add_child(line)
		line.add_theme_font_size_override("font_size",19)
		line.clip_text = true
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cost.add_theme_color_override("font_color",Color("ffdb8c"))
	add_child(buy)
	buy.text = "Mua"
	buy.custom_minimum_size = Vector2(132,54)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if kit:
		dress(kit)

func dress(next):
	kit = next
	kit.cell(icon)
	kit.write(caption,kit.TEXT,22)
	kit.write(cost,kit.TEXT,22,kit.GOLD)
	for line in [caption,cost]:
		line.add_theme_constant_override("line_spacing",0)
	kit.button(buy,"chung/nut_chinh",24)

func display(row:Dictionary,textures:Dictionary,show_buy:bool,setting_price:=false):
	var cell := {"name":row.name,"icon":row.get("icon",[]),"id":row.id,"count":row.amount,
		"unbound":not row.locked,"tier":row.get("tier",0)}
	icon.display(cell,textures,false)
	icon.quantity_visible = not setting_price
	caption.text = row.name
	var tint:Color = row.get("color",Color.WHITE)
	caption.add_theme_color_override("font_color",kit.tone(tint) if kit else tint)
	cost.text = "Số lượng %d"%row.amount if setting_price else Format.money(row.price)+" bạc"
	buy.visible = show_buy
