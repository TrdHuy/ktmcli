# Một phiếu tải. request giữ nguyên bảng game đã tạo, để game nhận ra phiếu của mình khi có kết quả.
# SCENERY: request có id của map. Kết quả có các khóa của SCENERY, rỗng là map vẽ như thường. Kết quả tới khi đã sang map khác
# hoặc đã tắt hiệu ứng thì game bỏ.
enum Kind { ACTOR, LAYERS, SPELL, PREVIEW, WORLD_ART, OUTFIT, BONUS_LIST, BONUS_MAP, ROLLS, SCENERY }
# Khóa của kết quả SCENERY và khóa của từng mục bên trong. props thành stage/contract/prop.gd, water đưa cho Water, ba mục cuối đưa cho Air.
const SCENERY := {"map":[],"props":["kind","image","box","foot","hinge"],"water":["area","mask","flow","flow_area","cells"],
	"smoke":[],"lamps":[],"petals":[]}

var kind := Kind.ACTOR
var request := {}
# src/client_app.gd chép tiến độ từ infra trong lúc tải; chỉ BONUS_MAP dùng.
var percent := 0
var verifying := false
