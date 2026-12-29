extends RefCounted
# Số bản và mã commit ngắn để tester ghi vào ticket (KiemTheMobile#313). stamp() trong scripts/release/release.py ghi SETTING
# vào project lúc đóng gói. Chạy thẳng từ mã nguồn thì không có, và ở đây nói rõ như vậy.
const SETTING := "application/config/version"

static func text() -> String:
	var version:String = str(ProjectSettings.get_setting(SETTING,""))
	return "Bản "+version if version else "Bản chạy từ mã nguồn"
