# Trạng thái cho bài kiểm web đọc (window.__ktmObservation). infra tự ghép số liệu nhân vật và bộ nhớ.
var scene := ""
var screens := []               # login, server-select, role-select, role-create, map-loading, dialog...
var online := false
var hero := Vector2.ZERO
var extra := {}                 # chế độ khán giả: spectator, spectatorNote, spectatorProgress, spectatorPanels, spectatorTargets, spectatorControl
