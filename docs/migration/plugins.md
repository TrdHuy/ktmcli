# Đối chiếu plugin Unity với Godot

Trong 340 tệp C# tại mốc rà soát ban đầu, **3 tệp cần port tiếp, 28 tệp có thể thay bằng chức năng Godot và 309 tệp chưa có bằng chứng được dùng khi chơi**. Đề xuất ưu tiên kiểm tra hậu kỳ camera khi đổi chất lượng và màu tại mép sprite bán trong suốt. Hai tệp SpriteGlow đã port cho các nơi sử dụng trong game. Hậu kỳ camera còn PARTIAL. Chủ dự án đã [duyệt loại trừ 257 tệp MoonSharp](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7755304810). Chủ dự án đã [duyệt 80 tệp còn lại](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7758214951). Loại trừ 4 script Editor, 3 joystick mẫu và 45 tệp SharpZLib chưa thấy sử dụng. Thay 28 tệp SharpZLib bằng ZIPReader/ZIPPacker trong phạm vi đọc và ghi ZIP của client. Giữ nguyên hai script joystick đang dùng.

Mốc đối chiếu là Client `67914e664ec805c9083f71f6ee1431f7478e4325`, ClientResources `2aeeb167d2742255219eaadd28527ebe4c8d09b1` và Extension `f02a9bdfd179aa60ba27cba7ba116ba9319dd134`. Tổng số 342 tệp trong `Assets/Plugins` bao gồm hai tệp đã theo dõi ở PR #3. Đã port cả `Joystick.cs` và `FloatingJoystick.cs`. Cả hai đều dùng `client/src/game/pad.gd`.

| Nhóm | Cần port | Dùng Godot | Chưa thấy dùng | Cơ sở |
|---|---:|---:|---:|---|
| MobilePostProcess | 1 | 0 | 0 | Camera trong scene chính và cài đặt chất lượng |
| SpriteGlow | 2 | 0 | 0 | 7 liên kết script trong 4 prefab game và shader viền |
| SharpZLib | 0 | 28 | 45 | 4 chỗ gọi giải nén và cấu hình tên tệp UTF-8 |
| Joystick Pack | 0 | 0 | 7 | 4 script Editor và 3 biến thể chỉ thấy ở prefab mẫu |
| MoonSharp | 0 | 0 | 257 | Chưa tìm thấy lời gọi trình thông dịch trên client |
| **Tổng** | **3** | **28** | **309** | **340 tệp chưa có trong bảng tiến độ tại mốc rà soát** |

## Phần cần port hoặc kiểm tra tiếp

**MobilePostProcess.** `MainGame.unity` dòng 1910 gắn `MobilePostProcessing.cs`. Component ban đầu tắt, nhưng `KTSystemSetting_Executor.cs` dòng 21–48 bật nó khi chất lượng hiệu ứng bằng 1. Scene bật bloom với lượng 0,3 và ngưỡng 0,5. Dòng 1943 dẫn đến `MobilePPS.mat`, dòng 11 của material dẫn đến `MobilePostProcess.shader`. Godot có tùy chọn ở `client/src/ui/settings.gd`. Cần so ảnh cùng vị trí camera và hiệu ứng sáng ở cả bốn mức, gồm chuyển từ mức 1 sang 0, 2, 3 và quay lại. Chỉ việc lưu lựa chọn chưa chứng minh hình ảnh tương đương.

**SpriteGlow.** Các dòng 1127 và 1241 trong `Leader.prefab`, 344 và 458 trong `OtherRole.prefab`, 638 và 737 trong `RolePreview.prefab` và 2576 trong `UIWelfare.prefab` đều trỏ tới `SpriteGlowEffect.cs`. Dòng 95 của script này lấy material qua `SpriteGlowMaterial.cs`. Script tra shader `Sprites/Outline` theo tên. `Weapon Glow Material.mat` dòng 24 cũng trỏ đến `SpriteOutline.shader`. Shader gốc nhân màu với alpha trước khi cộng ánh sáng. Sáu lớp trang bị trong ba prefab nhân vật đều đặt `AlphaThreshold = 1`. Godot dùng chung material trong `client/src/game/stage/equipment_glow.tres`, truyền texture theo lượt vẽ và màu theo từng lớp trang bị. `client/tests/sprite_glow.gd` kiểm tra giá trị pixel trên GPU cho nhân vật chính, người chơi khác, khung xem trước và lớp thường. Chạy bằng `godot --path client --rendering-method gl_compatibility --script "$PWD/scripts/gpu_checks.gd"` trên máy có màn hình. Phần logic nằm trong `scripts/test_effects_checks.gd`, chạy headless.

Riêng `UIWelfare.prefab`, đối tượng Icon có `RectTransform`. Theo `SpriteFromAssetBundle.cs` dòng 183–200 và 282–293, sprite được gán vào `Image`. `SpriteRenderer` vẫn trống, trong khi `SpriteGlowEffect` chỉ áp dụng cho `SpriteRenderer` có sprite. Do đó cấu hình màu đỏ và độ sáng 1000 trong prefab không tạo viền cho icon này.

## Thay bằng chức năng Godot

**SharpZLib.** `UILoadingResources.cs` dòng 572 và 591, `Map_Download.cs` dòng 146 và `UIGameResDownload.cs` dòng 222 gọi hai hàm đọc của `KTZipFileManager.cs`. `MainGame.cs` dòng 166 đặt UTF-8. Script lần theo tên kiểu từ `ZipInputStream`, `ZipEntry` và `ZipStrings` đến 28 tệp. Cột `evidence` cho biết đường đi từ kiểu gốc tới từng tệp. Đây là quan hệ ở cấp tệp. Ví dụ, `Inflater` nhắc tới `Deflater` nên tệp này được tính vào nhóm cần đối chiếu, dù chưa có bằng chứng game gọi luồng nén.

Đối chiếu `ZIPReader` trong `client/src/infra/content/archive.gd` và `client/src/infra/content/updater.gd` bằng gói có đường dẫn UTF-8, tệp rỗng, nhiều thư mục, tải dở, ZIP cắt ngắn và dữ liệu hỏng. Kiểm tra khả năng tiếp tục cập nhật và vào map sau khi tải lại. 45 tệp nằm ngoài đồ thị đọc, gồm các định dạng lưu trữ khác và phần ghi ZIP. Có hàm `CompressDirectory` và lời gọi nội bộ `ZipFolder`, nhưng chưa thấy mã game gọi đầu vào nén. Nếu phát hiện luồng ghi, phải đối chiếu riêng với `ZIPPacker`.

### Kết quả đối chiếu ZIP

| Trường hợp | Kết quả |
|---|---|
| Đọc bằng SharpZipLib gốc và giải nén bằng Godot | Khớp SHA-256 của 96 tệp trong 24 ZIP, kể cả đường dẫn tiếng Việt, chữ Hán, hai kiểu dấu phân cách, dữ liệu rỗng và mức nén 0 hoặc 9 |
| Đóng gói lại bằng Godot | Python đọc lại và đối chiếu danh sách đường dẫn cùng nội dung từng tệp .unity3d |
| Tải lại sau lỗi | Qua kiểm thử tải dở, sai mã băm, từ chối bản cập nhật hỏng, thử lại gói tùy chọn và tải lại bản đồ. Gói intro chỉ tải một lần qua hai lượt đọc danh mục |

Phạm vi trên là các luồng client sử dụng. Đồ thị phụ thuộc có cả khai báo kiểu mà các ca kiểm thử chưa gọi trực tiếp. Chưa xác nhận tương đương toàn bộ thư viện hoặc duyệt loại trừ.

Chạy lại sau khi chuẩn bị bộ tài nguyên và đặt biến `G` trỏ tới Godot.

```sh
PYTHONPATH=scripts python3 -c 'from compare_reference import compare; compare("archive","zip files",96,[])'
python3 scripts/test_resource_zip.py --godot "$G"
```

## Tay cầm đang dùng

[Pad](../../client/src/game/pad.gd) lấy vị trí núm theo giá trị analog sau khi giới hạn trục và vùng chết. Hướng điều khiển có thể bám trục trong khi núm vẫn di chuyển liên tục. [Bộ so sánh](../../scripts/reference/Stick.cs) chạy hai lớp Unity gốc với bộ mô phỏng canvas .NET. Đã kiểm tra 174 mẫu theo cấu hình prefab và 792 mẫu theo các tổ hợp trục, vùng chết và biên độ, mỗi mẫu ở tỉ lệ 1 và 0,5 trên Godot. Đây là kiểm tra tay cầm ảo. Chưa dùng tay cầm vật lý.

## Nhóm chưa thấy dùng trong game

**Joystick Pack.** `PlayZone_UI_Control.cs` dòng 381 nạp `UIJoyStick.prefab`. GUID dòng 285 trỏ tới `FloatingJoystick`, kế thừa `Joystick`. Ba biến thể Dynamic, Fixed và Variable xuất hiện trong prefab mẫu của plugin tại dòng 88. Bốn script trong `Scripts/Editor` phục vụ Inspector. Giữ kiểm thử kéo, thả và đổi ngón cho tay cầm nổi.

**MoonSharp.** Ngoài cây mã trình thông dịch, công cụ chưa thấy dấu tên đã dò, GUID của plugin hay tệp Lua cục bộ. Bốn đường dẫn Lua ở `Assets/config/npc.xml` đều có tệp tương ứng dưới `LuaScripts/` của Extension. Cây tên tệp ClientResources không có ứng viên Lua, DLL hoặc gói `Extension.unity3d` theo bộ lọc hiện tại. Theo kết quả quét 69.430 bundle bàn giao cùng quyết định duyệt, chỉ Config.unity3d chứa bốn đường dẫn .lua. `Loader_Monster.cs:48–64` bỏ qua LuaScriptFile. GameServer `c0f5a92` tiếp tục chạy Lua trong `KTLuaEnvironment_Methods.cs:59,90,125`. Không thay đổi xử lý hội thoại NPC và vật phẩm. [Bài kiểm tra](../../scripts/test_lua_dialog.gd) xác nhận các gói 50004–50006, 50030–50031, 50033 và khai báo 50136. Máy chủ chỉ có TEST và TEST_1 trong KTClientLuaPacketManager. Chưa có trace Unity Player tại commit đã ghim xác nhận 50136.

## Kiểm tra nạp động và assembly

- Trong `Assets/Scripts`, bộ dò reflection của `plugin_reach.py` tìm được một lần gọi `GetMethod` ở `AutoPathManager_Logic.cs` dòng 567 để lấy tên hàm gọi từ stack. Bộ dò bổ sung ghi nhận 709 vị trí gọi có tham số kiểu và 19 vị trí gọi không ghi tham số kiểu. Trong nhóm thứ hai có nạp bundle từ tệp và bộ nhớ, gồm `KTResourceManager.cs` và `ResourceLoader.cs`. Các số này đếm vị trí theo dòng và tên API.
- Có ba `.asmdef`, gồm một assembly SpriteGlow và hai assembly kiểm thử. Tham chiếu khai báo trực tiếp duy nhất là `UnityEngine.UI`. Script đọc 11 bản ghi tham chiếu assembly và 336 bản ghi tham chiếu kiểu từ năm DLL qua `PEReader`, không chạy mã trong DLL. Không có kết quả khớp tên plugin trong các bản ghi này. `zlib.net` là tham chiếu assembly riêng, khác thư viện C# SharpZLib.
- Kiểm kê tệp, GUID và chuỗi không phân giải được mọi tên ghép lúc chạy, nội dung nén trong từng bundle hay mã tải từ xa. Đồ thị ZIP dò tên kiểu tĩnh, có thể đếm dư hoặc bỏ sót alias. Thư mục con `tools/ResourceBuilder` là submodule riêng. Quyết định trên chỉ áp dụng cho MoonSharp phía client. Nếu phát hiện mã gọi động, cần rà lại các tệp liên quan.

## Chạy lại

Từ thư mục gốc repo, dùng Python 3, Git và .NET SDK 8. `INPUT_ROOT` trỏ tới thư mục cha chứa các checkout `Client`, `ClientResources` và `Extension` với các commit đã ghim.

```sh
python3 scripts/dependencies.py
python3 scripts/plugin_audit.py
python3 scripts/test_dependencies.py
python3 scripts/test_plugin_reach.py
python3 scripts/test_plugin_audit.py
```

Script kiểm tra lại `plugins.tsv` và `plugin-uses.tsv` nếu đã có, rồi ghi hai bảng cục bộ trong `out/migration`. Dùng `--out` để chỉ định thư mục khác. `plugin-audit.tsv` chứa từng đường dẫn, blob, trạng thái hiện tại, đề xuất và căn cứ. Lọc cột `ledger` bằng `TODO` để xem các tệp còn chờ xử lý. Ở lần rà ngày 16/12/2026 còn [337 tệp](https://github.com/TrdHuy/ktmcli/pull/128#issuecomment-7753276425), do 3 tệp hình ảnh đã chuyển sang PARTIAL. `PORT`, `GODOT` và `NO_USE_FOUND` chỉ là nhãn phân tích. `plugin-audit-links.tsv` chứa nguồn, dòng, loại tham chiếu và đích. Dòng 0 chỉ bằng chứng ở cấp tệp hoặc metadata. Nếu script báo thay đổi liên kết, cần xem lại bằng chứng trước khi cập nhật kết luận.
