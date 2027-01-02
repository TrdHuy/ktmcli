# Một vật của map đứng chung với nhân vật: cây, tre, lau, cờ. game tạo khi nhận dữ liệu map và bỏ khi rời map; Stage chỉ đọc.
# Vị trí là pixel của map, trục Y hướng lên.

# Loại vật Stage biết vẽ. Loại lạ thì vẽ đứng yên và ghi log một lần, vì nền đã bỏ hình của nó.
# che là nhà, tường, tượng cắt từ tranh nền để che người đứng sau; che_manh là rào, cột đèn: cũng vậy nhưng quá mảnh để giấu người.
const KINDS := ["cay","tre","lau","co","che","che_manh"]
# Loại không lay theo gió.
const STILL := ["che","che_manh"]
# Loại che kín được người. Chỉ loại này mới mờ.
const COVERS := ["cay","tre","che"]
# Độ rõ của vật khi đang mờ, và thời gian chuyển giữa mờ với rõ (giây).
const FADED := 0.4
const FADE_SECONDS := 0.2

var kind := ""
var image: Texture2D = null
var box := Rect2()          # khung hình, position là góc dưới bên trái
var foot := Vector2.ZERO    # chỗ chân: xếp trước sau theo foot.y, từ đây trở xuống không lay
var hinge := -1.0           # loại co: khoảng cách từ mép trên của hình tới chỗ bắt đầu bay
var faded := false          # game đặt mỗi khung: vật đang che nhân vật của người chơi
