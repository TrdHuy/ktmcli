# Ô nền cần cho khung hình này. ids, slots, margin là mảng của game, infra chỉ đọc.
var map_id := 0
var ids := []        # ô chạm màn hình
var slots := []      # ô nạp sẵn quanh nhân vật
var margin := []     # ô ngoài màn hình nhưng radar cần
var bare := false    # xin ô nền đã bỏ cây, sau khi có kết quả SCENERY của map này
# infra trả lời ở khung này: mọi ảnh vừa đưa là ô đã bỏ cây. Chưa đủ ô, hoặc gói hỏng, thì false và ảnh là ô thường. Không trộn hai loại.
var bare_shown := false
