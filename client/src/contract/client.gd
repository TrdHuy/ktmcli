# Toàn bộ game dưới dạng một Node. app/main.gd chỉ tạo và add_child; mọi việc còn lại tự chạy theo khung hình.
@abstract
extends Node

const Snapshot = preload("snapshot.gd")

# Trạng thái nhìn từ ngoài, cho bài kiểm của app/ và client/tests/. Không lấy tin khỏi hàng đợi nào.
@abstract func snapshot() -> Snapshot
