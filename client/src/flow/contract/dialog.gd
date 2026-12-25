# Một hộp thoại hệ thống.
var key := ""                   # hộp cùng key thay nhau; close đóng hộp đang mở có key này
var close := false
var polite := false             # true: chờ tới khi không còn hộp thoại nào khác
var title := "Thông báo"
var content := ""
# Thao tác {"op": ..., ...} khi bấm. null: ẩn nút. {}: chỉ đóng hộp.
var ok = null
var cancel = null
