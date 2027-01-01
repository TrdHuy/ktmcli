# Server chỉ gửi bảng thuộc tính khi thay đồ hoặc được hỏi, không gửi lúc lên cấp. Hỏi ngầm khi vào game và mỗi lần lên cấp
# để biết điểm tiềm năng; câu trả lời đó không mở bảng Nhân Vật.
extends RefCounted

var level := 0
var waiting := false

func due(entered:bool,now:int) -> bool:
	if not entered:
		level = 0
		waiting = false
		return false
	if now<=0 or now==level:
		return false
	level = now
	waiting = true
	return true

# Server trả lời theo thứ tự hỏi nên câu đầu tiên đòi mở bảng là của lần hỏi ngầm.
func hush(pair:Dictionary):
	if waiting and pair[2]:
		waiting = false
		pair[2] = false
