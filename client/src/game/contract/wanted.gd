# Ô nền cần cho khung này. Mảng thuộc game, bên nhận chỉ đọc và không giữ sang khung sau.
var map_id := 0
var ids := []        # ô chạm màn hình
var slots := []      # ô nạp sẵn quanh nhân vật
var margin := []     # ô ngoài màn hình nhưng radar cần
var bare := false    # xin ô nền đã bỏ cây, sau khi có kết quả SCENERY của map này
# src/client_app.gd chép từ infra trước draw() của cùng khung: mọi ảnh vừa đưa là ô đã bỏ cây. Chưa đủ ô, hoặc gói hỏng, thì false và ảnh là ô thường. Không trộn hai loại.
var bare_shown := false
# Ô cần có trước khi mở màn map (slots, visible); rỗng khi không phải lúc vào map.
var entrance := {}
