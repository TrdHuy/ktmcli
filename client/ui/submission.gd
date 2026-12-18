extends Panel

var events := []
var heading := Label.new()
var description := Label.new()
var code := LineEdit.new()
var bag := ItemList.new()
var placed := ItemList.new()
var move := Button.new()
var detail := Label.new()
var choice := {}

func _ready():
	hide()
	size = Vector2(834,505)
	var close := Button.new()
	close.text = "Đóng"
	close.pressed.connect(hide)
	var send := Button.new()
	send.text = "Đồng ý"
	send.pressed.connect(func():events.append({"op":"submission","action":"send","gift":code.visible,"value":code.text}))
	code.placeholder_text = "GiftCode"
	heading.add_theme_font_size_override("font_size",22)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for row in [[heading,24,12,600,48],[description,24,70,780,65],[close,690,12,122,48],[send,597,432,215,54],
			[code,80,180,675,65],[bag,24,140,382,217],[placed,426,140,386,217],[move,24,432,213,54],[detail,24,367,788,61]]:
		add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	bag.item_selected.connect(select.bind(false))
	placed.item_selected.connect(select.bind(true))
	move.pressed.connect(func():
		if choice:
			events.append(choice))

func select(index:int,remove:bool):
	var list := placed if remove else bag
	detail.text = list.get_item_text(index)
	move.show()
	move.text = "Tháo xuống" if remove else "Đặt lên"
	choice = {"op":"submission","action":"remove" if remove else "put","id":list.get_item_metadata(index)}

func display(data:Dictionary):
	show()
	move.hide()
	choice = {}
	code.clear()
	code.visible = data.is_empty()
	heading.text = data.get("title","GiftCode") if data.get("title","GiftCode") else ""
	description.text = data.message if data.get("message") else ""
	detail.text = data.detail if data.get("detail") else ""
	for list in [bag,placed]:
		list.clear()
		list.visible = not code.visible
		if list.visible:
			for row in (data.bag if list==bag else data.placed):
				var i:int = list.add_item(row[0])
				list.set_item_metadata(i,row[1])
