# M3 · Lệnh đến và vòng đời kết nối

[Phạm vi M2](core-m2.md) · [Epic](https://github.com/TrdHuy/ktmcore/issues/1)

## Bộ lọc lệnh và adapter mạng

Client bebb2ce, core [19a3619](https://github.com/TrdHuy/ktmcore/commit/19a3619). KtmFrameCodec nhận các khoảng lệnh từ client. Linux Godot 4.7.2 so từng kết quả với `wire.gd` trên 65.536 ID với cả payload văn bản lẫn nhị phân. Bảng GDScript đã đối chiếu với 971 callback của Unity 67914e6 và một mở rộng GameServer qua `scripts/test_dispatch_table.py`. Các handler riêng của lệnh vẫn thuộc những bước sau.

KtmTransport sở hữu một peer tại client. Core giữ quy tắc deadline, hàng đợi và trạng thái đóng. Không chuyển ticket vào model, không ghi ticket ra log. TCP tính cả gói gửi thất bại. WebSocket chỉ tính gói gửi thành công. Chiều nhận WebSocket giữ dữ liệu hợp lệ trước lỗi và giới hạn 16 lần đọc, mỗi lần tối đa 16 KiB.

- Linux Release và ASan/UBSan đều đạt 8/8 CTest, gồm short write, timeout, chặn route sai, giới hạn hàng đợi, đọc gói cuối và EOF.
- `python3 native/smoke.py host` đạt với listener TCP/WebSocket loopback cục bộ, byte nhị phân, chặn text, đóng và timeout. Không truy cập backend thật. `scripts/test_browser_transport.py` đạt riêng với thư viện JS tham chiếu và adapter GDScript.
- Build và xuất Android hai ABI, so khớp byte với thư viện đã build. Scene thử trên thiết bị chỉ kiểm tra lọc lệnh và cấu hình, đóng, từ chối kết nối lại. Không mở socket trên thiết bị.
- `link.gd` và `browser_link.gd` còn PORTING. Bộ đếm của core hiện chỉ có phạm vi từng kết nối. Tổng nhiều phiên và thời điểm cập nhật phiên cần đối chiếu khi chuyển driver. Chưa thay kết nối của game.

[CI M3a](https://github.com/TrdHuy/ktmcli/actions/runs/49740066149) tại 2b67ee3 đạt 3/3. Đã kiểm tra log Linux, macOS loopback, Android x86_64, iOS simulator và Web. [Bằng chứng tablet arm64](https://github.com/TrdHuy/ktmcore/issues/1#issuecomment-7762369637) tại bebb2ce.

## Giờ máy chủ và hàng đợi dịch vụ

Core [8646656](https://github.com/TrdHuy/ktmcore/commit/8646656) và [b2aa12c](https://github.com/TrdHuy/ktmcore/commit/b2aa12c) giữ riêng thời gian ping, đồng hồ SDK và delta của heartbeat. C++ chỉ giữ mã tham chiếu trong scheduler. Dữ liệu form, đối số listener và nội dung trả về ở adapter.

- CTest Release và ASan/UBSan đạt 10/10. Godot headless Linux đạt vòng so sánh 620 mốc thời gian, deadline debug/release, đồng bộ có giới hạn và không giới hạn, nhịp 60 giây, kết quả trả lỗi, gộp request, thứ tự và timeout. Có thử LocalChannel JSON phân mảnh, gộp và dữ liệu sai. Android build hai ABI đạt.
- `scripts/test_service_jobs.gd`, `test_sdk_http.gd`, `test_scene_idle.gd`, `test_leader.gd` đạt riêng trên bản GDScript. Chưa chuyển logic HTTPRequest bất đồng bộ, thông báo lỗi đăng nhập hoặc lấy giờ từ thiết bị sang runtime mới. Không tính các ca này là E2E.

## Phản hồi hoạt động

[4701a30](https://github.com/TrdHuy/ktmcore/commit/4701a30) giải mã ba nhóm phản hồi rounds, prayer và shells. So sánh từng dictionary với GDScript trên mẫu đủ, mẫu bị cắt, trường thừa, sai kiểu và mã lỗi. Kiểm tra thứ tự nút và cả hai nhánh thành công, thất bại. Linux headless và CTest Release, ASan/UBSan 11/11 đạt. Ba ca GDScript hiện hữu `test_rounds.gd`, `test_prayer.gd` và `test_activity_windows.gd` đạt riêng. Chưa chuyển giao diện hoặc game đang chạy.

## Thưởng và chiến đấu

- [a34b64a](https://github.com/TrdHuy/ktmcore/commit/a34b64a) xử lý cờ nhận, tiến độ thưởng theo cấp và thời gian, ngày đăng nhập, giá hiển thị. Linux headless chạy 160 mẫu hoạt động từ Unity, 893 gói trực tiếp và 700 mẫu DTO lồng nhau đạt. Bộ mẫu này dùng đầu vào riêng trên máy phát triển.
- [d44097d](https://github.com/TrdHuy/ktmcore/commit/d44097d) phân biệt sát thương đến và đi, tự đánh, bot, ID trùng, thay và gỡ buff, cập nhật hồi chiêu, ngoại lệ khi xóa hồi chiêu. Adapter giữ dictionary cũ và các trường ngoài phạm vi thay đổi. Mẫu kỹ năng đơn, hàng loạt và danh sách dùng schema do client cung cấp. Logic chọn lệnh và gán danh sách kỹ năng vào vai vẫn cần nối vào runtime.
- [520266b](https://github.com/TrdHuy/ktmcore/commit/520266b) giữ đối thủ, kết quả đọc một lần, cờ thù địch, hàng đợi người tấn công và yêu cầu tỷ thí. Adapter trả mã và tên, client giữ câu chữ bản địa hóa. Chưa hiển thị lời mời qua giao diện mới.
- CTest Release và ASan/UBSan đều đạt 12/12. Linux Godot headless đạt test_core_combat, test_scene_combat, test_sprite_buffs, test_team_contracts. Đối chiếu GDScript dùng dữ liệu tổng hợp, chưa thử giao chiến trên server.

## Túi đồ, trang bị và chế tạo

- [9d63bcb](https://github.com/TrdHuy/ktmcore/commit/9d63bcb) kiểm tra lại chủ, số lượng, vị trí, thuộc tính khóa và toàn bộ snapshot khi bán. Đối chiếu chuỗi lệnh mặc, tháo, tách và bỏ vật phẩm. Gói ngoại hình thay bản ghi trong hàng đợi hiển thị, không đổi chủ sở hữu hay sửa lịch sử.
- [ffcf4cf](https://github.com/TrdHuy/ktmcore/commit/ffcf4cf) xây trường protobuf cho lệnh rèn, giải mã kết quả và ghi nhớ nghề ứng với công thức đang chờ. Đối chiếu đủ sáu lệnh, gồm phản hồi lỗi vẫn cập nhật thuộc tính, phản hồi hủy, đến trễ và sai định dạng.
- CTest Linux và ASan/UBSan đạt 13/13. Godot headless đạt test_core_inventory, test_forge_dispatch, test_interaction_guards, test_scene_actions. Chỉ dùng dữ liệu tổng hợp, chưa gửi giao dịch lên server.
- [be64222](https://github.com/TrdHuy/ktmcore/commit/be64222) chỉ cập nhật sáu thuộc tính từ gói 428. Đối chiếu lệnh nộp vật phẩm và trang bị, 11 cửa sổ cho phép, tên lạ và tham số tách đá bị thiếu. test_core_inventory và test_submission đạt trên Linux.

## Kiểm kê khi ghép stack

CI dùng checkout merge của GitHub để build và chạy toàn bộ probe. Riêng bước kiểm kê lấy cùng một SHA nguồn cho danh sách GDScript, core.tsv và coverage.tsv. SHA phải trùng cha thứ hai của merge. Khi nhánh bên dưới bổ sung hoặc gỡ script, CI in cảnh báo và danh sách chênh lệch riêng. Lúc đồng bộ nền, phải phân công toàn bộ các file mới và làm mới liên kết Unity. Kiểm kê local vẫn xét index hiện tại.

Ở merge 6b16da5, snapshot f1f3478 kiểm kê 749 script. PR #128 thêm tám script gồm legacy_envelope, result_codes, forge_reference, decision_popup, header_slots, client_oracle, example_movement và test_example_movement. Các file này chưa được tính vào phần đã port của snapshot.

## Thẻ tháng và phúc lợi

- [abdbac3](https://github.com/TrdHuy/ktmcore/commit/abdbac3) khóa lựa chọn trong lúc chờ phản hồi thẻ tháng, xử lý lỗi và cập nhật ngày nhận. Đối chiếu lệnh sự kiện và số trường mỗi loại phản hồi vòng quay.
- [0fec122](https://github.com/TrdHuy/ktmcore/commit/0fec122) so sánh bốn nhóm phúc lợi. Khi server trả về nhiều trạng thái, giữ hành vi dùng giá trị đầu cho tất cả vị trí trả về. Thiếu dòng hoặc sai định dạng không được cập nhật một phần.
- [fd61561](https://github.com/TrdHuy/ktmcore/commit/fd61561) phân biệt cờ theo vị trí và ID, kiểm tra mốc cấp, ngày đăng nhập và thời gian online. So sánh bộ đếm quay bảy giây ở chế độ thời gian khung hình và phát lại theo timestamp.
- CTest Release và ASan/UBSan 13/13, Linux headless test_core_activity, test_activity_windows, test_query_progress, test_reward_flags đạt. Còn thiếu ghép đồng thời nhiều tab, thông báo theo ngôn ngữ, đầy đủ metadata và nối giao diện. Giữ năm file ở PORTING.

## Hội thoại và thư

- [8e23f48](https://github.com/TrdHuy/ktmcore/commit/8e23f48) kiểm tra định danh hộp thoại NPC và vật phẩm trước khi trả lời, từ chối lựa chọn cũ, giữ phần thưởng và tham số khi mã hóa. Đối chiếu dữ liệu hiển thị và byte phản hồi. Lệnh 50136 vẫn dành riêng, không kích hoạt hộp thoại. Không thực thi Lua phía client.
- [d812009](https://github.com/TrdHuy/ktmcore/commit/d812009) giữ thứ tự thư khi trùng ID, phân biệt mở lại với tải mới, xử lý đọc, nhận vật phẩm, từ chối xóa và xóa thành công. Mã lỗi được trả cho adapter, chưa nối văn bản tại UI.
- CTest Linux Release, ASan/UBSan 15/15. Godot headless test_core_dialog, test_lua_dialog, test_shop_lifetime, test_mailbox đạt. Cơ chế sinh mẫu C# vẫn dùng scripts/compare_reference.py của client. native/core_reference.py chỉ đổi script chạy trong tiến trình kiểm thử riêng.

## Bạn bè và tổ đội

- Đối chiếu tạo và xóa quan hệ, lời mời trùng, danh sách trùng ID và các dạng yêu cầu tổ đội. Tách danh sách trên cửa sổ với danh sách trực tiếp, giữ thứ tự đồng đội, cập nhật thuộc tính, vị trí, đội trưởng và thành viên rời nhóm.
- Linux Godot headless đạt test_core_social trên snapshot và bản ghép thử có serial lời mời. test_team_contracts, test_interaction_guards, test_scene_headers và CTest Release, ASan/UBSan 16/16 đạt. Chưa đối chiếu đầy đủ thông báo theo ngôn ngữ và chưa nối runtime. Hai handler giữ PORTING.

## Đường truyền trong game · 104dd47

[Hai lượt SM-X236B với game thật](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7765622443) chạy khi ghép #128 với lớp đóng và tách gói của #130, pin c32964a. Chế độ đối chiếu giữ GDScript làm nguồn kết quả, sau đó đã kiểm thử riêng chế độ dùng kết quả C++. Dấu TX và RX được đọc theo PID xuyên suốt đăng nhập và chuyển bản đồ. Chưa gỡ GDScript. Việc lọc lệnh và chuyển đổi văn bản của wire.gd còn chạy ở client.

### Phần thư viện tại 5044db4

[Thư viện và ca kiểm thử](https://github.com/TrdHuy/ktmcore/tree/5044db4/tests). Đạt 24/24 ở cả Release và ASan/UBSan trên Linux. Các số liệu sau là kết quả chạy cục bộ so với GDScript. Chưa dùng các module này để điều khiển nhân vật trên tablet.

| Phần | So sánh |
|---|---|
| Di chuyển | 2.000 đường đi nhiều đích, 1.000 mẫu tọa độ, bám mục tiêu và điểm bản đồ, 600 cấu hình tìm đường, làm mượt và thứ tự duyệt |
| Kênh và điều phối | 152 chuỗi nhận, 24 ca xử lý trong phiên, 78 mã kết quả |
| Trạng thái kho | 42 mẫu cập nhật vật phẩm và kho |
| Dữ liệu tương thích | 120 ca kiểm định cấu hình, 5 mẫu tổng hợp, thuật toán nền tảng vẫn ở adapter |

## Tìm đường · 824b1eb + ac23d4f

[Ảnh và kết quả tablet](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7766139789). Kích hoạt bằng native/runtime.py, cùng chế độ với lớp gói tin. Thêm `--navigation --gates` cho scripts/tablet_smoke.py trên nhánh #128 từ b8066a1. Dùng mốc thời gian từ lúc mở app để kiểm dấu của cả hai chiều mạng và tìm đường theo ô trên cùng PID.

- Di chuyển trong map qua hai cổng đạt cả khi so sánh và lấy kết quả C++. Đường đi giữa nhiều bản đồ mới được kiểm chứng trên Linux. Còn kiểm tra một lượt tự tìm NPC qua nhiều bản đồ trên thiết bị.
- scripts/test_core_navigation.gd so 1.200 đường trên đồ thị và 202 đường trên lưới trong mỗi chế độ. Bộ kiểm thử độc lập C++ đạt 34/34 trên cả Release và ASan/UBSan. Khi đối chiếu C# với GDExtension đã chạy 893 mẫu trực tiếp, 160 hoạt động, 700 hợp đồng dữ liệu và 28 mẫu XML.
- 14 script M6 có phần tương ứng trong thư viện. Đã so 12.820 dòng dữ liệu với Godot, trong đó hình học so sau khi làm tròn 0,01. Giữ các mục chưa nối vào game ở trạng thái đối chiếu.
- Bộ lệnh thương mại, bảng xếp hạng và định nghĩa gói đã có phần mã thuần. Có 175 mẫu kiểm giá trị mặc định, 20 mẫu bảng xếp hạng, 34 ca giao dịch và chuyển đổi bản đồ, 73 ca cửa hàng và sạp, 24 ca trạng thái đơn hàng. Chưa kiểm tra mua hàng thật.

## Giao thức, phiên và chiến đấu · d8387ed

[Kiểm thử độc lập](https://github.com/TrdHuy/ktmcore/tree/d8387ed/tests). Release và ASan/UBSan trên Linux đạt 49/49 mỗi cấu hình. Việc kiểm tra từng phần chưa thay cho tích hợp luồng game.

| Nhóm | Kiểm tra với GDScript trên Linux |
|---|---|
| M3 | 320 tổ hợp gia tộc, 1.248 tổ hợp bang hội, 28 ca kênh dịch vụ và 4 ca phúc lợi |
| M4 | 21 ca danh sách, tạo nhân vật và cổng vào, 34 ca chọn máy chủ và chuyển tuyến, 74 ca tài khoản và xác minh, 284 ca điều hướng và biểu mẫu, 25 ca khôi phục |
| M7 | 2.020 mẫu trạng thái, 1.000 lượt hiển thị sát thương, 800 lượt hiệu ứng, 1.000 lượt hỗ trợ vật phẩm, 1.024 cấu hình kỹ năng và 700 lượt tự đánh |

Chưa thay việc xác thực, xử lý trạng thái và chiến đấu trong game bằng kết quả C++. Khi chuyển server, chỉ diễn giải gói rỗng sau khi giải nén thành công.
