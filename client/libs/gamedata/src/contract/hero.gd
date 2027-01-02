# Trạng thái hiện tại của nhân vật. Khóa số trong goods, learned, relation, role_extra là khóa của giao thức.
const Dojo = preload("dojo.gd")

var local_id := 0
var vitals := {}                # level, sex, portrait, values, limits
var direction := 0
var speed := 0
var attack_speed := 0
var cast_speed := 0
var riding := false
var effects = null
# Tiền: funds là [bạc khóa, bạc, đồng, đồng khóa] để vẽ ví; money và locked là bạc và bạc khóa.
var funds := []
var money := 0
var locked := 0
var goods = null                # mọi món trong túi, trên người và trong kho
var capacity := 0
var trades = null               # nghề chế tạo
var energy := []                # tinh lực, hoạt lực
var faction := 0
var route := 0
var points := 0
var learned = null              # kỹ năng đã học
var shortcuts = ""              # chuỗi phím kỹ năng server lưu
var aura_key = ""
var auto_config := {}           # thiết lập tự đánh
var auto_role_load := 0
var display = ""                # thiết lập hiển thị server lưu
var standing = null
var wealth := 0
var prestige := 0
var honor := 0
var honors = null
var chosen := -1                # danh hiệu đang dùng
var pk_value := 0
var camp := 0
var relation := {}
var affiliation := []           # bang, chức trong bang, tộc, chức trong tộc
var role_extra := {}
var group_id := -1
var group_size := 0
var members := {}
var has_stall := false
var own_stall := ""
var duel_id := -1
var hostile := {}
var dojo:Dojo = null            # chuỗi tân thủ (KiemTheMobile#517); null khi nhân vật không ở trong chuỗi
# Tiến độ hướng dẫn của nhân vật này, infra đọc từ máy, hình dạng ở Tutorial.take_progress(). null là chưa đọc xong hoặc đang xem
# bot: không hiện hướng dẫn. {} là máy chưa có, kể cả khi file hỏng.
var guide_progress = null
var npc_states = []             # dấu nhiệm vụ trên đầu NPC
