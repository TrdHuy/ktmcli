# Một phiếu tải. request giữ nguyên bảng game đã tạo, để game nhận ra phiếu của mình khi có kết quả.
enum Kind { ACTOR, LAYERS, SPELL, PREVIEW, WORLD_ART, OUTFIT, BONUS_LIST, BONUS_MAP, ROLLS }

var kind := Kind.ACTOR
var request := {}
# src/client_app.gd chép tiến độ từ infra trong lúc tải; chỉ BONUS_MAP dùng.
var percent := 0
var verifying := false
