# Một việc tải theo sự kiện. request giữ Dictionary: game đưa nguyên phiếu của nó và nhận lại đúng phiếu đó.
enum Kind {
	ACTOR,       # resource, direction, motion -> khung hình quái, NPC
	LAYERS,      # phiếu trang phục -> các lớp ảnh người chơi
	SPELL,       # id, phase, direction (hoặc name khi phase là Cast) -> khung hình, âm thanh chiêu
	PREVIEW,     # id -> {"image": Texture2D} ảnh bản đồ nhỏ
	WORLD_ART,   # -> ảnh bản đồ thế giới
	OUTFIT,      # -> bộ trang phục tùy chọn
	BONUS_LIST,  # maps -> {"missing": [...]} bản đồ chưa tải của phần thưởng
	BONUS_MAP,   # id -> {"outcome": String} tải một bản đồ, có tiến độ
	ROLLS,       # rows -> mã món -> chỉ số ngẫu nhiên giải từ chuỗi của server
	SCENERY,     # id -> lớp tách rời của map, khóa SCENERY; rỗng khi map không có, tải lỗi hoặc gói hỏng
}
# Khóa của kết quả SCENERY và khóa của từng mục bên trong, giống Load.SCENERY của game. Nghĩa từng khóa ở
# content/contract/map_layers.gd.
const SCENERY := {"map":[],"props":["kind","image","box","foot","hinge"],"water":["area","mask","flow","flow_area","cells"],
	"smoke":[],"lamps":[],"petals":[]}

var kind := Kind.ACTOR
var request := {}
# infra cập nhật trong lúc chạy; chỉ BONUS_MAP dùng.
var percent := 0
var verifying := false
