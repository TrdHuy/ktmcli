extends Control

const Rewards = preload("res://ui/welfare_slots.gd")
var state := preload("res://ui/resource_bonus_state.gd").new()
var launch := Button.new()
var box := Panel.new()
var info := Label.new()
var awards := ItemList.new()
var bar := preload("res://ui/progress_text.gd").new()
var summary := Label.new()
var download := Button.new()
var later := Button.new()
var claim := Button.new()
var close := Button.new()
var prompt := ConfirmationDialog.new()
var notice := Label.new()
var events := []
var tasks := preload("res://ui/frame_tasks.gd").new()
var auto_close

func _ready():
	hide()
	set_process(false)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.size = Vector2(110,58)
	launch.pressed.connect(func(): box.visible = not box.visible)
	add_child(box)
	box.size = Vector2(570,480)
	box.hide()
	for row in [[close,"Đóng",460,8,98],[download,"Tải ngay",107,408,164],
			[later,"Tải sau",299,408,164],[claim,"Nhận",203,408,164]]:
		box.add_child(row[0])
		row[0].text = row[1]
		row[0].position = Vector2(row[2],row[3])
		row[0].size = Vector2(row[4],50)
	close.pressed.connect(box.hide)
	later.pressed.connect(box.hide)
	download.pressed.connect(start)
	claim.pressed.connect(request_award)
	for row in [[info,65,84],[awards,155,130],[summary,295,40],[bar,345,40]]:
		box.add_child(row[0])
		row[0].position = Vector2(24,row[1])
		row[0].size = Vector2(522,row[2])
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	awards.fixed_icon_size = Vector2i(44,44)
	add_child(notice)
	notice.hide()
	add_child(prompt)
	prompt.confirmed.connect(resolve)
	prompt.canceled.connect(dismiss)

func layout(view:Vector2):
	box.position = (view-box.size)/2
	launch.position = Vector2(view.x-308,165)
	notice.position = Vector2(view.x/2-201,58)

func receive(data,missing:Array,items:Dictionary={},icons:Dictionary={},textures:Dictionary={}):
	if not state.open(data,missing):
		if state.phase=="closed":
			dismiss()
		return
	awards.clear()
	var goods := PackedStringArray()
	for item in data.get(2,[]):
		goods.append("%d,%d"%[item.get(1,0),item.get(2,0)])
	for entry in Rewards.entries("|".join(goods),items,icons,textures):
		var index := awards.add_item(entry.label,entry.icon,false)
		awards.set_item_metadata(index,{"id":entry.id,"count":entry.count,"bound":true})
	show()
	box.show()
	refresh()

func dismiss():
	if auto_close:
		tasks.cancel(auto_close)
		auto_close = null
	state.close()
	hide()
	box.hide()
	prompt.hide()
	notice.hide()
	awards.clear()
	set_process(false)
	events.clear()

func refresh():
	launch.text = "Tải quà\n%d%%"%state.overall()
	bar.set_progress(state.percent)
	summary.text = state.summary()
	download.visible = state.phase=="ready"
	later.visible = download.visible
	claim.visible = not download.visible
	claim.disabled = state.phase!="done" or not state.can_claim
	if not state.can_claim:
		info.text = "Bạn đã nhận quà trước đó, không thể nhận thêm phần quà nữa!"
	elif state.phase=="done":
		info.text = "Tải xuống hoàn tất, bạn có thể nhận được các phần quà bên dưới. Ấn Nhận để nhận quà."
	else:
		info.text = "Để trải nghiệm tốt hơn, bạn cần tải đủ tài nguyên. Sau khi tải xong sẽ nhận được phần quà nhỏ, với mỗi nhân vật chỉ được nhận một lần duy nhất."

func request_award():
	if state.phase=="done" and state.can_claim:
		events.append({"op":"bonus_claim"})

func start():
	var action := state.next()
	if not action.is_empty():
		events.append(action)
		refresh()

func progress(token:int,value:int):
	state.progress(token,value)
	bar.set_progress(state.percent)

func finish(token:int,status:String="ok"):
	if not state.finish(token,status):
		return
	if state.phase=="ready":
		start()
		return
	refresh()
	if state.phase in ["retry","unpack"]:
		var name_label:String = state.files[state.completed].name
		var retry:bool = state.phase=="retry"
		prompt.title = "Lỗi tải tài nguyên" if retry else "Lỗi giải nén"
		prompt.dialog_text = ("Có lỗi khi tải xuống File %s, có muốn tải lại không?" if retry else "Giải nén %s bị lỗi. Hãy thử tải lại vào lần đăng nhập tiếp theo.")%name_label
		prompt.ok_button_text = "Tải lại" if retry else "Đóng"
		prompt.get_cancel_button().visible = retry
		prompt.popup_centered()
	elif not state.can_claim:
		notice.text = "Tải hoàn tất, tự động đóng khung sau 5 giây!"
		notice.show()
		auto_close = tasks.timeout(5.0)
		set_process(true)

func resolve():
	if state.phase=="retry":
		start()
	else:
		dismiss()

func _process(delta:float):
	if auto_close in tasks.advance(delta):
		dismiss()
