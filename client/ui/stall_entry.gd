extends HBoxContainer

const Item = preload("res://ui/item_box.gd")
const Format = preload("res://ui/recharge.gd")
var icon := Item.new()
var caption := Label.new()
var cost := Label.new()
var buy := Button.new()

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

func display(row:Dictionary,textures:Dictionary,show_buy:bool,setting_price:=false):
	var cell := {"name":row.name,"icon":row.get("icon",[]),"id":row.id,"count":row.amount,
		"unbound":not row.locked,"tier":row.get("tier",0)}
	icon.display(cell,textures,false)
	icon.quantity_visible = not setting_price
	caption.text = row.name
	caption.add_theme_color_override("font_color",row.get("color",Color.WHITE))
	cost.text = "Số lượng %d"%row.amount if setting_price else Format.money(row.price)+" bạc"
	buy.visible = show_buy
