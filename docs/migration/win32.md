# Xuất bản Windows 32 bit

Đặt `GODOT` và `GODOT_TPZ` trỏ tới Godot 4.7.2 và bộ template tương ứng. Chạy tại thư mục gốc của repo.

```sh
python3 scripts/export_win32.py --output out/win32/game.exe
python3 scripts/test_win32_export.py
```

Lệnh đầu xuất bản release x86 từ `main.tscn`. Giữ `game.exe` và `game.pck` cùng thư mục, cùng tên gốc. Chọn tên mới khi hai tệp đích đã tồn tại. Cấu hình mạng và tài nguyên lấy từ mã client đang theo dõi trong Git. Bản xuất chưa ký và không chứa gói dữ liệu tải sau khi mở game.

Lệnh thứ hai tạo bản riêng trong thư mục tạm, kiểm tra header PE32, kiến trúc i386, giao diện Windows GUI, phạm vi các section và cấu trúc gói PCK. Test dùng Godot Linux để mở gói, kiểm tra cảnh chính và mã phiên, loại trừ script QA. Test còn thay trường kiến trúc trên bản tạm để xác nhận bộ kiểm tra từ chối x86-64. Để đánh giá khả năng chạy thực tế, vẫn cần mở game trên Windows.
