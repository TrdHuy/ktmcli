# Đối chiếu 54 tệp cuối từng ở trạng thái PARTIAL

Mốc đối chiếu là Client `67914e664ec805c9083f71f6ee1431f7478e4325`. Mỗi tệp được đọc hết, sau đó so với Godot và ktmcore theo ba cách: đọc từng hàm, dò mọi chuỗi tiếng Việt hiển thị cho người chơi, dò mọi mã lệnh nhận trong `PlayZone_Network.cs`. `PORTED` nghĩa là đã triển khai và có kiểm thử, còn chờ nghiệm thu.

## Phần thiếu tìm thấy và đã bổ sung

| Phần thiếu | Ảnh hưởng | Nơi xử lý |
|---|---|---|
| Lệnh 174 chưa được xử lý | Cất đồ vào thương khố nhưng món đồ vẫn nằm trong túi | ktmcore `Goods::moved`, `warehouse.gd` |
| Lệnh 183 chưa được xử lý | Chỉ biết đối tượng chết khi có thêm gói máu | ktmcore `Character::fall`, `scene_updates.gd` |
| Quyết định của lệnh 123 chưa đi qua ktmcore | Logic chuyển bản đồ còn ở GDScript | ktmcore `MapTransition`, `map_conversion.gd` |
| Khung chat nhỏ thiếu dòng kinh nghiệm và thăng cấp | Không thấy lịch sử nhận kinh nghiệm | `session.gd` |
| Chat bỏ mất màu chữ của tin hệ thống | Khó đọc phần nhận được | `rich_text.gd` |
| Địa chỉ riêng của từng máy chủ | Mọi máy chủ dùng chung một host | `direct_servers` |
| Mã thiết bị cố định | Mọi máy gửi cùng một mã | `device_id.gd` |
| Ghi nhớ tài khoản | Phải nhập lại mỗi lần mở | `saved_account.gd`, `android_secret.gd` |
| Hộp "Lỗi nghiêm trọng" khi cập nhật hỏng | Chỉ có nút Thử lại | `download_notice.gd` |
| Mở trang nạp khi thiếu Xu | Chỉ báo chưa cấu hình | `recharge_portal.gd` |
| Giao dịch IAP | Mới có trạng thái, chưa gửi yêu cầu | `store_checkout.gd` |
| Danh sách hướng dẫn lệnh GM | Bảng luôn trống | `admin_commands.gd`, `gm_commands.py` |

## Từng tệp

| Tệp Unity | Hành vi | Godot | Kiểm thử | Ghi chú |
|---|---|---|---|---|
| `MainGame.cs` | Kiểm tra mạng, phiên bản, cập nhật, lỗi nghiêm trọng và số khung hình | [client_app.gd](../../client/src/client_app.gd) | [test_catalog_retry.gd](../../scripts/test_catalog_retry.gd) | Lỗi nghiêm trọng cho thử lại, xem dòng 52 |
| `KiemVu/Logic/PlayZone/PlayZone_Network.cs` | 210 mã lệnh nhận | [session.gd](../../client/src/infra/network/driver/session.gd) | [test_core_goods.gd](../../scripts/test_core_goods.gd) | Xem mục mã lệnh nhận |
| `KiemVu/Logic/Services/PreGameTCPCmdHandler.cs` | Đăng nhập, danh sách nhân vật, vào game và kết nối lại | [core_world_login.gd](../../client/src/infra/network/driver/core_world_login.gd) | [test_core_world_login.gd](../../scripts/test_core_world_login.gd) | Xem dòng 60 của bảng khác biệt |
| `GameEngine/Network/TCPGame.cs` | 56 lệnh gửi, lệnh 100 và 14000 theo IP từng máy chủ | [core_entry.gd](../../client/src/infra/network/driver/core_entry.gd) | [test_core_entry.gd](../../scripts/test_core_entry.gd) | IP riêng của từng máy chủ bật bằng `direct_servers` |
| `KiemVu/Logic/PlayZone/PlayZone.cs` | Vào cảnh, chuyển cảnh, chờ hình trước khi bỏ màn tải | [session.gd](../../client/src/infra/network/session.gd) | [test_map_lifecycle.gd](../../scripts/test_map_lifecycle.gd) | Hộp "Lỗi tải bản đồ" chỉ thuộc nhánh WebGL |
| `Assets/Scripts/Server/Tools/AStarEx/AStar.cs` | Tìm đường A* | [alternate_path.gd](../../client/tests/alternate_path.gd) | [Legacy.cs](../../scripts/reference/Legacy.cs) | Chưa thấy nơi gọi khi chơi ở bản gốc |
| `KiemVu/Loader/Base/LoadVersion.cs` | So phiên bản ứng dụng, tài nguyên và màn tải | [release_xml.gd](../../client/src/infra/content/release_xml.gd) | [Versions.cs](../../scripts/reference/Versions.cs) | Phiên bản cài sẵn nằm trong APK nên không có lỗi thiếu Version.xml |
| `KiemVu/Loader/Base/DownloadResource.cs` | So hai danh sách theo ID và MD5, tham số retry | [release_xml.gd](../../client/src/infra/content/release_xml.gd) | [Versions.cs](../../scripts/reference/Versions.cs) | Danh mục dùng SHA-256 |
| `KiemVu/Utilities/Algorithms/AStarWithBFSPathFinder.cs` | Tìm đường BFS | [breadth_path.gd](../../client/tests/breadth_path.gd) | [Algorithms.cs](../../scripts/reference/Algorithms.cs) | Chưa thấy nơi gọi khi chơi ở bản gốc |
| `KiemVu/Utils.cs` | Chuẩn hóa chữ, bỏ thẻ, cắt số, kiểm tra chạm giao diện | [chat.gd](../../client/src/ui/chat.gd) | [rich_text.gd](../../client/tests/rich_text.gd) | Các hàm không có nơi gọi thì không chuyển |
| `KiemVu/Utilities/KTCrypto.cs` | Giải mã gói tài nguyên và tệp cũ | [legacy_bundle.gd](../../client/src/infra/content/legacy_bundle.gd) | [test_saved_account.py](../../scripts/test_saved_account.py) |  |
| `GameEngine/Sprite/GSprite.cs` | Chiều sâu, hướng nhìn, màu trạng thái ngũ hành, chết và hồi sinh | [conditions.gd](../../client/src/game/actors/conditions.gd) | [test_death_notice.gd](../../scripts/test_death_notice.gd) | Bổ sung lệnh 183 báo chết |
| `KiemVu/Logic/PlayZone/Super.cs` | Hộp thoại chung và thứ tự các màn hình | [message_box.gd](../../client/src/ui/message_box.gd) | [test_store_notice.gd](../../scripts/test_store_notice.gd) |  |
| `KiemVu/Control/Component/WeaponEnhanceEffect/WeaponEnhanceEffect_Particle_Setting.cs` | Tắt và bật hiệu ứng cường hóa theo thiết lập | [equipment_glow.gd](../../client/src/game/actors/equipment_glow.gd) | [equipment_glow.gd](../../client/tests/equipment_glow.gd) | Bật lại thì sáng lại ngay, giống nhánh gọi `Play()` |
| `KiemVu/Loader/Base/LoadSavedAccountInfo.cs` | Ghi nhớ và điền sẵn tài khoản | [saved_account.gd](../../client/src/infra/platform/saved_account.gd) | [test_remember_account.gd](../../scripts/test_remember_account.gd) | Android Keystore AES-GCM thay tệp XML gần như không mã hóa |
| `KiemVu/Loader/Manager/KTDownloadManager.cs` | Tải ra tệp, tiến độ, mã lỗi | [resource_request.gd](../../client/src/infra/content/resource_request.gd) | [test_resource_request.py](../../scripts/test_resource_request.py) | Xem mục tải dở trong bảng khác biệt |
| `KiemVu/Logic/AutoFight/KTAutoFightManager_AutoSell.cs` | Chọn đồ tự bán và báo từng món | [merchant.gd](../../client/src/game/merchant.gd) | [auto_inventory.gd](../../client/tests/auto_inventory.gd) | Xem dòng 23 của bảng khác biệt |
| `KiemVu/UI/LoginGame/UILoginGame.cs` | Đăng nhập, đăng ký, khôi phục và ghi nhớ tài khoản | [form.gd](../../client/src/ui/account/login/form.gd) | [test_login_panels.gd](../../scripts/test_login_panels.gd) |  |
| `KiemVu/UI/LoadingResources/UILoadingResources.cs` | Tiến độ, tốc độ, 5 lần thử lại và lỗi giải nén | [startup.gd](../../client/src/ui/startup.gd) | [test_loading_panels.gd](../../scripts/test_loading_panels.gd) |  |
| `LoadPerformance.cs` | Đo thời gian đăng nhập, vào bản đồ và tải gói | [load_performance.gd](../../client/src/infra/network/driver/load_performance.gd) | [test_load_perf.gd](../../scripts/test_load_perf.gd) | Tắt ở bản phát hành |
| `KiemVu/Loader/Base/LoadConfig.cs` | Nạp 40 bảng cấu hình, âm thanh và ảnh dùng chung | [asset_loader.gd](../../client/src/infra/content/asset_loader.gd) | [test_loading_panels.gd](../../scripts/test_loading_panels.gd) | Bảng nằm sẵn trong APK nên không có hộp "Không thể tải dữ liệu từ file Config.unity3d" |
| `KiemVu/Factory/Render/CharacterAnimation2D.cs` | Ghép phần thân, tốc độ, âm thanh, giữ khung cũ khi chờ ảnh | [character_cycle.gd](../../client/src/game/actors/character_cycle.gd) | [actor_animation.gd](../../client/tests/actor_animation.gd) | Xem dòng 36 của bảng khác biệt |
| `Assets/Tests/Editor/DownloadHttpTests.cs` | Kiểm thử 404, 500, ngắt giữa chừng và thử lại | [resource_request.gd](../../client/src/infra/content/resource_request.gd) | [test_resource_request.py](../../scripts/test_resource_request.py) |  |
| `Assets/Tests/Editor/AnimationLoadTests.cs` | Kiểm thử giữ hình khi ảnh tải chậm | [entry_gate.gd](../../client/src/game/entry_gate.gd) | [test_map_entry.gd](../../scripts/test_map_entry.gd) |  |
| `GameEngine/Network/TCPClient.cs` | Kết nối, gửi, nhận, ngắt và báo lỗi socket | [link.gd](../../client/src/infra/network/driver/link.gd) | [test_connection.gd](../../scripts/test_connection.gd) | Thăm dò theo khung hình thay cho luồng nền |
| `Common/CaptchaGenerator.cs` | Sinh 6 ký tự, chọn 3, xoay, co giãn, nhiễu và vạch ngang | [challenge_art.gd](../../client/src/ui/account/login/challenge_art.gd) | [test_challenge_ui.gd](../../scripts/test_challenge_ui.gd) | Không ghi PNG ra đĩa. Nhánh "Nhập mã captchar!" không dùng vì prefab bật `useSpecialCap` |
| `KiemVu/Logic/PlayZone/PlayZone_UI_Control.cs` | Nút chính, quyền GM, khóa joystick, kết nối lại | [bottom_bar.gd](../../client/src/ui/bottom_bar.gd) | [test_reconnect_prompt.gd](../../scripts/test_reconnect_prompt.gd) | Pin yếu trong Unity chỉ ghi log |
| `KiemVu/Control/Component/Map/Map_Load.cs` | Cửa sổ ô bản đồ 10 × 6, nhạc nền, bản đồ nhỏ, tiến độ 1/10/20/95/100 | [map_tiles.gd](../../client/src/infra/content/map_tiles.gd) | [test_map_tiles.gd](../../scripts/test_map_tiles.gd) | Chỉ giải mã ô trong vùng nhìn |
| `KiemVu/Logic/Services/KuaFuLoginManager.cs` | Chuyển liên máy chủ theo địa chỉ server trả về | [core_server_switch.gd](../../client/src/infra/network/driver/core_server_switch.gd) | [test_core_server_switch.gd](../../scripts/test_core_server_switch.gd) | Cần `direct_servers`, hoặc `cross_forwards` khi đi qua tunnel |
| `GameEngine/Network/Session.cs` | RoleID, tên, token, vé, lịch sử đăng nhập và token SDK | [session.gd](../../client/src/infra/network/driver/session.gd) | [test_core_session.gd](../../scripts/test_core_session.gd) | Token SDK chỉ giữ trong bộ nhớ, xóa khi bắt đầu lượt đăng nhập mới |
| `KiemVu/Loader/Manager/KTUIResourceManager.cs` | Nạp atlas, đếm tham chiếu, dọn sau 10 giây | [sprite_bundles.gd](../../client/src/infra/content/sprite_bundles.gd) | [test_sprite_bundles.gd](../../scripts/test_sprite_bundles.gd) |  |
| `GameEngine/Logic/Global.cs` | Bản đồ, cổng, tên nền tảng, cổng kết nối, captcha email và captcha cục bộ | [endpoint.gd](../../client/src/infra/network/driver/endpoint.gd) | [test_endpoint.gd](../../scripts/test_endpoint.gd) | Biến toàn cục tách về driver và services |
| `KiemVu/Utilities/UnityUI/SpriteFromAssetBundle.cs` | Gán ảnh từ atlas, kích thước gốc và tỷ lệ | [atlas_image.gd](../../client/src/ui/atlas_image.gd) | [test_atlas_image.gd](../../scripts/test_atlas_image.gd) |  |
| `KiemVu/Loader/BrowserTestObservation.cs` | Trạng thái cho kiểm thử trình duyệt | [browser_observation.gd](../../client/src/infra/browser_observation.gd) | [test_browser_observation.gd](../../scripts/test_browser_observation.gd) |  |
| `KiemVu/Loader/Manager/BrowserBundleLoader.cs` | Hàng đợi tải gói, thử lại và bỏ kết quả cũ trên Web | [catalog.gd](../../client/src/infra/content/catalog.gd) | [test_browser_index.py](../../scripts/test_browser_index.py) |  |
| `tools/Gateway/GameGateway.cs` | Cầu WebSocket sang TCP | [browser_link.gd](../../client/src/infra/network/driver/browser_link.gd) | [test_gateway.py](../../scripts/test_gateway.py) | Xem mục Gateway |
| `tools/Gateway/GatewayAdmission.cs` | Vé vào Gateway có chữ ký và hạn dùng | [browser_link.gd](../../client/src/infra/network/driver/browser_link.gd) | [test_gateway.py](../../scripts/test_gateway.py) | Xem mục Gateway |
| `tools/Gateway/Program.cs` | Khởi chạy Gateway và cấp vé thử | [browser_link.gd](../../client/src/infra/network/driver/browser_link.gd) | [test_gateway.py](../../scripts/test_gateway.py) | Xem mục Gateway |
| `tools/WebGLProbe/BackendProbe.cs` | Kiểm tra đăng nhập, vào game và tải lại trang | [test_probe_reload.gd](../../scripts/test_probe_reload.gd) | [test_probe_reload.py](../../scripts/test_probe_reload.py) |  |
| `KiemVu/Loader/Manager/ResourceLoader.cs` | Đọc và giải mã gói, đọc văn bản, XML và byte | [cached_resource.gd](../../client/src/infra/content/cached_resource.gd) | [test_runtime_boundaries.gd](../../scripts/test_runtime_boundaries.gd) |  |
| `KiemVu/Loader/Manager/KTResourceManager.cs` | Cache theo cảnh hoặc vĩnh viễn, đếm tham chiếu, bỏ kết quả của cảnh cũ | [updater.gd](../../client/src/infra/content/updater.gd) | [test_shared_resources.gd](../../scripts/test_shared_resources.gd) | Tham chiếu yếu thay bộ đếm và hẹn giờ |
| `tools/WebGLProbe/ProbeBuild.cs` | Build cảnh kiểm tra cho Web | [test_web_gateway.py](../../scripts/test_web_gateway.py) | [test_web_journey.py](../../scripts/test_web_journey.py) |  |
| `Assets/Editor/ClientAutomation/ClientBuild.cs` | Build Android, kiểm tra đầu vào, ký và ghi phiên bản | [package.sh](../../scripts/package.sh) | [test_editor_export.py](../../scripts/test_editor_export.py) | Script shell thay `BuildPipeline` |
| `Assets/Editor/AssetBundleHandler.cs` | Menu Editor gỡ, đóng và mã hóa AssetBundle | [fixture.py](../../scripts/fixture.py) | [test_editor_export.py](../../scripts/test_editor_export.py) | Công cụ dòng lệnh thay menu Unity Editor |
| `KiemVu/Factory/InAppPurchase/IAPManager.cs` | Khởi tạo danh sách gói và trạng thái cửa hàng | [store_checkout.gd](../../client/src/infra/network/driver/store_checkout.gd) | [test_store_checkout.gd](../../scripts/test_store_checkout.gd) | Xem mục IAP |
| `KiemVu/Factory/InAppPurchase/IAPManager_CoreFunctions.cs` | Tạo giao dịch, 10 giây chờ và các thông báo lỗi | [store_checkout.gd](../../client/src/infra/network/driver/store_checkout.gd) | [test_store_checkout.gd](../../scripts/test_store_checkout.gd) | Xem mục IAP |
| `KiemVu/Factory/InAppPurchase/IAPManager_StoreFunctionsImplement.cs` | Xác thực hóa đơn và báo kết quả | [store_checkout.gd](../../client/src/infra/network/driver/store_checkout.gd) | [test_store_checkout.gd](../../scripts/test_store_checkout.gd) | Xem mục IAP |
| `KiemVu/Debug/KTDebug.cs` | Log theo mức, tắt ở bản phát hành | [diagnostics.gd](../../client/src/infra/network/driver/diagnostics.gd) | [test_scene_marks.gd](../../scripts/test_scene_marks.gd) | Không ghi nội dung hóa đơn hoặc token |
| `KiemVu/Network/KT_TCPHandler_Debug.cs` | Vẽ vùng kiểm tra và gói 32123 | [scene_marks.gd](../../client/src/infra/network/driver/scene_marks.gd) | [test_scene_marks.gd](../../scripts/test_scene_marks.gd) |  |
| `KiemVu/Factory/Pools/KTUIElementPoolManager.cs` | Cấp, trả và giới hạn nhãn giao diện | [element_pool.gd](../../client/src/ui/element_pool.gd) | [test_gain_queue.gd](../../scripts/test_gain_queue.gd) | Từ chối trả trùng |
| `KiemVu/Factory/Pools/KTObjectPoolManager.cs` | Cấp, trả và giới hạn đối tượng trong cảnh | [sprite_trail.gd](../../client/src/game/actors/sprite_trail.gd) | [test_trail_slots.gd](../../scripts/test_trail_slots.gd) | Godot chỉ giữ pool ở nơi tạo nhiều đối tượng |
| `GameEngine/Logic/Consts.cs` | 47 đường dẫn XML và tên bundle | [config_paths.py](../../scripts/config_paths.py) | [test_config_paths.py](../../scripts/test_config_paths.py) | Bảng được chuyển sẵn khi đóng gói nên client không cần hằng số lúc chạy |
| `KiemVu/UI/Main/GMCommand/UIGMCommand.cs` | Nhập lệnh GM, danh sách hướng dẫn và nút Chép | [admin_sheet.gd](../../client/src/ui/admin_sheet.gd) | [test_admin_sheet.gd](../../scripts/test_admin_sheet.gd) | Danh sách nằm trong tệp riêng của người vận hành, xem dòng 56 |
| `KiemVu/Logic/Global/KTGlobal_Others.cs` | Thông tin thiết bị, định dạng và thông báo chung | [device_id.gd](../../client/src/infra/platform/device_id.gd) | [test_device_id.gd](../../scripts/test_device_id.gd) | Mã thiết bị là MD5 của mã Android, hoặc số ngẫu nhiên được lưu lại |

## Mã lệnh nhận

`PlayZone_Network.cs` xử lý 210 mã lệnh. Còn hai mã không có xử lý riêng ở Godot vì không có tác dụng:

- 50083: Unity chỉ đọc hai trường rồi bỏ qua.
- 590: làm mới chân dung nhân vật giả. GameServer hiện tại chỉ còn nơi gửi trong một tệp `.bak`.

Ngoài ra `PreGameTCPCmdHandler.cs` nhận 259 chỉ để tắt màn chờ, GameServer không gửi lệnh này.

## IAP

Trong bản Unity đã ghim, `UITokenShop.cs:229–238` đã khóa đoạn gọi `IAPManager`. Nút gói nạp gửi lệnh 50200, nếu thiếu Xu thì mở trang nạp. Godot làm đúng luồng này và chỉ mở trang khi có `recharge_url`.

`store_checkout.gd` có đủ hai bước tạo giao dịch và xác thực hóa đơn, kiểm thử với máy chủ giả. Godot cũng không gắn lớp này vào giao diện. Muốn bán qua Google Play cần thêm plugin Google Play Billing cùng hai trang thanh toán do máy chủ cung cấp. Chưa thử thanh toán thật.

## Gateway

Ba tệp trong `tools/Gateway` là dịch vụ C# chạy ở máy chủ. Godot không viết lại dịch vụ này. Bản Web của Godot nối vào chính Gateway gốc, `test_gateway.py` biên dịch và chạy mã đã ghim.

## Giới hạn của bằng chứng

- Đối chiếu dựa trên mã C#, không chạy song song với bản Unity.
- Nhóm Web không được chạy lại trên Chromium trong đợt này. Các bài chạy lại là `test_gateway.py`, `test_browser_index.py`, `test_probe_reload.py` và `test_resource_request.py`.
- Chưa nối thử tới hai máy chủ có IP khác nhau, vì QA chỉ có một máy.
