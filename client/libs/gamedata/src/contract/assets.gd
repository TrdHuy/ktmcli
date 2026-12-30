# Dữ liệu game và ảnh dùng chung, infra trả một lần khi nội dung sẵn sàng. game và ui giữ tham chiếu suốt đời ứng dụng
# và không sửa. Nội dung từng bảng do gói nội dung quyết định (docs/architecture.md §4), nên giữ Dictionary.
var version := ""
var textures := {}              # tên ảnh -> Texture2D
var clips := {}
var icons := {}
var items := {}
var spells := {}
var effects := {}
var symbols := {}
var upgrades := {}
var journal := {}
var tables := {}                # maps, titles, reputation, mantles, offices, rules, trades...
var visuals := {}               # factions, portraits, elements, cues, prayers, circle...
var travel := {}
var guides := {}                # kịch bản hướng dẫn, hình dạng ở game/tutorial/contract/scenario.gd; rỗng khi gói không có hoặc file hỏng
var drop_pivots := {}
