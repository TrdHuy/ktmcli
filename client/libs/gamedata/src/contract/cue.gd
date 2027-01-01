# Một lời chỉ dẫn đang hiện cho người chơi (KiemTheMobile#437). game chọn, ui vẽ; ui không tự quyết bước nào xong.
# id đổi là sang bước khác: ui chạy lại hiệu ứng hiện. Cùng id thì nội dung không đổi.
var id := ""
var speaker := ""               # tên người dẫn chuyện; rỗng thì khung không có tên
var portrait := ""              # tên ảnh chân dung trong Assets.textures; rỗng hoặc không có thì bỏ ô chân dung
var text := ""                  # một tới ba câu, thẻ màu như hội thoại NPC
# Nơi cần chỉ, theo thứ tự ưu tiên (ui.Targets.NAMES). ui chỉ vào tên đầu tiên đang thấy được và không bị che, nên nút
# nằm trong một bảng đang đóng thì ghi nút mở bảng đó ở sau. Rỗng, hoặc không tên nào thấy được: chỉ hiện lời dẫn.
var targets := []
var gesture := ""               # tay trỏ: "tap", "hold", "drag"; rỗng thì chỉ có vùng sáng và mũi tên
var dim := false                # làm tối nhẹ ngoài vùng sáng. Không bao giờ chặn chạm; game đặt false khi đang đánh
var called := false             # thuộc lượt người chơi tự bấm nút hướng dẫn: nút phụ là "Dừng", bấm là dừng ngay, không hỏi lại
var next := false               # bước chỉ để đọc: khung có nút "Tiếp", bấm thì ra Intent guide_next
