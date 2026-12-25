# Ô nền cần cho khung này. Mảng thuộc game, bên nhận chỉ đọc và không giữ sang khung sau.
var map_id := 0
var ids := []        # ô chạm màn hình
var slots := []      # ô nạp sẵn quanh nhân vật
var margin := []     # ô ngoài màn hình nhưng radar cần
# Ô cần có trước khi mở màn map (slots, visible); rỗng khi không phải lúc vào map.
var entrance := {}
