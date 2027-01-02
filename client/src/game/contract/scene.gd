# Kết quả vẽ một khung hình, đủ để ui vẽ lớp trên và infra phát tiếng.
#
# state giữ Dictionary: khoảng 50 khóa, trong đó có danh sách người chơi, hiệu ứng, đồ rơi đổi mỗi khung hình.
# Tách thành kiểu riêng buộc phải chép các danh sách đó 60 lần mỗi giây. Khóa bên ngoài được đọc ghi ở STATE_KEYS;
# khóa khác là việc riêng của game.
# bar: 8 ô kỹ năng, ô trống là {}. skill_mode: 0 tắt, 7 tự luyện công, 8 tự PK (KiemTheMobile#509).
const STATE_KEYS := [
	# HUD
	"hero","title","town","portrait","vitals","element_icon","bar","aura","directional","skill_mode","effects",
	"progress","tasks","trial","armed","striking","stick","margin","zoom","focus","hits","loot","display",
	"elapsed","radar_debug",
	# Tiếng
	"voice_owner","skill_sounds","voices","role_status","players","voice_pose","action","voice_cycle","fraction","cue","paused_model",
]

const Data = preload("../../../libs/gamedata/src/module.gd")

var state := {}
var muted := false              # nhân vật bị khóa: không phát tiếng
var generation := 0             # đổi khi cảnh dựng lại; ui bỏ nhãn của cảnh cũ
# Nhãn trên đầu và dấu trên màn hình
var actors := []                # quái, NPC đang thấy
var clips := {}
var role_rows := []             # nhãn người chơi đã tính vị trí
var vendors := {}               # gian hàng quanh nhân vật
var own_stall := ""
# Radar và bản đồ
var radar := {}
var map_tiles := {}
var map_positions := {}
var map_props := []             # [Texture2D, Rect2] cùng hệ với map_positions, xa trước gần sau; rỗng khi ô nền còn cây
var path := []                  # đường đang đi, vẽ trên bản đồ
var map_point = null            # vị trí nhân vật trên bản đồ, null khi chưa có
# Mục tiêu
var target_role := 0
var target_monster := 0
var talk_target := {}           # NPC đứng gần, cho nút nói chuyện
# Trạng thái khác
var quick_items := {}
var finding_path := false
var fighting := false
var entering := false           # cảnh map chưa đủ, còn che màn
var entry_blocker := ""         # còn thiếu gì nên chưa mở màn, cho Device.mark("blocked"); rỗng khi không che
var cue:Data.Cue = null         # lời chỉ dẫn đang hiện, null khi không có
var guide_off := true           # đã bỏ qua hướng dẫn hoặc gói không có kịch bản, cho nút trong Thiết Lập
var dojo:Data.Dojo = null       # chuỗi tân thủ, cho dòng nhiệm vụ, nút Đổi võ học và câu thoại; null khi không có
var can_act := true             # false khi đã chết hoặc bị khống chế: túi từ chối dùng, mặc, vứt đồ và báo lý do
