extends RefCounted

# Chế độ khán giả: chữ tiến độ khi nạp ảnh chụp của bot trước khi dựng cảnh.
# Hub không báo tổng kích thước, nên hiện số khung đã áp và dung lượng đã nhận.
# Số khung làm tròn nghìn để hộp thoại không vẽ lại mỗi khung hình.
static func text(loading:Dictionary) -> String:
	var frames:int = int(loading.get("frames",0))/1000*1000
	var bytes:int = int(loading.get("bytes",0))
	var size := "%.1f MB" % (bytes/1048576.0) if bytes>=104858 else "%d KB" % (bytes/1024)
	return "Đang nạp trạng thái bot… %s khung (%s)" % [group(frames),size.replace(".",",")]

static func group(value:int) -> String:
	var digits := str(value)
	var out := ""
	while digits.length()>3:
		out = "."+digits.right(3)+out
		digits = digits.left(digits.length()-3)
	return digits+out
