# Tích hợp ktmcore vào game

Game chỉ dùng ktmcore cho các luật đã chuyển sang C++. Không còn công tắc chế độ và không còn bản GDScript song song trong `client/`.

| Phần | Nơi giữ |
|---|---|
| Luật game, giao thức, trạng thái phiên | ktmcore, gọi trực tiếp qua các lớp `Ktm*` |
| Socket TCP | `KtmTransport` trên Linux, Android. Web dùng WebSocket của Godot |
| Hiển thị, tài nguyên, thao tác, gửi lệnh | Godot |
| So với GDScript cũ | `scripts/test_core_*.gd`, đọc bản ghim ngoài project, xem [native/README.md](../../native/README.md) |

Luật phân lớp do `scripts/architecture_gate.py` kiểm, không có ngoại lệ cho ktmcore:

- File gọi thẳng lớp `Ktm*`, không qua một file chọn chế độ dùng chung giữa các thư mục.
- Lớp nối nhận dữ liệu, không nhận hàm. Ví dụ địa hình truyền vào dưới dạng `[mask, side, extent]`, nội dung mô tả truyền bằng bảng.
- `services.gd` điều phối driver. Driver giữ giá trị chờ, `services.gd` đọc ra để lưu thiết bị và tài khoản.

Đánh đổi: không thể quay lại GDScript lúc chạy. Mọi bản build phải kèm thư viện, và CI phải build ktmcore trước khi chạy test.

Các mục dưới đây là nhật ký của giai đoạn đối chiếu, khi game còn chế độ `compare` và `native`. Lệnh `native/runtime.py` và `native/check_runtime.sh` trong đó chỉ có ở commit được ghi kèm.

## Mã nguồn và bài kiểm tra

[ktmcore 1271f09](https://github.com/TrdHuy/ktmcore/tree/1271f09) đạt 69/69 bài Linux ở cả Release và ASan/UBSan. Cần ghép và kiểm tiếp các nhóm sau trước khi chuyển sang INTEGRATED.

- M4 và M5 gồm trạng thái vòng đời, vai trò, người chơi, NPC, thông báo cập nhật, túi, quan hệ và vật phẩm. Giữ PORTING cho phần trạng thái, luồng điều phối và hiển thị vẫn ở client.
- M7 đã có tính toán chọn mục tiêu, kỹ năng, tự động chiến đấu và cây kỹ năng. [Hồi quy kỹ năng 64](https://github.com/TrdHuy/ktmcore/blob/1271f09/tests/gameplay/skill_support.cpp) so cả hai thứ tự học, đóng mở lại và đổi nhánh. [Ca Godot và mã C# gốc](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7766654131). Khi tích hợp, không cộng lại phần hỗ trợ vào kết quả đã tính của display_properties.
- M8 có xử lý theo dõi nhiệm vụ, NPC, thu thập và nộp vật phẩm. M9 đã có lưới túi, chọn vật liệu, nhặt và trang bị. Vẫn cần ghép với đầu vào và hiển thị.

## Hai nguồn bổ sung ở #128

Bảng core.tsv kiểm tra chính xác các đường dẫn hiện diện trong nhánh #130. Trong 152 script dự kiến chuyển, 150 có ở nhánh gốc. Hai script mới thuộc #128 được theo dõi riêng đến khi đồng bộ nhánh.

| Nguồn trên #128 | Đích ở ktmcore | Trạng thái |
|---|---|---|
| client/src/infra/network/driver/result_codes.gd | include/ktmcore/protocol/result_codes.hpp | PORTING · đối chiếu 78 mã lệnh |
| client/src/infra/network/driver/legacy_envelope.gd | src/serialization/legacy.cpp | PORTING · kiểm định cấu hình và tiền tố, còn phụ thuộc thuật toán nền tảng |

## Thuộc tính hỗ trợ trên tooltip

Với ktmcore 487e2c7, KtmSkillSupport nhận danh sách kỹ năng đã học và các cột dữ liệu hỗ trợ. Mỗi lần gọi trả về bảng mới, không ghi kết quả vào dữ liệu học hoặc tăng chỉ số gốc. Godot ghép vào từng cấp và vẽ nội dung. Không áp dụng display_properties lần nữa cho bảng đã cộng.

| Môi trường | Kết quả |
|---|---|
| Linux, nhánh #130 | native/check_runtime.sh kiểm 190/221 qua ba lượt mở, đảo thứ tự học, đổi nhánh và kiểm hai nguồn 50/20 |
| Ghép local với #128 e849059 | Hai chế độ compare và native đều qua 30 tổ hợp mở lại ba lần, 1.104 thẻ, 6.798 mô tả. Có dấu KTM_SKILLS ở cả hai lượt |
| C++ | 76/76 trên cả Release và ASan/UBSan, gồm trường hợp hiển thị hỗ trợ, cây kỹ năng và nội dung kỹ năng |

Phần kiểm chứng tooltip dùng dữ liệu học giả lập. Không dùng kết quả này để kết luận sát thương hay xác nhận bộ kỹ năng của nhân vật thật. [Ảnh và dữ liệu so sánh](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7766654131).

## Đồng bộ giờ tại 77a3ca1

Đối chiếu 150 đường dẫn M2–M9 trong nhánh này và hai tệp driver mới của #128. 65 đường dẫn gameplay đã có mô-đun C++ và 87 đường dẫn còn lại có ánh xạ trách nhiệm giữa thư viện và ứng dụng. Trạng thái PORTING vẫn áp dụng khi chưa kiểm chứng toàn bộ đường gọi trên client. 107/107 bài C++ đạt ở cả Release và ASan/UBSan.

| Luồng | Trước | Sau trong bản QA native |
|---|---|---|
| Xác minh thời gian và vào bản đồ | Driver tính dấu thời gian và độ lệch bằng GDScript | KtmTiming tính dấu thời gian và độ lệch cho 105, 831, 832. Driver giữ độ lệch qua kết nối lại và quản lý nhịp ping |
| Phản hồi trễ | 831 giới hạn độ trễ, 105 không giới hạn, 832 đã bù trễ | Giữ quy tắc trên. Sai vai, sai định dạng hoặc vượt ngưỡng giữ giá trị trước đó |

Linux chạy scripts/test_core_clock.gd với compare và native, gồm 768 lượt đối chiếu mỗi chế độ cùng ca biên và khởi tạo lại. APK a0191c79d026 ghép e7794f5, dùng C++ 77a3ca1 trên tablet QA. Nhật ký cùng tiến trình có KTM_CLOCK native 105, TCP hai chiều, gói tin và đường đi. Mở tổ đội, túi, qua 6 → 28 → 6 và đóng ứng dụng đạt. Chỉ xác nhận 831 và 832 bằng dữ liệu mô phỏng.

## Cây kỹ năng tại 77a3ca1

| Việc | Trước | Sau khi bật native |
|---|---|---|
| Xếp kỹ năng đồng cấp | Godot tự xếp theo cấp cần thiết | C++ theo List.Sort của Unity Mono. Đã đối chiếu 1.095 ca từ 1 đến 16.384 phần tử. Khi so sánh hai bản, ánh xạ theo ID để bấm đúng kỹ năng |
| Chọn nhánh và điểm | Godot tính điểm còn lại và các thay đổi | C++ xử lý thay đổi. Godot giữ thao tác, chi tiết kỹ năng và gửi lệnh |

Linux chạy scripts/test_core_skill_tree.gd với --catalog. Cả compare và native đạt 24 nhánh, 288 lượt kỹ năng, không có thứ tự đồng cấp khác nhau trên bộ này. Ca tổng hợp 17 kỹ năng đồng cấp có 16 vị trí cần ánh xạ. Đã kiểm thứ tự ID trong lệnh. Không gửi lệnh phân điểm cho nhân vật thật. Đã ghép cc6273d chạy APK 316756c71990 trên tablet, qua đăng nhập, tổ đội, túi và hai cổng. Chưa xác nhận giao diện cây kỹ năng trên máy thật.

## Từ đăng nhập đến cổng trên tablet · a8bee4d

Đã đồng bộ nhánh #129 tại 92d54f8. Hai tệp legacy_envelope và result_codes đã nằm trong bảng, tổng cộng 152 đường dẫn M2–M9 phía client gốc. C++ đạt 113/113 bài ở cả Release và ASan/UBSan. Bản mặc định vẫn dùng GDScript.

| Luồng | Trước | Sau khi bật native |
|---|---|---|
| Chọn máy chủ và vai | Driver tự ghép yêu cầu và kiểm phản hồi | WorldLogin quyết định cho 20, 100, 101. Entry xử lý 104–106. Giữ Wire.text, socket, nhịp đồng bộ và gửi ở host. Bỏ phản hồi cũ khi đổi vai hoặc kết nối |
| Đi cổng | GDScript kiểm điều kiện ở từng lần lấy mẫu | KtmGates xét cự ly, cấp và đích. C++ hỗ trợ cả lộ trình liên bản đồ, Godot giữ thời gian, hiển thị và gửi lệnh |
| Trang bị | Godot tính điểm và chuẩn bị dữ liệu hồ sơ | Native tính điểm và dữ liệu hồ sơ. Giao diện và thao tác giữ ở Godot |

Linux kiểm 15 ca WorldLogin, 19 ca Entry, 9.932 trang bị, 21.300 lượt kiểm liên kết và 288 lượt kỹ năng, đạt ở cả compare và native. Việc phân tích danh sách thôn 40000 vẫn do Creation đảm nhiệm. Chưa xác nhận tạo vai thật, phân điểm, thay trang bị hoặc thử mọi kiểu chuyển máy chủ.

Trên tablet QA chuyên dụng, chạy scripts/tablet_smoke.py với --core-session --native-tcp --framing native --navigation --gates --team ngoài các tham số APK và thiết bị. Script chỉ mở, chụp và đóng bảng kỹ năng. Kiểm mốc theo thứ tự trong cùng tiến trình, yêu cầu một lần thành công ở từng bước lấy danh sách, nhận nhân vật và đồng bộ. Đây là số lần xử lý thành công, không phải số gói vật lý trên mạng.

APK 5a5b7ce6d1ec đạt đăng nhập, danh sách có sẵn, chọn vai, vào map, tổ đội, túi, cây kỹ năng, đi 6 → 28 → 6 và đóng ứng dụng. Chỉ xác nhận quyết định tại cổng trên thiết bị, lộ trình nhiều bản đồ kiểm bằng dữ liệu local. 12 bài kiểm thử runner đạt.

## Mô-đun xã hội, túi đồ, nhiệm vụ và chế tạo · 9af3105

| Phạm vi | Trước | Sau khi bật native |
|---|---|---|
| Quan hệ và tổ đội | Driver tự cập nhật danh sách | C++ tạo yêu cầu và xử lý snapshot. Godot gửi, nhận và hiển thị. Đã kiểm 110 ca bạn bè và 37 ca tổ đội |
| Thư, bang hội, gia tộc | GDScript giữ trạng thái | C++ xử lý thư, danh sách, phân trang và dữ liệu nhóm. Quản trị và IO còn ở Godot |
| Nhiệm vụ 112 | Tra mã nguyên trong danh sách JSON số thực, thiếu tọa độ | Chuẩn hóa mã, trả ô (512, 186) cho NPC 6782 trên map 6. Đạt cả 8 thôn trong compare và native |
| Túi và giao dịch | Cập nhật vật phẩm, kiểm tiền và tính thuế trong Godot | Đối chiếu gói 130, 131, 163, 237, 428, chuyển kho và bày bán bằng dữ liệu thử |
| Chế tạo | GDScript kiểm nguyên liệu, tiến độ và giá | Native kiểm công thức, chặn gửi trùng và dừng khi không đủ nguyên liệu. Godot sở hữu gói gửi |

[Ảnh và kết quả](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7769692797). APK 1707f7b0bc09 tại 00f5f83 chỉ kiểm trình tự xem tổ đội và danh sách bạn bè, không kiểm gửi lời mời. Các chức năng thay đổi vật phẩm và dữ liệu nhóm chỉ kiểm local. Bản 67daaaa và 1eaad6c đã chạy smoke test riêng cho goods và crafting ở hai chế độ.

## Phạm vi tích hợp trên nhánh QA

Với 152 đường dẫn có đích ktmcore, 80 đã có đường chạy qua binding, 0 đã đối chiếu dữ liệu và 72 đang chuyển. INTEGRATED chỉ áp dụng cho phần tách sang thư viện nêu dưới đây. Một file có thể còn phần hiển thị, điều phối, gửi lệnh hoặc nhánh mặc định ở Godot. Không tính các file test hoặc adapter mới vào mẫu số. Chưa nâng lên VERIFIED.

| Bộ kiểm tra local | Phần đã nối vào game | Giới hạn |
|---|---|---|
| clock, entry, world_login, server_switch | Đồng bộ giờ, yêu cầu vào vai, kiểm phản hồi và chuyển máy chủ | Godot quản lý vòng đời socket, thời gian chờ và danh sách thôn. Đổi máy chủ kiểm bằng transport giả |
| contacts, team, groups, goods | Xử lý danh sách, trạng thái, thông báo và thay đổi vật phẩm | Host giữ UI, quyền thao tác, gửi và các lệnh quản trị còn lại |
| travel, skill_tree, tasks | Đích di chuyển, cổng, điểm kỹ năng, sổ và theo dõi nhiệm vụ | Host giữ lịch cập nhật từng khung, kết xuất và gửi |
| gear, commerce, crafting, forge | Tính điểm và giá, dựng dữ liệu trang bị, kho, công thức và yêu cầu rèn | Host giữ lựa chọn, kiểm quyền sở hữu trước gửi và thực hiện IO. Chỉ kiểm tra giao dịch bằng dữ liệu thử |
| direct, dates | Ba bản tin dùng vật phẩm, cộng điểm, thay đổi vật phẩm và trường DateTime | Host giữ schema, trường ngày ngoài miền .NET vẫn dùng bộ ghi cũ |
| pulse, welfare, lua_dialog | Nhịp kết nối, trạng thái sáu trang phúc lợi, phản hồi sự kiện, hội thoại NPC và vật phẩm | Godot giữ socket, dàn trang và gửi. Không chạy Lua trên máy khách |
| battle | Thời gian dùng kỹ năng, sắp xếp địch, đổi mục tiêu và nhịp săn quái | Kiểm theo thứ tự Mono với 17 địch cùng khoảng cách. Chưa đo chi phí trên tablet, thao tác chọn tay nằm ngoài bộ kiểm tra |
| population, actor_turns | Dựng danh sách đối tượng, đồng hồ trạng thái, choáng và thời điểm hết hạn hiệu ứng | Godot giữ thứ tự slot, hàng đợi vẽ và tài nguyên |
| goods | Xử lý thông báo thuộc tính và rèn, 6 lệnh rèn, 2 lệnh nộp đồ, yêu cầu bán và thay đổi túi, ngoại hình bản tin 137, mở và đóng cửa sổ, cập nhật nghề khi phản hồi đến trễ | Không gửi giao dịch thật. So sánh byte và thay đổi trên vai giả lập |
| draw, calendar | Trạng thái Chúc phúc và vòng quay, lịch, điều kiện và xem thưởng | Dùng đồng hồ mô phỏng. Chưa kiểm thiết bị |

Bộ kiểm tra server_switch ở 7400c4e và forge ở 953e2108 đạt compare và native trên Linux. Phần đọc thuộc tính ở 9b6c82b và lịch hiển thị sát thương ở e1019cc có test C++ riêng. Đã nối đồng hồ trạng thái theo nhóm ở cb500b21 và thứ tự địch ở c33b11df.

### Đối chiếu tại bản core a7e9d325

| Smoke Linux | Phần đã chạy bằng C++ | Phần giữ ở Godot |
|---|---|---|
| combat_frames | Đọc 45014 và 45022, cập nhật HP, buff, danh sách kỹ năng, hồi chiêu, thách đấu và danh sách người tấn công | Thông báo, hiển thị sát thương và gửi lệnh |
| welfare | Thêm giải mã 26, 50064, 50081, 50124 và 50154 bằng schema C++. Đối chiếu lại sò, vòng đấu, cầu phúc, thưởng và thẻ tháng đã nối ở fc3e9bcc | Dựng bảng, thông báo và quản lý cửa sổ |
| resource_blocks | Giải mã tệp tương thích, đếm phép xử lý cả khi bước cuối vừa đủ 262.144 phép | Đọc tệp, chờ khung hình và chuyển byte sang bộ nạp. ZIP chuyển đổi không đi qua bước này |
| spatial, travel | Tọa độ, tiếp cận mục tiêu, hướng, camera, chỉ mục bản đồ, lấy mẫu di chuyển, thể lực và theo sau | Giữ trạng thái camera, tích phân đường đi và các hàm hình học khác |

Bản QA bật compare hoặc native bằng native/runtime.py. Bản thông thường vẫn dùng GDScript. Thử với dữ liệu tổng hợp trên Linux, chưa nghiệm thu trên máy Android.

### Thông điệp và vòng đời cảnh ở 9d69820

| Nhóm | Trước | Sau |
|---|---|---|
| typed | GDScript xử lý thông điệp có kiểu | KtmProtobufCodec nhận schema từ layouts.gd. Giữ bộ ghi cũ cho dữ liệu kèm khóa ngoài schema. GDScript vẫn đọc gói tùy biến chưa khai báo |
| service_io | Godot tự phân loại HTTP, gom yêu cầu và đọc kênh thử | C++ xử lý mã phản hồi, thời hạn, lịch và phân mảnh. Kênh loopback và hàng đợi tương thích chỉ dùng trong bài kiểm thử |
| spatial | Godot cập nhật từng vật cản, độ trong của cổng và khung tư thế | C++ tính ô tương đối, chọn cổng, nhịp hiển thị và khung tư thế. Godot vẫn giữ vòng đời ảnh và nội suy bay |

Linux đạt 700 mẫu hợp đồng C# trong chế độ đối chiếu, smoke typed, entry, goods, combat_frames và welfare ở compare/native. Kiểm tra thêm test_scene_marks.gd, test_character_travel.gd và test_service_jobs.gd. Chưa thay đổi chế độ mặc định.
