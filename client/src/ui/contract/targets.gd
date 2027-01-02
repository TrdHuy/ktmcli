# Tên những chỗ hướng dẫn chỉ vào được (KiemTheMobile#437). tutorial.json chỉ dùng các tên này; CI của gói nội dung đối
# chiếu với danh sách. ui tự tìm Control ứng với tên và đo vùng lúc vẽ, nên đổi bố cục không phải sửa kịch bản.
# Một chỗ coi là không thấy được khi Control ẩn, bị khóa, nằm ngoài màn hoặc bị một bảng khác che.
const NAMES := [
	# Màn chính
	"hud.stick","hud.attack","hud.skill","hud.auto","hud.mount","hud.jump","hud.portrait","hud.map","hud.quick_item",
	"hud.menu",                                 # nút đổi giữa vòng kỹ năng và các nút chức năng
	"hud.bag","hud.profile","hud.skills","hud.settings","hud.talk",
	"hud.crafting",                             # nút Kỹ Năng Sống
	# Nhiệm vụ
	"quest.main",                               # ô nhiệm vụ chính trong bảng bên trái
	"quest.tab","quest.unfold",                 # nút NV và nút mở lại bảng khi bảng đang ở tab khác hoặc đã thu
	# Hội thoại NPC
	"dialogue.quest",                           # dòng nhiệm vụ, dòng nhận hoặc dòng hoàn thành; câu hỏi thì không có
	"dialogue.answers",                         # cả vùng câu trả lời
	"dialogue.close",
	# Trong bảng
	"shop.goal","shop.more","shop.buy",         # món nhiệm vụ cần mua; nút tăng số lượng; nút mua
	"bag.goal","bag.wearable",                  # món nhiệm vụ cần dùng; món mặc được mà ô đang trống
	"item.use","item.wear",
	"profile.points","profile.confirm","skills.points","skills.confirm",
	"crafting.make",                            # nút Chế của món đang chọn
	"crafting.filters","crafting.parts",        # ô tìm và các ô lọc; cột nguyên liệu
	"crafting.refine","crafting.forge",         # nút Gia công, nút Chế tạo ở cột trái (KiemTheMobile#492)
	"crafting.trades","crafting.list",          # hàng tab nghề; danh sách công thức
	"crafting.goal",                            # dòng công thức đang chọn
	"crafting.stage","crafting.amount",         # khung giữa có món và linh trận; cụm số lần chế
	"crafting.close",
	# Chuỗi tân thủ (KiemTheMobile#517)
	"hud.dojo",                                 # nút Đổi võ học
	"dojo.factions","dojo.skills","dojo.accept", # danh sách phái; hàng chiêu; nút chính của bảng
]
