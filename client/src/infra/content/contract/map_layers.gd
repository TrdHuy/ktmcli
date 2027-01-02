# Lớp tách rời của map đang mở (gói layers.zip, không bắt buộc): ô nền đã bỏ cây, vật lay, nước, chỗ đặt khói, đèn, hoa.
# Chỉ infra gọi. Thiếu gói, tải lỗi hay gói hỏng thì trả rỗng, ghi log SCENERY_FALLBACK, và map vẽ bằng images.zip như thường;
# không bao giờ làm hỏng việc vào map. Giải nén ở luồng nền, mỗi khung hình đưa nhiều nhất một ảnh lên GPU.
@abstract
extends RefCounted

# Số "ban" trong effects.json mà client đọc được. Số khác thì coi như không có gói.
const FORMAT := 1
# Vượt mức này thì bỏ cả gói: số vật lay, và tổng điểm ảnh của chúng (16 triệu điểm là 64 MB RGBA).
const MAX_PROPS := 256
const MAX_PIXELS := 16777216
# Khóa của bảng open() trả, và khóa của từng mục bên trong. Mọi vị trí là pixel của map, trục Y hướng lên, gốc ở góc dưới bên trái
# như Ground.
#   map     mã map
#   props   Array vật lay. kind là loại ghi trong gói (cay, tre, lau, co, che), giữ nguyên chữ;
#           riêng che có dấu "ro" trong gói thì là che_manh. box là Rect2, position là góc dưới bên trái.
#           foot là chỗ chân. hinge là khoảng cách từ mép trên của hình tới chỗ bắt đầu bay, chỉ loại co có, vật khác là -1.
#           image là Texture2D có mipmap
#   water   rỗng khi map không có nước. area là Rect2 của cả map. mask là ảnh R: độ phủ nước, G: tốc độ chảy. flow là ảnh R, G: cos, sin
#           của hướng chảy theo ảnh (Y hướng xuống). Hàng đầu của hai ảnh là mép trên của map. flow_area là Rect2 mà flow phủ.
#           cells là Array các Rect2 có nước, đã bỏ ô chỉ có lá
#   smoke   PackedVector2Array, chỗ nhả khói
#   lamps   PackedVector2Array, chỗ đặt quầng đèn
#   petals  PackedVector3Array, chỗ rơi cánh hoa: x, y, bán kính
const KEYS := {"map":[],"props":["kind","image","box","foot","hinge"],"water":["area","mask","flow","flow_area","cells"],
	"smoke":[],"lamps":[],"petals":[]}

# Tải nếu máy chưa có, kiểm, đọc hết phần ngoài ô nền. Dùng await. Bảng thuộc bên gọi, trả một lần, không giữ lại.
# close() hoặc open() map khác trong lúc chờ thì lần chờ này trả rỗng.
@abstract func open(id: int) -> Dictionary
# Mã ô nền có trong gói. Ô không có ở đây thì không có gì để bỏ, dùng ô của Library.
@abstract func tile_ids() -> Array
# Mã ô -> Texture2D, ids và margin chỉ gồm mã trong tile_ids(); margin là các ô sát màn hình, thiếu cũng được.
# Lần đầu giải nén ở luồng nền và trả rỗng tới khi đủ ô, để không đứng hình. Đã đủ một lần thì ô mới vào màn hình được giải nén ngay
# trong khung như Library, không quay lại rỗng. Gói hỏng thì rỗng tới khi open() lại.
@abstract func tiles(ids: Array, margin: Array) -> Dictionary
# Rời map, đổi map, hoặc game thôi hỏi: đóng gói và bỏ ảnh ô nền.
@abstract func close() -> void
