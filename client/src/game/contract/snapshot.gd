# Ảnh chụp nhỏ cho bài kiểm và cho trang web chứa game.
var online := false
var map_id := 0
var hero := Vector2.ZERO
var facing := 0
var action := ""
var armed := false
var striking := false
var intent := Vector2.ZERO      # hướng cần điều khiển đang đẩy
var owner := -1                 # ngón đang giữ cần điều khiển
