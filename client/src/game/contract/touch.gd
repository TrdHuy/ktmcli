# Một lần chạm. ui cho biết chạm vào đâu, game quyết định làm gì.
enum Where {
	WORLD,       # vào cảnh
	SKILL,       # nút kỹ năng, slot là số ô: 0–7 kỹ năng, 8 Vòng sáng
	CONTROL,     # nút hoặc bảng của ui
}

var event: InputEvent
var where := Where.WORLD
var slot := -1
