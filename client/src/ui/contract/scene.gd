# Dữ liệu vẽ lớp trên cảnh ở khung này. src/client_app.gd chép tham chiếu từ Scene của game, cùng tên trường.
# ui không sửa bảng nào ở đây.
#
# state giữ Dictionary để khỏi chép danh sách người chơi, hiệu ứng, đồ rơi mỗi khung hình. ui chỉ đọc các khóa này:
const STATE_KEYS := ["hero","title","town","portrait","vitals","element_icon","bar","aura","directional","skill_mode",
	"effects","progress","tasks","trial","armed","striking","stick","margin","zoom","focus","hits","loot",
	"display","elapsed","fraction","radar_debug"]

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
var can_act := true
