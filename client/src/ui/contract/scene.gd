# Dữ liệu vẽ lớp trên cảnh ở khung này. src/client_app.gd chép tham chiếu từ Scene của game, cùng tên trường.
# ui không sửa bảng nào ở đây.
#
# state giữ Dictionary để khỏi chép danh sách người chơi, hiệu ứng, đồ rơi mỗi khung hình. ui chỉ đọc các khóa này:
# bar: 8 ô kỹ năng, ô trống là {}. skill_mode: 0 tắt, 7 tự luyện công, 8 tự PK (KiemTheMobile#509).
const STATE_KEYS := ["hero","title","town","portrait","vitals","element_icon","bar","aura","directional","skill_mode",
	"effects","progress","tasks","trial","armed","striking","stick","margin","zoom","focus","hits","loot",
	"display","elapsed","fraction","radar_debug"]

const Data = preload("../../../libs/gamedata/src/module.gd")

var state := {}
var generation := 0
var actors := []
var clips := {}
var role_rows := []
var vendors := {}
var own_stall := ""
var radar := {}
var map_tiles := {}
var map_positions := {}
var map_props := []             # [Texture2D, Rect2] cùng hệ với map_positions: bản đồ nhỏ vẽ đè lên ô nền, theo thứ tự này
var path := []
var map_point = null
var target_role := 0
var target_monster := 0
var talk_target := {}
var quick_items := {}
var finding_path := false
var fighting := false
var entering := false
var cue:Data.Cue = null         # lời chỉ dẫn cần vẽ, null thì ẩn lớp hướng dẫn
var guide_off := true           # Thiết Lập hiện "Bật lại hướng dẫn" khi true, "Bỏ qua hướng dẫn" khi false
var dojo:Data.Dojo = null       # chuỗi tân thủ, cho dòng nhiệm vụ, nút Đổi võ học và câu thoại; null khi không có
var can_act := true
