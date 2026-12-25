# Một hộp thoại hệ thống, ui chỉ vẽ.
var key := ""                   # hộp cùng key thay nhau; close đóng hộp đang mở có key này
var close := false
var polite := false             # true: chờ tới khi không còn hộp thoại nào khác
var title := "Thông báo"
var content := ""
var ok = null                   # thao tác khi bấm; null ẩn nút, {} chỉ đóng hộp
var cancel = null
