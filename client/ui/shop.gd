extends Panel

var events := []
var rows := ItemList.new()
var heading := Label.new()
var detail := Label.new()
var buy := Button.new()
var more := Button.new()
var less := Button.new()
var offers := []
var selected := -1
var count := 1

func _ready():
	hide()
	size = Vector2(800,480)
	var close := Button.new()
	for cell in [[heading,24,16,560,46],[close,640,12,135,50],[rows,20,72,350,380],
			[detail,400,100,370,120],[less,400,242,80,54],[more,510,242,80,54],[buy,400,335,245,64]]:
		add_child(cell[0])
		cell[0].position = Vector2(cell[1],cell[2])
		cell[0].size = Vector2(cell[3],cell[4])
	heading.clip_text = true
	detail.clip_text = true
	close.text = "Đóng"
	close.pressed.connect(hide)
	rows.item_selected.connect(select)
	less.text = "−"
	more.text = "+"
	buy.text = "Xác nhận mua"
	less.pressed.connect(change.bind(-1))
	more.pressed.connect(change.bind(1))
	buy.pressed.connect(confirm)

func display(state:Dictionary):
	if state.open:
		show()
	heading.text = state.name
	rows.clear()
	offers = state.offers
	var units := ["bạc khóa","bạc","đồng","đồng khóa"]
	var unit:String = units[state.currency] if state.currency in [0,1,2,3] else "điểm"
	for row in offers:
		rows.add_item("%s · %d %s"%[row.name,row.price,unit])
	select(-1)

func select(index:int):
	selected = index
	count = 1
	refresh()

func change(step:int):
	if selected>=0 and count+step>=1 and count+step<=offers[selected].maximum:
		count += step
		refresh()

func refresh():
	buy.disabled = selected<0 or not offers[selected].exists
	less.disabled = selected<0 or count<=1
	more.disabled = selected<0 or count>=offers[selected].maximum
	if selected<0:
		detail.text = "Chọn vật phẩm"
		return
	var offer:Dictionary = offers[selected]
	detail.text = "%s\nSố lượng %d\nTổng giá %d"%[offer.name,count,count*offer.price]

func confirm():
	if selected<0 or buy.disabled:
		return
	events.append({"op":"shop","action":"buy","id":offers[selected].id,"count":count})
	rows.deselect_all()
	select(-1)
