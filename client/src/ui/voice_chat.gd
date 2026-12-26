extends Control

var launch := Button.new()
var panel := Panel.new()
var close := Button.new()
var record := Button.new()
var preview := Button.new()
var send := Button.new()
var prompt := preload("decision_popup.gd").new()
var events := []
var browser := OS.has_feature("web")
var available := false
var window:Control                                          # bảng Tán Gẫu dựng từ prefab, null khi dùng bảng cũ

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.text = "Ghi âm"
	launch.position = Vector2(732,413)
	launch.size = Vector2(120,48)
	launch.pressed.connect(toggle)
	add_child(panel)
	panel.hide()
	panel.position = Vector2(189,164)
	panel.size = Vector2(498,178)
	for entry in [[record,"Ghi âm",16,24,150],[preview,"Nghe lại",175,24,148],
			[send,"Gửi",332,24,150],[close,"Đóng",175,100,148]]:
		panel.add_child(entry[0])
		entry[0].text = entry[1]
		entry[0].position = Vector2(entry[2],entry[3])
		entry[0].size = Vector2(entry[4],52)
	record.toggle_mode = true
	record.toggled.connect(toggle_record)
	preview.pressed.connect(play)
	send.pressed.connect(submit)
	close.pressed.connect(ask_close)
	add_child(prompt)
	prompt.dialog.accept.pressed.connect(resolve)
	visibility_changed.connect(release_hidden)
	completed(false)

func dress(next:Control):
	window = next
	launch.hide()
	reparent(window,false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	window.hand_over(window.RECORDER,panel)
	window.press(window.VOICE).pressed.connect(toggle)
	record = window.press(window.RECORD)
	record.toggled.connect(toggle_record)
	preview = window.press(window.PLAY)
	preview.pressed.connect(play)
	send = window.press(window.VOICE_SEND)
	send.pressed.connect(submit)
	close = window.press(window.RECORDER_CLOSE)
	close.pressed.connect(ask_close)
	completed(available)

# Khung mới đổi hình micro, bảng cũ đổi chữ.
func caption(on:bool):
	if window:
		window.turn(window.RECORD,on)
	else:
		record.text = "Dừng" if on else "Ghi âm"

func toggle():
	if panel.visible:
		dismiss()
	elif browser:
		notice("Bản thử trình duyệt chưa hỗ trợ thu âm. Anh/chị có thể dùng tin nhắn chữ.")
	else:
		completed(false)
		panel.show()

func notice(text:String):
	events.append({"op":"voice_notice","text":text})

func toggle_record(on:bool):
	completed(false)
	caption(on)
	notice("Bắt đầu thu âm!" if on else "Ngừng thu âm!")
	events.append({"op":"voice_begin" if on else "voice_stop"})

func completed(ok:bool):
	available = ok
	send.disabled = not ok
	preview.disabled = not ok
	if window:
		window.rest(window.VOICE_SEND)
		window.rest(window.PLAY)

func unavailable():
	record.set_pressed_no_signal(false)
	caption(false)
	completed(false)
	notice("Không thể thu âm. Hãy kiểm tra quyền sử dụng micro.")

func play():
	if available:
		events.append({"op":"voice_preview"})

func submit():
	if available:
		events.append({"op":"voice_send"})
		dismiss()
	else:
		prompt.notice("Không có đoạn thu âm nào, không thể gửi đi!")

func resolve():
	if prompt.confirmed().get("action")=="discard":
		dismiss()

func ask_close():
	if available:
		prompt.confirm("Thông báo","Tin nhắn vẫn chưa được gửi đi, xác nhận đóng khung?",{"action":"discard"})
	else:
		dismiss()

func release_hidden():
	# Closing the chat also stops playback started by a received voice link.
	if not is_visible_in_tree():
		dismiss()

func dismiss():
	panel.hide()
	prompt.close()
	record.set_pressed_no_signal(false)
	caption(false)
	completed(false)
	events.append({"op":"voice_release"})
