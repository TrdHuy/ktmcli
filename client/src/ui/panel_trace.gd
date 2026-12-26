# Nhật ký đóng mở bảng cho bản QA; scripts/tablet_smoke.py chờ đúng các dòng này. Chỉ ghi việc đóng mở, không ghi nội dung
# chat hay người nhận.
extends RefCounted

static func connect_to(view):
	var picker = view.profile.picker
	watch(view.chat.panel,"QA_CHAT")
	watch(view.profile.panel,"QA_PROFILE")
	watch(picker,"QA_PICKER")
	picker.scroll.get_v_scroll_bar().value_changed.connect(func(offset):
		if offset>0 and picker.is_visible_in_tree():
			print("QA_PICKER_SCROLLED"),CONNECT_ONE_SHOT)

static func watch(panel:Control,label:String):
	panel.visibility_changed.connect(func():
		print(label,"_OPEN" if panel.is_visible_in_tree() else "_CLOSED"))
