# M3 · Lệnh đến và vòng đời kết nối

[Phạm vi M2](core-m2.md) · [Epic](https://github.com/TrdHuy/ktmcore/issues/1)

## Bộ lọc lệnh và adapter mạng

Client bebb2ce, core [19a3619](https://github.com/TrdHuy/ktmcore/commit/19a3619). KtmFrameCodec nhận các khoảng lệnh từ client. Linux Godot 4.7.2 so từng kết quả với `wire.gd` trên 65.536 ID với cả payload văn bản lẫn nhị phân. Bảng GDScript đã đối chiếu với 971 callback của Unity 67914e6 và một mở rộng GameServer qua `scripts/test_dispatch_table.py`. Các handler riêng của lệnh vẫn thuộc những bước sau.

KtmTransport sở hữu một peer tại client. Core giữ quy tắc deadline, hàng đợi và trạng thái đóng. Không chuyển ticket vào model, không ghi ticket ra log. TCP tính cả gói gửi thất bại. WebSocket chỉ tính gói gửi thành công. Chiều nhận WebSocket giữ dữ liệu hợp lệ trước lỗi và giới hạn 16 lần đọc, mỗi lần tối đa 16 KiB.

- Linux Release và ASan/UBSan đều đạt 8/8 CTest, gồm short write, timeout, chặn route sai, giới hạn hàng đợi, đọc gói cuối và EOF.
- `python3 native/smoke.py host` đạt với listener TCP/WebSocket loopback cục bộ, byte nhị phân, chặn text, đóng và timeout. Không truy cập backend thật. `scripts/test_browser_transport.py` đạt riêng với thư viện JS tham chiếu và adapter GDScript.
- Build và xuất Android hai ABI, so khớp byte với thư viện đã build. Scene thử trên thiết bị chỉ kiểm tra lọc lệnh và cấu hình, đóng, từ chối kết nối lại. Không mở socket trên thiết bị.
- `link.gd` và `browser_link.gd` còn PORTING. Bộ đếm của core hiện chỉ có phạm vi từng kết nối. Tổng nhiều phiên và thời điểm cập nhật phiên cần đối chiếu khi chuyển driver. Chưa thay kết nối của game.
