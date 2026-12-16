# Tích hợp với game trên nhánh #128

Bản mặc định dùng GDScript. Tùy chọn QA được đóng trong project.godot tạm bằng [runtime.py](../../native/runtime.py), không lấy qua URL hoặc từ server. Xem [hướng dẫn build](../../native/README.md). Một lần chỉ mở một kết nối đến mỗi đích. Không chạy hai socket song song để so sánh.

| Chế độ | TCP | Gói và lọc lệnh | Tìm đường |
|---|---|---|---|
| Thường | GDScript | GDScript | GDScript |
| compare | GDScript | So sánh với C++, dùng kết quả GDScript | So sánh với C++, dùng kết quả GDScript |
| native | KtmTransport trên Linux và Android | KtmFrameCodec | KtmNavigation |

Với 47d067e và ktmcore d8387ed, ghép local #128 008cf79. Linux đạt tạo vai và đăng nhập lại, kiểm cả bốn kết nối mỗi lượt. Tablet SM-X236B dùng APK d35599c1c297ef4b9de378a858f8fb93622f5e6517f64b3d016e46db02ef3ceb, kiểm hai kết nối cùng dấu xử lý lệnh theo PID, qua hai cổng 6 → 28 → 6 và đóng app. Khi chạy tablet, dùng thêm `--native-tcp --framing native --navigation --gates`. WebSocket giữ luồng cũ. Chưa nghiệm thu toàn bộ xử lý gameplay.

## Mã nguồn và bài kiểm tra

[ktmcore 1271f09](https://github.com/TrdHuy/ktmcore/tree/1271f09) đạt 69/69 bài Linux ở cả Release và ASan/UBSan. Cần ghép và kiểm tiếp các nhóm sau trước khi chuyển sang INTEGRATED.

- M4 và M5 gồm trạng thái vòng đời, vai trò, người chơi, NPC, thông báo cập nhật, túi, quan hệ và vật phẩm. Giữ PORTING cho phần trạng thái, luồng điều phối và hiển thị vẫn ở client.
- M7 đã có tính toán chọn mục tiêu, kỹ năng, tự động chiến đấu và cây kỹ năng. [Hồi quy kỹ năng 64](https://github.com/TrdHuy/ktmcore/blob/1271f09/tests/gameplay/skill_support.cpp) so cả hai thứ tự học, đóng mở lại và đổi nhánh. [Ca Godot và mã C# gốc](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7766654131). Khi tích hợp, không cộng lại phần hỗ trợ vào kết quả đã tính của display_properties.
- M8 có xử lý theo dõi nhiệm vụ, NPC, thu thập và nộp vật phẩm. M9 đã có lưới túi, chọn vật liệu, nhặt và trang bị. Vẫn cần ghép với đầu vào và hiển thị.

## Hai nguồn bổ sung ở #128

Bảng core.tsv kiểm tra chính xác các đường dẫn hiện diện trong nhánh #130. Trong 152 script dự kiến chuyển, 150 có ở nhánh gốc. Hai script mới thuộc #128 được theo dõi riêng đến khi đồng bộ nhánh.

| Nguồn trên #128 | Đích ở ktmcore | Trạng thái |
|---|---|---|
| client/infra/network/driver/result_codes.gd | include/ktmcore/protocol/result_codes.hpp | PORTING · đối chiếu 78 mã lệnh |
| client/infra/network/driver/legacy_envelope.gd | src/serialization/legacy.cpp | PORTING · kiểm định cấu hình và tiền tố, còn phụ thuộc thuật toán nền tảng |

## Thuộc tính hỗ trợ trên tooltip

Với ktmcore 487e2c7, KtmSkillSupport nhận danh sách kỹ năng đã học và các cột dữ liệu hỗ trợ. Mỗi lần gọi trả về bảng mới, không ghi kết quả vào dữ liệu học hoặc tăng chỉ số gốc. Godot ghép vào từng cấp và vẽ nội dung. Không áp dụng display_properties lần nữa cho bảng đã cộng.

| Môi trường | Kết quả |
|---|---|
| Linux, nhánh #130 | native/check_runtime.sh kiểm 190/221 qua ba lượt mở, đảo thứ tự học, đổi nhánh và kiểm hai nguồn 50/20 |
| Ghép local với #128 e849059 | Hai chế độ compare và native đều qua 30 tổ hợp mở lại ba lần, 1.104 thẻ, 6.798 mô tả. Có dấu KTM_SKILLS ở cả hai lượt |
| C++ | 76/76 trên cả Release và ASan/UBSan, gồm trường hợp hiển thị hỗ trợ, cây kỹ năng và nội dung kỹ năng |

Phần kiểm chứng tooltip dùng dữ liệu học giả lập. Không dùng kết quả này để kết luận sát thương hay xác nhận bộ kỹ năng của nhân vật thật. [Ảnh và dữ liệu so sánh](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7766654131).
