# Chế độ khán giả (#237): client nhận đúng khung của bot và chỉ vẽ.
var active := false
var name := ""                  # tên bot đang xem
var ended := ""                 # lý do kết thúc, rỗng khi còn xem
var detail := ""
var rejoining := false          # bot đang vào lại game
var loading := {}               # frames, bytes: tiến độ nạp ảnh chụp trước khi dựng cảnh
var attributes := {}            # bảng chỉ số mới nhất server gửi cho bot
