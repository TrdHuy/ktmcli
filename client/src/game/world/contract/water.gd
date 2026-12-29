# Nước chảy trên nền map. Là Node2D vì tự vẽ; game add_child đúng một lần, trên Ground và dưới Stage.
# Chưa open() hoặc đã close() thì không vẽ gì. Nước là hình của chính ô nền bị kéo theo dòng, nên không có ảnh nước riêng.
@abstract
extends Node2D

# Khóa của bảng open() nhận. Vị trí là pixel của map, trục Y hướng lên.
# area là Rect2 của cả map. mask: R là độ phủ nước, G là tốc độ chảy. flow: R, G là cos, sin của hướng chảy theo ảnh (Y hướng xuống).
# Hàng đầu của hai ảnh là mép trên của map. flow_area là Rect2 mà ảnh flow phủ. cells là các Rect2 có nước.
const KEYS := ["area","mask","flow","flow_area","cells"]

# Giữ ảnh tới close(). Bảng rỗng cũng như close().
@abstract func open(water: Dictionary) -> void
@abstract func close() -> void
# Mỗi khung hình, sau Ground.render(). tiles và positions là của Ground ở khung này. origin là chỗ của điểm (0, 0) trên màn hình,
# area là vùng màn hình cần vẽ. Ô nước ngoài area, hoặc nằm trên ô nền chưa có ảnh, thì không vẽ.
@abstract func render(tiles: Dictionary, positions: Dictionary, origin: Vector2, area: Rect2, seconds: float) -> void
