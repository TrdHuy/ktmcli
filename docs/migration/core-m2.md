# M2 · Kiểm tra tương đương trước khi chuyển runtime

## Khung gói tin

- [Decoder 24fe1f7](https://github.com/TrdHuy/ktmcore/commit/24fe1f7) giữ tối đa một khung chưa hoàn chỉnh giữa các lần nhận. Trả về các gói hợp lệ trước lỗi, dừng đến khi reset nếu độ dài khai báo sai.
- [Encoder 429b469](https://github.com/TrdHuy/ktmcore/commit/429b469) nhận payload, ticks, offset và byte mặt nạ từ phía gọi. Mỗi lần encode tạo bộ đệm riêng.
- Đối chiếu Unity 67914e6, `tests/ClientBaseline/FramingTests.cs` dòng 14–123 và `PacketTests.cs` dòng 12–27. GameServer c0f5a92, `GameServer/Protocol/TCPOutPacket.cs` dòng 149–156 và `GameServer/Server/TCPManager.cs` dòng 415–429 xác định quy tắc độ dài và checksum. Đọc mã và dùng vector tổng hợp, không chạy Unity Player.
- CMake Release và Debug ASan/UBSan đều đạt 2/2 CTest. Godot 4.7.2 Linux x86_64 chạy `python3 native/smoke.py host` sau `bash native/build.sh linux`, đạt `PASS core framing parity`. Tách và ghép gói, reset, lỗi độ dài, giá trị biên, offset, ticks, UTF-8 đều so trực tiếp với `wire.gd`. Kiểm tra kết nối cũ đạt. `scripts/test_dispatch_table.py` đạt 65.536 ID, 971 callback và một mở rộng server.
- Android arm64-v8a và x86_64 build đạt. Chưa chạy codec mới trên thiết bị, iOS hoặc Web. Chưa đổi runtime. `wire.gd` giữ PORTING vì dispatch và bộ lọc thuộc M3. Probe không gửi lệnh mạng.
