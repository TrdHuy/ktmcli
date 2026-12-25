# Cách mở game.
var origin := ""
var app_version := 0
# false: đang hỏi về mạng, chờ Verdict.START_UPDATE rồi mới kiểm nội dung.
var update_now := true
# true: chế độ khán giả. src/client_app.gd bật Game.watch() và Ui.read_only() trước khi kiểm nội dung,
# rồi gọi Connection.watch(route, ticket) khi đã mở nội dung.
var spectate := false
var watch_route := ""
var watch_ticket := ""
