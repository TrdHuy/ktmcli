extends SceneTree

# Bảng mở sau cùng nằm trên cùng, như CanvasManager.AddUI của Unity. Kiểm bằng điểm chạm đi qua Input thật.
const View = preload("res://src/ui/view.gd")
const DIALOG := {"title":"Dã Luyện Đại Sư","body":"Cần gì?","items":[],"choices":{1:"Cường hóa vật phẩm",2:"Rời đi"},
	"selectable":false,"id":7,"npc":9}
# Các bảng server mở khi người chơi chọn một dòng của hội thoại NPC.
const FROM_NPC := ["level_up","enhance","signet","crystals","shop","trade","stalls","warehouse","submission","rounds","draw_panel"]
var ui

func _initialize():
	verify.call_deferred()

func frames(count:=3):
	for i in count:
		await process_frame

func tap(point:Vector2):
	for pressed in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform()*point
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames()

func middle(control:Control) -> Vector2:
	return control.get_global_transform()*(control.size/2)

# Đặt một nút dò lên bảng, đúng chỗ hội thoại cũng có nút, rồi chạm vào đó.
func reaches(panel:Control,point:Vector2) -> bool:
	var probe := Button.new()
	probe.toggle_mode = true
	probe.size = Vector2(40,40)
	panel.add_child(probe)
	probe.global_position = point-Vector2(20,20)
	await frames()
	await tap(middle(probe))
	var hit := probe.button_pressed
	probe.free()
	return hit

func verify():
	for size in [Vector2i(1280,720),Vector2i(2504,2256)]:
		root.size = size
		ui = View.new()
		root.add_child(ui)
		ui.startup.hide()
		ui.first_screen.hide()
		await frames()
		ui.layout(root.get_visible_rect().size)
		var home:Array = ui.layers.dynamic.get_children()
		for key in FROM_NPC:
			var panel:Control = ui.get(key)
			ui.show_dialog(DIALOG)
			await frames()
			var row:Control = ui.dialogue.content.get_child(1)
			var point := middle(row)
			panel.show()
			await frames()
			assert(await reaches(panel,point),key+" is under the dialogue")
			assert(ui.dialogue.events.is_empty() and ui.dialogue.visible,key+" let the touch through")
			# Unity sửa hội thoại đang mở tại chỗ, không đưa nó lên trên.
			ui.show_dialog(DIALOG)
			await frames()
			assert(await reaches(panel,point),key+" fell behind after the dialogue changed")
			assert(ui.dialogue.events.is_empty())
			# Đóng bảng thì hội thoại vẫn còn và dùng được ngay.
			panel.hide()
			await frames()
			await tap(point)
			assert(ui.dialogue.visible and ui.dialogue.events==[{"op":"answer","id":7,"npc":9,"choice":2}],key+" closed")
			ui.dialogue.events.clear()
			# Hội thoại mở sau một bảng thì nằm trên bảng đó.
			ui.show_dialog({"close":true})
			panel.show()
			await frames()
			ui.show_dialog(DIALOG)
			await frames()
			assert(not await reaches(panel,point),key+" covers a newer dialogue")
			panel.hide()
			ui.dialogue.events.clear()
			ui.show_dialog({"close":true})
			await frames()
			assert(ui.layers.dynamic.get_children()==home,key+" left the layers in another order")
		ui.free()
	print("PASS the newest window is on top and closing it returns to the NPC dialogue")
	quit()
