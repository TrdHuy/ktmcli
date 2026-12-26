# Kết quả xét một thao tác.
enum Action {
	IGNORE,         # không được phép lúc này, hoặc flow đã tự xử lý (ví dụ mở hộp thoại hỏi lại)
	PASS,           # chuyển tiếp op cho game hoặc infra
	START_UPDATE,   # kiểm nội dung (lần đầu hoặc thử lại)
	ANSWER_UPDATE,  # trả lời câu hỏi tải tài nguyên bằng accepted
	QUIT,           # thoát game; url khác rỗng thì mở trang cửa hàng trước
}

var action := Action.IGNORE
var op := ""
var accepted := false
var url := ""                   # chỉ lấy từ cấu hình của bản cài, không lấy từ server
var quit_after := false         # role_exit: chờ infra rời nhân vật xong rồi thoát
