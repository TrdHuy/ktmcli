# Theo dõi port theo thư mục Unity

[Xem các khác biệt hành vi đã đối chiếu giữa Godot và Unity](behavior-differences.md).

[Theo dõi nghiệm thu tại Epic #3](https://github.com/TrdHuy/ktmcli/issues/3). Dùng SHA của Client trong `scripts/inputs.py`. Chạy từ thư mục gốc, với Python 3.12 và `INPUT_ROOT` như trong [hướng dẫn build](../../README.md).

```bash
python3 scripts/test_migration.py
python3 scripts/migration.py --compare origin/dev_v0.1
```

Lệnh thứ hai đọc Git tree của checkout Client, ghi một dòng cho từng đường dẫn vào `out/migration/inventory.tsv` và trả lỗi nếu có chênh lệch. Cập nhật remote ref trong checkout Client trước khi so sánh. Dùng `--require-complete` để chặn kết luận hoàn thành nếu còn file C# mở. Đây là kiểm tra hồ sơ, QA vẫn phải đối chiếu hành vi và rà dữ liệu ngoài C#.

[coverage.tsv](coverage.tsv) lưu những file đã có người rà. Đường dẫn không có dòng tương ứng tự nhận TODO, kể cả file mới khi nâng mốc. Dùng blob Git của từng file để phát hiện nội dung thay đổi. Cột target ghi điểm vào chính. PR mô tả các module liên quan và phần chưa port. Giữ nguyên một dòng mỗi file nguồn. Không commit bản xuất đầy đủ hay mã Unity.

| Trạng thái | Ý nghĩa |
|---|---|
| TODO | Chưa có đối chiếu |
| PARTIAL | Đã port một phần hoặc mới có hành vi tương tự trong PoC |
| PORTED | Đã triển khai và có kiểm thử, đang chờ nghiệm thu |
| VERIFIED | Đã merge và QA xác nhận tương đương |
| REPLACED | Thành phần thay thế được xác nhận tương đương |
| EXCLUDED | Chủ dự án duyệt loại trừ, báo riêng khi tính tiến độ |

[partial.tsv](partial.tsv) ghi phần đã có và phần còn lại của từng file PARTIAL. Trang tiến độ đọc tệp này theo commit. Khi một file đổi trạng thái trong `coverage.tsv`, xóa dòng của file đó.

Ba trạng thái cuối cần liên kết tới kết quả review hoặc quyết định. Script chỉ kiểm tra cấu trúc và liên kết, không tự cấp trạng thái nghiệm thu.

## Khai báo delegate đã duyệt loại trừ

Chủ dự án [duyệt riêng GHandler.cs](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7762373197) tại Unity `67914e6`. Hai kiểu ở dòng 13 và 20 trong `FSPlay.GameEngine.Logic` không có nơi sử dụng trong mã C#. `GSprite.cs` dòng 53 và 133 dùng kiểu riêng của `FSPlay.GameEngine.Sprite`. Sự kiện thay đổi tọa độ vẫn thuộc phạm vi port.

## Các khai báo rỗng đã duyệt loại trừ

Đã kiểm tra thân lớp ở mốc `67914e664`. Bốn tệp này chỉ khai báo lớp `partial`, không có trường hoặc phương thức. Chủ dự án đã [duyệt loại trừ 5 tệp](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7746755396) lúc 00h44 ngày 16/12/2026, gồm bốn lớp này và tệp có hàm Apply() rỗng. Việc duyệt chỉ áp dụng cho từng tệp bên dưới, các tệp khác cùng lớp vẫn được rà riêng.

| Nhóm | Tệp Unity | Dòng đã kiểm tra |
|---|---|---|
| M7 | `Network/KT_TCPHandler.cs` | 6–9 |
| M7 | `Network/KT_TCPHandler_Activity.cs` | 15–18 |
| M9 | `Control/Component/Map/Map_Event.cs` | 12–15 |
| M10 | `Logic/Global/KTGlobal_Shop.cs` | 11–14 |
| M10 | `Logic/Settings/KTAutoAttackSetting_Executor.cs` | 17–20 |

Đường dẫn tính từ `Assets/Scripts/FSPlay/KiemVu/`. Hai lệnh hoạt động 50072 và 50135 đi qua `KT_TCPHandler_SpecialEvents.cs`. [Kiểm thử giao thức](../../client/tests/activity_results.gd) bao gồm phản hồi bị chia nhỏ.

`Logic/Settings/KTAutoAttackSetting_Executor.cs:17–20` chỉ có hàm `Apply()` rỗng. Đường thực thi cài đặt đi qua gói 104 và thao tác lưu 50015, xem [kiểm thử tự đánh](../../client/tests/auto_settings.gd).

## Thành phần chờ xác nhận phạm vi

- Chạy `python3 scripts/component_usage.py` với cùng `INPUT_ROOT` để ghi `out/migration/component-usage.tsv`. Ở mốc `67914e664`, chưa tìm thấy tên lớp độc lập hoặc GUID ngoài tệp nguồn của 9 thành phần trong `Utilities/UnityComponent/`. Gồm `AnimatedSprite`, `FadeAnimation`, `FitCollider2D`, `ForceRebuildUILayout`, `LockRotation`, `LockZ`, `SpriteTransition`, `SpriteZoom` và `SwingSprite`. Kiểm tra đối chứng tìm thấy `FPSCounter` trong `MainGame.unity`.
- Phạm vi dò gồm C#, prefab, scene, asset, XML và asmdef của client. Tên tạo động, DLL và gói ngoài có thể có tham chiếu khác. Các tệp trên vẫn ở TODO chờ kết luận. [Kiểm thử bộ dò](../../scripts/test_component_usage.py) phân biệt `AnimatedSprite` với `UIAnimatedSprite`.

## Cấu hình địa chỉ máy chủ

Client lấy mọi địa chỉ từ **một URL gốc** (origin), giống `Version.xml` trong Unity. Muốn đổi từ tunnel local sang QA LAN hay production thì chỉ đổi URL này và tệp `session.json` đặt cạnh `catalog.json`; không phải sửa code.

| Nguồn origin, theo thứ tự ưu tiên | Cách đặt |
|---|---|
| Tham số dòng lệnh khi chạy desktop | `-- --ktm-origin=http://192.168.1.175:42980/` |
| Ghi vào APK lúc đóng gói | `KTM_ORIGIN=https://cdn.example.vn/ktm/ bash scripts/package.sh` |
| Mặc định | `http://127.0.0.1:41980/`, dùng với `adb reverse` và các script test hiện có |

Origin chỉ nhận `http` hoặc `https`, không có tài khoản, query hay fragment. Origin sai thì client báo lỗi tải, không tự quay về server khác.

`session.json` tại origin:

| Khóa | Ý nghĩa |
|---|---|
| `sdk_url` | URL đầy đủ của dịch vụ tài khoản (`LoginSDK.aspx`, `VerifyAccount.aspx`, `GetServerList.aspx`…). Không có thì dùng `sdk_port`. |
| `sdk_port` | Cổng dịch vụ tài khoản, cùng host và scheme với origin. |
| `game_host` | Host hoặc IP GameServer. Không có thì dùng host của origin. Hỗ trợ tên miền, IPv4, IPv6 dạng `[::1]`. |
| `direct_servers` | `true` thì nối thẳng tới IP và cổng của từng máy chủ trong `GetServerList.aspx`, kể cả khi chuyển liên máy chủ. Địa chỉ chuyển tiếp đã cấu hình vẫn được ưu tiên. Bản Web bỏ qua khóa này. |
| `recharge_url` | Trang nạp tiền mở ra khi thiếu Xu. Phải là `https`, riêng địa chỉ IP trong mạng thử được dùng `http`. Không có thì client chỉ báo chưa cấu hình. |
| `game_port`, `forwards`, `cross_forwards` | Cổng GameServer và cổng theo từng máy chủ như trước. |
| `login_marker`, `verify_marker` | Giữ nguyên như trước. |

Ví dụ production chỉ cần: origin `https://cdn.example.vn/ktm/` và `session.json` có `"sdk_url":"https://sdk.example.vn/"`, `"game_host":"gs1.example.vn"`, `"game_port":...`. Với `https`, Godot kiểm chứng chỉ TLS mặc định.

Mặc định mọi máy chủ dùng chung `game_host`. Đặt `direct_servers` khi từng máy chủ có IP riêng mà thiết bị nối tới được. Bản Web vẫn đi qua gateway trình duyệt như cũ.

Kiểm thử: `scripts/test_endpoint.gd` kiểm tra phân tích URL, thứ tự ưu tiên, suy ra dịch vụ và nối TCP tới IP LAN và tên miền. Server test chỉ nghe trên IP LAN, nên client nối nhầm về loopback sẽ bị từ chối.

## Thứ tự và phụ thuộc

| Nhóm | Đầu vào cần có | Kiểm thử trước khi tích hợp |
|---|---|---|
| M1 Drawing, M2 Tools | Kiểu tọa độ, quy ước trục, dữ liệu va chạm | So sánh làm tròn, ô biên và đường đi với mã gốc |
| M2 Data, M3 Network, M7 | Kiểu dữ liệu, mã lệnh và bộ đọc gói | So sánh byte và chuỗi phản hồi đăng nhập, dữ liệu chia nhỏ hoặc ghép |
| M4 Utilities, M5 Entities, M6 Loader | Cấu hình, thứ tự lớp, cache | Phát lại bộ tải lạnh, cập nhật, mất kết nối và tải lỗi |
| M3 Scene, M8 Factory, M9 Control | Bản đồ, sprite, phiên và snapshot thực thể | Vị trí, thứ tự vẽ, vòng đời và chuyển map |
| M10 Logic, M11 UI | Luồng sự kiện và trạng thái đã port | Đối chiếu hình, thao tác, lệnh gửi đi và phản hồi QA |
| M1 khởi động, M12 và phần phụ trợ | Các nhánh tương ứng | Khởi động lại, mất focus, chẩn đoán, rà plugin và bản đóng gói |

## Vòng kiểm thử trong khi port

1. Chọn hành vi và ca biên. Ghi SHA và kết quả từ Unity hoặc chạy trực tiếp phần C# độc lập tại mốc đã ghim.
2. Chạy test trên Godot trước sửa. Với hành vi đã đúng, giữ test bảo vệ. Với phần thiếu, lưu sai lệch trước khi sửa.
3. Port từng phần nhỏ rồi chạy lại phép so sánh đó. Không tự thay quy tắc khi gặp dữ liệu bất thường.
4. Chạy regression vùng bị ảnh hưởng và kiểm tra kiến trúc. Mỗi lần thay mã app, build APK local và dùng cùng bản cài cho các ca trên máy ảo. Thay hồ sơ hoặc test thuần túy thì dùng lại artifact tương thích.
5. Mở PR theo stack, ghi kết quả, giới hạn, ảnh nếu đổi giao diện và liên kết Epic #3. Chỉ tăng số đã nghiệm thu sau review và merge.

## M1 · Drawing

Cài .NET SDK 8 và đặt `G`, `INPUT_ROOT` theo README. Dùng `python3 scripts/compare_reference.py` sau khi import project. Lệnh biên dịch trực tiếp hai kiểu dữ liệu từ commit Unity trong thư mục tạm, không bật nhánh `NET_2_0`. Godot nhận 361 cặp tọa độ và giá trị chuẩn từ C# qua file JSONL. Test không yêu cầu chạy Unity Editor.

- `Vector2i` và `Vector2` giữ tọa độ theo giá trị, so sánh, cộng độ dời và kiểm tra điểm gốc. Dùng `point_hash` khi cần giá trị XOR tương thích.
- `nearest` làm tròn về số chẵn khi đúng nửa đơn vị. `truncate` cắt phần thập phân về 0. `ceiling` làm tròn lên.
- C# báo OverflowException với chuyển đổi checked vượt miền Int32. GDScript trả null để nơi gọi nhận ra giá trị ngoài miền. Luồng đi bộ chỉ chuyển đổi sau khi đã kiểm tra biên bản đồ.
- Việc chuyển tọa độ đi bộ theo thứ tự từ vị trí thế giới sang ô lưới. Các quy tắc vật cản động và di chuyển liên bản đồ còn thuộc M3 và M10.

## M2 và M7 · Dữ liệu tài khoản

Cùng lệnh trên biên dịch bốn file C# với ClientTools và zlib.net từ đúng commit Unity trong thư mục tạm. Chỉ dùng dữ liệu giả. Godot so từng byte của 36 yêu cầu xác minh và từng trường của 60 phản hồi. Mẫu gồm tiếng Việt, chuỗi rỗng, phản hồi nén, mốc thời gian 0, số âm và hai biên Int64.

Luồng đăng nhập dùng các trường đã giải mã từ LoginSDK và VerifyAccount. Hai kiểu phản hồi đăng ký và đổi mật khẩu mới được kiểm tra ở mức dữ liệu. Màn hình, thao tác và kết nối dịch vụ cho hai luồng này vẫn còn trong phạm vi cần làm.

## M2 và M7 · Gói protobuf

`python3 scripts/compare_reference.py` chạy thêm 496 mẫu từ 124 kiểu dữ liệu thuộc 93 file. Chương trình trong `scripts/reference/Contracts.cs` dùng bộ tuần tự hóa và hàm khởi tạo của C# gốc để tạo dữ liệu mặc định, dương, âm và gần 0. Với mỗi mẫu, kiểm tra giá trị từng trường sau khi đọc và so từng byte khi ghi lại. Bốn file SDK đã có ở bước trước cũng tham gia kiểm tra này.

Trong driver, `Proto.initial(name)` tạo giá trị ban đầu theo kiểu. `Proto.decode(name, bytes)` đọc thông điệp chưa nén, trả null khi sai định dạng. `Proto.encode(name, fields)` ghi từng trường theo số thẻ. Nếu đường truyền bọc zlib, chỉ gọi `unwrap` ở ngoài cùng. Các trường lặp và bảng ánh xạ phải dùng hàm có tên kiểu. Hàm `fields` chỉ dành cho tập con trường đơn của phiên đăng nhập và nhân vật.

Bảng theo dõi tách phần mô tả dữ liệu khỏi hành trình sử dụng. Những file chứa thêm XML, enum nghiệp vụ, định dạng hiển thị và thuộc tính tính toán vẫn để PARTIAL. Bộ test chưa chứng minh các màn hình sử dụng gói tin hoặc tính tương thích với mọi biến thể protobuf ngoài các kiểu đã đối chiếu.

## M2, M3 và M4 · Đường đi trên lưới

Lệnh đối chiếu chạy thêm 780 trường hợp. Có 768 cặp trên 64 lưới tạo theo seed cố định và 12 cặp từ ô (390, 170) của bản đồ mẫu. So thứ tự các ô sau PathFinderFast, kết quả kiểm tra vật cản và đường sau LineSmoother. Bộ chạy C# dùng cấu trúc Vector2 với đúng hai trường float để cấp dữ liệu cho LineSmoother, không dùng Unity Editor.

`terrain.route` nhận tọa độ ô. Cấu hình khớp lời gọi trong scene, gồm 8 hướng, Manhattan nhân 2, mở lại ô đã duyệt khi chi phí thấp hơn, không phạt đổi hướng. Ưu tiên khi bằng điểm phụ thuộc thứ tự thêm vào heap. Lượt rút gọn đầu kiểm tra cả ô tiếp xúc tại góc. Lượt sau chỉ kiểm tra các ô trên đường raster.

Chưa bao gồm các cấu hình tìm kiếm khác, hiệu chỉnh điểm đầu và cuối trong thế giới, tương tác theo dõi nhiệm vụ hoặc chuyển bản đồ.

## M3 và M10 · Điểm đầu, đích và vùng di chuyển

Gói world không chứa bản đồ nào. Mọi bản đồ, kể cả map 6, nằm trong gói riêng dưới `regions/` với land.bin (Obs.txt), zones.bin (Blur.txt) và points.json. Client chỉ tải gói của map do server báo khi vào game. Bộ đối chiếu đọc thẳng Obs.txt và Blur.txt của map 6 từ bản ghim. Bản đồ hiện có 744 × 334 ô trong vùng gốc, vùng tìm điểm thay thế 745 × 745 ô và ma trận lưu trữ 1024 × 1024.

`terrain.journey(origin, target, actor)` nhận ba tọa độ thế giới. Kết quả chứa điểm đầu, đích sau hiệu chỉnh và đường đi. Giữ riêng trường hợp không thể đi (null), tìm kiếm trả danh sách rỗng và hai điểm thuộc cùng ô. Tại biên ngoài ma trận, trả null để tránh truy cập ngoài vùng nhớ. Điều khiển bằng tay vẫn dùng phép kiểm tra của PoC.

Kiểm tra 180 ca với dữ liệu gốc và 40 ca với vật cản đặt trong cùng vùng trên bản sao tạm. Chạy hai file scene C# cùng các phương thức cần thiết trích nguyên văn từ bản ghim. Lớp thay thế trong bộ chạy chỉ cấp dữ liệu bản đồ, tọa độ nhân vật và kiểu vector. Chưa kiểm tra đi tự động qua cổng hoặc phát lệnh di chuyển cho server.

## M7 · Nhân vật, vật phẩm và vị trí

Bộ kiểm tra contracts hiện bao gồm 608 mẫu, 152 kiểu từ 121 file. Các số ở phần mô tả trước là mốc #7. Khi nhận lệnh 104, chỉ giải nén lớp ngoài và đọc theo kiểu role_data. Phải có mã nhân vật, tên, bản đồ, X và Y. Chỉ giữ bản ghi sau khi hoàn thành vào map. Xóa khi ngắt phiên.

Kiểm tra thêm các cặp tọa độ của 15 kiểu gói, từ điển chứa danh sách, số không dấu, tên người tạo vật phẩm, chuỗi chẩn đoán, danh vọng, cấp và thời gian hồi chiêu. C# tham chiếu dùng kiểu vector hai trường float và mốc giờ server cố định cho phép kiểm tra hồi chiêu. Bản ghi nhân vật chưa được gắn vào màn hình túi đồ, giao dịch hoặc kỹ năng.

## M2 và M7 · Gói có hàm đọc, ghi riêng

Bộ direct chạy 675 mẫu từ ba lớp cộng điểm, dùng vật phẩm và thay đổi vật phẩm. C# ghi byte rồi đọc lại từ đoạn có phần đệm. Godot kiểm tra vị trí kết thúc, từng giá trị và toàn bộ byte khi ghi lại. Với trường ngoài định nghĩa hoặc sai kiểu, ba hàm đọc gốc báo lỗi, Godot trả null. Các kiểu hợp đồng thông thường vẫn bỏ qua trường lạ.

Bộ direct còn có 50 mẫu đối chiếu long, double, chuỗi UTF-8 và thẻ từ điển, cùng 168 mẫu về giá trị mặc định. Tổng cộng 893 mẫu so trực tiếp với C#. Với thẻ từ 2048, hàm ước lượng của Unity vẫn tính hai byte cho thẻ dù khi ghi cần ba byte. Godot giữ cách ước lượng này cho các gói tùy biến và ghi vào bộ đệm có thể tăng kích thước. Các ca sai kiểu, thiếu byte hoặc tràn số được kiểm tra riêng. Godot báo dữ liệu không hợp lệ thay cho ngoại lệ của C#.

## M7 · Hoạt động và thời gian

Bộ hợp đồng hiện có 700 mẫu cho 175 kiểu từ 129 file. Thời gian DateTime dùng tick nguyên, tránh mất độ chính xác khi đi qua JSON. 160 ca bổ sung dùng hàm tính của Unity để đối chiếu trạng thái quà cấp độ, đăng nhập, online, thẻ tháng, gợi ý và giá. Giá và đồng hồ đến từ dữ liệu kiểm thử. Một số hàm gốc dùng chỉ số từ 1, số khác dùng chỉ số từ 0. Giữ nguyên cả phép so sánh ID của mốc tiếp theo với số giây online trong mã gốc.

Trên #128, sáu mục phúc lợi đã dùng dữ liệu gói tin và có kiểm thử giao diện. Với đăng nhập tích lũy, dấu báo quà đầu tiên đọc bit 0, còn trạng thái nút nhận quà ID 1 đọc bit 1. Hai kết quả có thể khác nhau như trong SeriesLogin.cs. Bài scripts/test_reward_flags.gd kiểm tra riêng bốn tổ hợp bit và yêu cầu nhận thưởng. Nghiệm thu trên máy chủ QA còn mở.

Bộ chuyển đổi ngoại tuyến `scripts/activity_xml.py` đọc 7 nhóm cấu hình quà tải tài nguyên, nạp, online, cấp, đăng nhập bảy ngày, đăng nhập tích lũy và thẻ tháng. Bộ contracts đối chiếu 28 mẫu XML do .NET tạo từ kiểu gốc. .NET 8 đọc thuộc tính tính toán `Items` trước khi gán chuỗi quà, gây lỗi khi giải tuần tự. Bộ đối chiếu XML bỏ qua riêng thuộc tính chỉ đọc này ở hai kiểu quà cấp và đăng nhập tích lũy. Bộ 160 ca hoạt động kiểm tra phép tính `Items` riêng. Client chỉ nhận quyền lĩnh thưởng từ máy chủ.

## M4, M5, M6 và M10 · Tìm đường giữa các bản đồ

Dùng mapconfig.xml và autopath.xml của **client** tại bản ghim. Các bản XML trong Extension khác cả số lượng lẫn thứ tự bản đồ. Bộ chuyển đổi trong scripts/travel.py ghi nhóm bản đồ, NPC, cổng và quy tắc dịch chuyển của vật phẩm vào travel.json trong world.zip. Mỗi nhóm dùng chung dữ liệu cho nhiều mã vật phẩm. Runtime chỉ giữ đồ thị đang dùng và thay khi chọn loại vật phẩm khác.

Bộ graph chạy trực tiếp Loader_AutoPath, AutoPathXML, AutoPathManager, Dijkstra và BinaryTree của C# với 216 truy vấn bản đồ, 80 đồ thị nhỏ và 64 ca hàng đợi ưu tiên. Chỉ gọi phần tính lộ trình. Chưa chạy coroutine tự di chuyển hoặc chuyển cảnh qua cổng. Gói cũ thiếu travel.json cần dựng lại.

## M5 và M6 · Cấu hình bản đồ và nhân vật

Bộ chuyển đổi đọc XML của Unity tại bản ghim, cùng MapSetting.xml của từng bản đồ từ Extension. Tệp tables.json đi cùng gói world. Khi mở map, Field nhận bảng từ bộ tải sau khi kiểm tra cấu trúc. Các khóa của bảng tra theo ID dùng chuỗi theo định dạng JSON.

Kiểm tra `catalogs` gọi trực tiếp bốn loader và chín kiểu cấu hình C# trong thư mục tạm. Đối chiếu sau khi giải nén và đọc bằng Godot, gồm cả danh sách lồng nhau, thứ tự, kiểu giá trị, thuộc tính tùy chọn và chuỗi Unicode. Kiểm tra trên bộ dữ liệu đã ghim. Chưa bao gồm việc hiển thị giao diện hoặc áp dụng toàn bộ quy tắc bản đồ trong game.

## M5 và M6 · Cấu hình hiển thị

Bộ visuals so trực tiếp 9 bảng trong visuals.json với kết quả đọc XML gốc. Phạm vi gồm ảnh đại diện, môn phái, trạng thái, ngũ hành, cầu phúc, vòng quay, bộ động tác quái và cấu hình kỹ năng. Các đường dẫn bundle và tên sprite là dữ liệu tra cứu. Chưa có đủ ảnh và âm thanh để hiển thị tất cả nội dung từ các bảng này.

Kiểu Sprite trong chương trình tham chiếu chỉ để khai báo kiểu, không tham gia render. Chưa đối chiếu phép nhân bản trạng thái và bước gán ảnh ngũ hành. Khi cập nhật bộ chuyển đổi, cần dựng lại gói world trước khi chạy bộ so sánh.

## Kiểm kê liên kết prefab, scene và plugin

Chạy `python3 scripts/test_dependencies.py` và `python3 scripts/dependencies.py`. Bộ quét đọc trực tiếp blob ở mốc Unity. Có thể dùng thêm các thư mục trùng tên và phiên bản với Packages/packages-lock.json trong Library/PackageCache của checkout Client. Thiếu cache vẫn chạy được và sẽ thấy nhiều GUID chưa phân giải hơn. Phiên bản khớp không xác minh nội dung cache chưa bị sửa.

Trong out/migration, xem scenes.tsv theo prefab và scene, links.tsv theo dòng và GUID, plugins.tsv theo file nguồn cùng plugin-uses.tsv theo vị trí tham chiếu. Tách riêng thư mục mẫu ngoài Assets để GUID của bản mẫu không ghi đè tài nguyên thực. Dò tên trong C# chỉ là gợi ý, có thể trùng với tên khác hoặc bỏ sót đối tượng tạo động. Chưa xem xét mã tải từ xa, phản chiếu hoặc liên kết lúc chạy.

Tại mốc 67914e6 với cache local, có 154 prefab game và 1 scene game, 4 prefab plugin và 1 scene mẫu. Trong nhóm game đã phân giải 6.956 liên kết m_Script, gồm 2.401 liên kết đến 327 script trò chơi, 9 đến plugin và 4.546 đến package. Còn 2.168 liên kết tài nguyên chưa phân giải, trong đó 2.090 lần tham chiếu cùng GUID font. Không kết luận tài nguyên thiếu trong bản cài chỉ dựa vào GUID.

| Plugin | Số file | Việc cần đối chiếu |
|---|---:|---|
| Joystick Pack | 9 | Prefab điều khiển trỏ tới FloatingJoystick. So điểm chạm, biên kéo và thả. |
| MobilePostProcess | 1 | Camera và thay đổi thiết lập hiệu ứng. |
| SpriteGlow | 2 | Màu, độ sáng, renderer và vòng đời hiệu ứng. |
| SharpZLib | 73 | Đọc, ghi, giải nén và xử lý dữ liệu lỗi. |
| MoonSharp | 257 | Chưa tìm được tham chiếu trực tiếp trong phạm vi quét. Cần rà tải động trước khi quyết định. |

Không tự chuyển trạng thái của 342 file plugin. Quyết định thay thế hoặc loại trừ vẫn cần bằng chứng theo Epic #3.

## Gói địa hình tùy chọn

Chạy ở thư mục gốc sau khi chuẩn bị các checkout theo README. Cần Python 3.12, các thư viện trong `scripts/requirements.txt` và .NET 8. Lệnh đầu chỉ tạo hai bản đồ. Bỏ các ID để tạo cả bộ. Lệnh kiểm thử cuối cần đủ 196 bản đồ.

```bash
python3 scripts/map_packs.py 1 6
python3 scripts/map_packs.py --workers 4
python3 scripts/test_map_packs.py
```

Bộ chuyển đổi chọn ảnh theo ImageFolder. Cấu hình của mọi bản đồ đọc theo MapCode từ `Config/MapConfig` trong Extension, cùng dữ liệu mà GameServer dùng. Bản cấu hình đóng trong ClientResources không còn được dùng vì đã lệch so với server. Gói chỉ chứa lưới tường, vùng mờ và điểm bản đồ nhỏ. ScriptID, quy tắc sinh quái và vùng an toàn ở lại server. Bản đồ dùng chung ảnh vẫn có lưới và điểm đánh dấu riêng. Gói và chỉ mục nằm trong `out/regions`. Không đưa các file này vào Git hoặc APK.

Lưới tường phải khớp ảnh nền. Nếu nhiều bản đồ khác ảnh dùng chung một `Obs.txt`, bộ chuyển đổi in dòng `WARNING one wall grid, different artwork` kèm ID. Khi đó cần sửa dữ liệu trong Extension trước khi phát hành gói. Ở bản ghim `f02a9bd`, bản đồ 133, 136 và 137 đang mang nhầm file của 131 và 132.

Nếu dừng giữa chừng, chạy lại cùng lệnh. Bộ nhớ đệm `out/region-cache` dùng mã blob, phiên bản bộ chuyển đổi ảnh và SHA-256. Ảnh thiếu hoặc sai mã kiểm tra sẽ được chuyển đổi lại. Khi định dạng chuyển đổi thay đổi, cập nhật ENCODER trong script để tạo lại ảnh theo thiết lập mới. Thư mục đầu ra có thể còn gói phiên bản trước, chỉ dùng các gói mà chỉ mục hiện tại tham chiếu.

Sau khi tạo các gói, chạy `bash scripts/verify.sh` và khởi động `python3 scripts/serve.py` ở terminal riêng. Lệnh sau mở các lưới, giải mã ảnh cuối của mỗi map và kiểm tra tải HTTP từ map 1 sang 6 rồi quay về 1.

```bash
"$G" --headless --path client --script check.gd -- --regions "$PWD/out"
```

### Kiểm tra tương tác bản đồ trên Linux

Với `G` trỏ tới Godot, chạy `python3 scripts/test_world.py` từ thư mục gốc sau khi import dự án. Tám nhóm kiểm tra chạy độc lập với máy chủ và gói tài nguyên. Script dừng khi thiếu kết quả PASS, khi có lỗi GDScript hoặc khi quá thời gian. Để chạy riêng ca ngồi và khinh công, dùng `"$G" --headless --path client --script "$PWD/scripts/test_character_travel.gd"`.

### Kiểm thử Android theo hành trình

Dùng AVD riêng với khung hình ngang 1920 × 1080 và APK `org.wayfarerlab.audit` đã cài. Dừng server local sau lượt trên, hoàn tất `scripts/android_matrix.py` theo README và kiểm tra `out/http/mode` đang là `v2`. Mỗi lượt tự mở server loopback, khởi động lại app và chụp ảnh các bước. Tài khoản, giao dịch và vật phẩm trong các lượt này đều là dữ liệu mô phỏng. Các lệnh không chạy trên điện thoại thật.

```bash
export ANDROID_SERIAL=emulator-5584
python3 scripts/android_region.py --shop --evidence out/evidence/shop
python3 scripts/android_region.py --welfare --evidence out/evidence/welfare
```

| Chọn một hành trình | Phạm vi |
|---|---|
| `--creation` | Tạo nhân vật nữ từ ô trống, nhập tên, chọn nhân vật mới |
| `--items` | Vào bản đồ, mở túi và xem chi tiết vật phẩm |
| `--people` | Mở vật phẩm trong chat, đóng bảng thoại, tìm người, nhận vị trí qua 50066, quay lại danh sách, xem trang bị, xếp hạng, hồ sơ và xử lý lời mời |
| `--resident` | Theo dõi nhiệm vụ, tới mốc rồi đi thêm 75 đơn vị đến cách NPC 45 đơn vị, mở và trả lời đúng hội thoại |
| `--stance` | Ngồi qua 50008 và 50007, dùng kỹ năng 10, nhận quỹ đạo 45020 rồi xác nhận gói vị trí 112 tại điểm hạ cánh |
| `--materials` | Ghép và tách Huyền Tinh, nộp vật phẩm, luyện hóa, kiểm tra mật khẩu phụ giả lập, cường hóa Ấn và trang bị |
| `--shop` | Mua hai món, bán đúng vật phẩm ID 37 và mua lại |
| `--welfare` | Tăng cấp, Tích lũy, Online, 7 ngày, Thưởng nạp và Thẻ tháng |
| Không chọn cờ | Hành trình tích hợp gồm chuyển bản đồ, chiến đấu, kết nối lại, các màn nhân vật và giao dịch |
| `--baseline` | Tái hiện giới hạn trên APK cũ chỉ hỗ trợ một bản đồ |

Khi thay đổi nhiều module, chạy cả hành trình tích hợp và các nhánh riêng bị ảnh hưởng. Không truyền `--evidence` thì ảnh được lưu ở `out/region-*.png`. Dùng thư mục riêng cho từng lượt để giữ ảnh trước và sau. Các ảnh chứa tài nguyên riêng nên không commit vào kho công khai.

## Kiểm tra tham chiếu tới trình thông dịch Lua

Chạy `python3 scripts/test_plugin_reach.py`, `python3 scripts/test_dependencies.py` và `python3 scripts/plugin_reach.py` sau khi chuẩn bị ba checkout. Xem `out/migration/interpreter.tsv` để kiểm tra từng vị trí. Công cụ đọc blob của commit đã ghim, bỏ qua gitlink sang repo công cụ. Tên và GUID trong nội bộ plugin không được tính là nơi gọi.

Ở mốc 67914e6 có 4.162 blob, trong đó có 5 DLL và 257 file mã plugin MoonSharp. Không tìm thấy tên kiểu đã dò hoặc liên kết GUID tới plugin từ phần còn lại của cây mã. Trong 212 vị trí gọi hàm có khả năng tra cứu động có 211 vị trí trong kiểm thử. Vị trí còn lại lấy tên hàm gọi để ghi log dừng tìm đường. Cả bốn đường dẫn Lua trong cấu hình NPC có đối ứng trong Extension. Không có tệp .lua, .luac hay gói tên Extension.unity3d trong cây tên tệp ClientResources ở mốc đã ghim.

Đây là bằng chứng tĩnh. Công cụ chưa phân giải tên ghép lúc chạy, mã tải từ xa hoặc nội dung nén bên trong từng gói. Cần xác minh lúc chạy và ghi nhận quyết định của chủ dự án trước khi đổi trạng thái 257 file. Xử lý gói hội thoại NPC vẫn là phần bắt buộc của client.

## Chờ phản hồi chuyển bản đồ

`BasePlayZone.cs:118–169` chuyển yêu cầu của máy chủ cho cảnh và chặn yêu cầu trùng. [Kiểm thử chuyển cảnh](../../scripts/test_scene_transfer.gd) kiểm tra lệnh 162, hồi sinh, phản hồi cho người khác, dọn cảnh và tải lại. Cổng trên bản đồ đi qua `Teleport_Event.cs` và gọi thẳng `GScene_Map.cs`. Khi chưa có phản hồi 123, client còn ở bản đồ cũ và có thể thử lại mỗi hai giây nếu vẫn trong bán kính. Không tự chuyển theo vị trí hiển thị. [Kiểm thử đồng hồ](../../scripts/test_scene_idle.gd) kiểm tra ngưỡng 20 giây và trường hợp debug của BasePlayZone.

[Lượt tablet dùng cùng APK và dữ liệu](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7747879171) xác nhận máy chủ cũ có thể xóa đường đi ở bước đầu 0 ms. Khi đó nhân vật đã đứng tại cổng trên client nhưng vị trí server còn ở điểm xuất phát. Sau khi cập nhật GameServer lên `c0f5a92`, 18 lần chuyển đều thành công. Ca kiểm tra này gồm hai lần nhập tọa độ mỗi vòng. Chưa xác nhận một lần chạm tìm đường xuyên nhiều bản đồ.
