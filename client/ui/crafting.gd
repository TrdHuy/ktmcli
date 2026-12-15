extends Control

var launch := Button.new()
var panel := Panel.new()
var events := []
var menus := []
var list := ItemList.new()
var ingredients := Label.new()
var summary := Label.new()
var experience := preload("res://ui/progress_text.gd").new()
var progress := preload("res://ui/progress_text.gd").new()
var once := Button.new()
var all := Button.new()
var stop := Button.new()
var close := Button.new()

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.text = "Chế tạo"
	launch.position = Vector2(1190,180)
	launch.size = Vector2(86,45)
	launch.pressed.connect(action.bind("open",1))
	add_child(panel)
	panel.size = Vector2(950,556)
	panel.hide()
	var tab := OptionButton.new()
	tab.add_item("Thu thập",1)
	tab.add_item("Chế tạo",0)
	panel.add_child(tab)
	menus.append(tab)
	for i in 3:
		var menu := OptionButton.new()
		menus.append(menu)
		panel.add_child(menu)
	for i in 4:
		menus[i].position = Vector2(18+i*202,14)
		menus[i].size = Vector2(192,48)
		menus[i].item_selected.connect(changed.bind(i))
	list.item_selected.connect(pick)
	ingredients.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	close.text = "Đóng"
	once.text = "Chế"
	all.text = "Chế tất cả"
	stop.text = "Dừng"
	for entry in [[close,834,14,98,48],[summary,18,77,584,42],[experience,608,78,317,34],[list,18,123,398,405],[ingredients,437,123,490,248],[progress,437,386,488,35],[once,437,450,144,59],[all,600,450,156,59],[stop,781,450,144,59]]:
		var control:Control = entry[0]
		panel.add_child(control)
		control.position = Vector2(entry[1],entry[2])
		control.size = Vector2(entry[3],entry[4])
	close.pressed.connect(action.bind("close",0))
	once.pressed.connect(action.bind("once",0))
	all.pressed.connect(action.bind("all",0))
	stop.pressed.connect(action.bind("stop",0))

func action(op:String,id:int):
	events.append({"op":"production","action":op,"id":id})

func changed(index:int,depth:int):
	action(["tab","category","kind","level"][depth],menus[depth].get_item_id(index))

func pick(index:int):
	action("select",list.get_item_metadata(index))

func refresh(data:Dictionary,depth:int):
	if depth==0:
		menus[0].select(1-data.gene)
	for i in range(depth,3):
		var menu:OptionButton = menus[i+1]
		menu.clear()
		var choices:Dictionary = [data.categories,data.kinds,data.levels][i]
		for key in choices:
			menu.add_item(choices[key],key)
		menu.add_item(["Chọn nghề","Loại chế","Cấp sản phẩm"][i])
		menu.select(menu.item_count-1)
		menu.disabled = choices.is_empty()
	list.clear()
	ingredients.text = ""
	for key in data.recipes:
		var index := list.add_item(data.recipes[key])
		list.set_item_metadata(index,key)

func update_status(status:Dictionary):
	summary.text = status.get("summary",status.text)
	experience.experience(status.get("experience",-1),status.get("threshold",0))
	progress.set_progress(status.percent)
	close.disabled = status.pending
	once.disabled = not status.ready
	all.disabled = not status.ready
	stop.disabled = not status.automatic
	for menu in menus:
		menu.disabled = status.pending or menu.item_count<=1
	list.mouse_filter = MOUSE_FILTER_IGNORE if status.pending else MOUSE_FILTER_STOP
