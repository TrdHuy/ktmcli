# M2 · Kiểm tra tương đương trước khi chuyển runtime

## Khung gói tin

- [Decoder 24fe1f7](https://github.com/TrdHuy/ktmcore/commit/24fe1f7) giữ tối đa một khung chưa hoàn chỉnh giữa các lần nhận. Trả về các gói hợp lệ trước lỗi, dừng đến khi reset nếu độ dài khai báo sai.
- [Encoder 429b469](https://github.com/TrdHuy/ktmcore/commit/429b469) nhận payload, ticks, offset và byte mặt nạ từ phía gọi. Mỗi lần encode tạo bộ đệm riêng.
- Đối chiếu Unity 67914e6, `tests/ClientBaseline/FramingTests.cs` dòng 14–123 và `PacketTests.cs` dòng 12–27. GameServer c0f5a92, `GameServer/Protocol/TCPOutPacket.cs` dòng 149–156 và `GameServer/Server/TCPManager.cs` dòng 415–429 xác định quy tắc độ dài và checksum. Đọc mã và dùng vector tổng hợp, không chạy Unity Player.
- CMake Release và Debug ASan/UBSan đều đạt 2/2 CTest. Godot 4.7.2 Linux x86_64 chạy `python3 native/smoke.py host` sau `bash native/build.sh linux`, đạt `PASS core framing parity`. Tách và ghép gói, reset, lỗi độ dài, giá trị biên, offset, ticks, UTF-8 đều so trực tiếp với `wire.gd`. Kiểm tra kết nối cũ đạt. `scripts/test_dispatch_table.py` đạt 65.536 ID, 971 callback và một mở rộng server.
- Android arm64-v8a và x86_64 build đạt. Chưa chạy codec mới trên thiết bị, iOS hoặc Web. Chưa đổi runtime. `wire.gd` giữ PORTING vì dispatch và bộ lọc thuộc M3. Probe không gửi lệnh mạng.

## Protobuf và thời gian

- [Varint và kiểu cơ bản 6cd8453](https://github.com/TrdHuy/ktmcore/commit/6cd8453), [ngày giờ 4c0c4f7](https://github.com/TrdHuy/ktmcore/commit/4c0c4f7). CTest Release và Debug ASan/UBSan đạt 3/3. Kiểm tra ranh giới 64 bit, tag, loại dữ liệu, trường lặp, độ dài không hợp lệ, scale, zigzag, MinValue và MaxValue.
- Từ thư mục gốc với môi trường của README, chạy `bash native/build.sh linux` và `python3 native/smoke.py host --contracts`. Bước có `--contracts` cần input Unity đã pin và .NET, tách khỏi CI công khai. 700/700 mẫu từ mô hình C# tại 67914e6 chạy qua GDScript và C++ đều trả đúng byte đầu vào. Có thêm 28 ca XML từ script tham chiếu. Test team, round và cooldown đạt. Build Android hai ABI đạt.
- C++ hiện đọc từng trường ở cấp ngoài, giữ dữ liệu nhúng dạng byte. Bài test trên chưa chứng minh ngữ nghĩa của mô hình lồng nhau. `proto.gd` giữ PORTING. `date_ticks.gd` đã đối chiếu hàm theo miền DateTime hợp lệ. C++ trả lỗi với đầu vào ngoài miền thay vì tạo giá trị ngày không hợp lệ. Chưa đổi luồng game.

## Mô hình lồng nhau

- [Codec 0969a53](https://github.com/TrdHuy/ktmcore/commit/0969a53) nhận khai báo kiểu và giá trị mặc định của client qua binding. Lõi không chứa tên DTO của game. Trường số, chuỗi, mảng byte, ngày giờ, kiểu lồng, trường lặp, map số nguyên, danh sách rỗng trong map và kiểm tra tag bắt buộc dùng cùng lớp đọc protobuf.
- Chạy lại `python3 native/smoke.py host --contracts` tại pin 6668eb1. Lần này 700/700 mẫu được so sánh cả giá trị giải mã từ C++ với snapshot C# và GDScript, sau đó mã hóa lại về cùng chuỗi byte. Linux CTest Release và ASan/UBSan 4/4. Android arm64-v8a và x86_64 build đạt. Đây là so sánh tại host, chưa chạy luồng game bằng codec mới. Vẫn giữ PORTING cho proto.gd do phần bao nén và các hàm phụ chưa hoàn tất.
- Các hàm mật mã do adapter nền tảng cung cấp. Đã gỡ phần tự triển khai MD5 trước khi dùng trong game.
