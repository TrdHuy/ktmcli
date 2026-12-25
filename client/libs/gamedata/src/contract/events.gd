# Tin một lần. infra lấy khỏi hàng đợi của driver, mỗi tin nằm đúng trong một Frame theo thứ tự server gửi.
# Bỏ qua một Frame là mất tin, nên src/client_app.gd phải đưa mọi Frame cho game và ui.

# Chuyển động và chiến đấu
var steering := []
var casts := []
var skill_events := []
var effect_events := []
var auras := []
var hits := []
var bursts := []
var flights := []
var levels := []
var scene_marks := []
var attackers = []
var duel_result := {}
var revival := {}
# Túi đồ, nhiệm vụ, phần thưởng
var bag_events := []
var tasks := []
var progress := {}              # thanh thu thập
var rewards := []
var item_hints := []
var bonus_updates := []
var windows := []               # server mở hoặc đóng cửa sổ nhập đồ
var forge_results := []
var production := []
var profiles := []
# Trả lời và thông báo
var rejection := {}
var portal_error := ""
var tip := ""
var prompt := {}
var chat := []
var boards := []
var people := []
var challenge = null
var specials = null
var owners = null
var territory_replies := []
var welfare_reply := 0
