# Trang tài khoản cần hiện.
var page := ""                  # local, email, replace, register, recover, done; rỗng là giữ trang cũ
var busy := false               # đang chờ SDK: khóa nút
var error := ""
var message := ""
var back := ""
var text := ""                  # chuỗi xác nhận tại chỗ và vị trí cần gõ
var marked := []
var seconds := 0
var address := ""
