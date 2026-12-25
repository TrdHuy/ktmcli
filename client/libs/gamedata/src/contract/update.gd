# Tải nội dung lúc khởi động. phase: idle, checking, confirm, "loading <gói>", config, ready, error, cancelled.
var phase := "idle"
var version := ""
var reason := ""                # vì sao lỗi: app_update, missing_pack, pack_exhausted, loading_image, browser_storage...
var percent := 0
var progress := {}              # số đo tải xuống, đã tính sẵn để vẽ
var app := 0
var background = null           # Texture2D nền màn khởi động
var hint := ""                  # chữ kèm khi phải cập nhật ứng dụng
var message := ""
var minimum := 0
var attempts := 0
var response_code := 0
var pack_retry := {}            # attempt, limit; rỗng khi không thử lại
var archive_error := false
var opening_zip := false
var web_retry := false
