# Trang tài khoản cần hiện. Hộp thoại đi kèm nằm ở Flow.take_dialogs().
var page := ""                  # local, email, replace, register, recover, done; rỗng là giữ trang cũ
var error := ""
var message := ""
var back := ""
var text := ""                  # chuỗi xác nhận tại chỗ và vị trí cần gõ
var marked := []
var seconds := 0
var address := ""
var submit := ""                # việc cần gửi SDK, rỗng khi không có
var fields := {}
