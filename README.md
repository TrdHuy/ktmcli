# Wayfarer mobile field

[Architecture](docs/architecture.md) · [Build và phát hành](docs/release.md) · [Cài lên iPhone qua USB](scripts/ios-usb/README.md) · [Instructions for contributors](AGENTS.md)

One Godot project in `client/`, one Android package (`synclab.wayfarer`) and one local HTTP origin. A clean install needs the authorized resource inputs. The APK contains the renderer, controls, session driver and bootstrap. No gameplay artwork or account credentials ship in it.

## Prepare local inputs

Use Godot 4.7.2 standard with matching export templates, Python 3.12, .NET SDK 8 and Git. Set `INPUT_ROOT` to a directory containing these checkout names or symlinks. The pinned commits in [inputs.py](scripts/inputs.py) are read directly with Git. Working tree changes are ignored.

| Checkout | Pinned input | Use |
|---|---|---|
| ClientResources | 2aeeb16 | Android map tiles, UI, NPC and character bundles |
| Client | 67914e6 | Unity action layer order and NPC direction flags |
| Extension | a412d09 | Per-map configuration: collision grid, zones, portals, rules and map points |

The owners supply read access separately. Partial clones need permission to fetch missing blobs. Keep the input directory, local settings and generated data outside version control.

```bash
export G=/absolute/path/to/godot
export INPUT_ROOT=/absolute/path/to/checkouts
python3 -m venv out/env
source out/env/bin/activate
python3 -m pip install -r scripts/requirements.txt
bash scripts/verify.sh
python3 scripts/test_access.py
```

Game luôn kèm thư viện ktmcore. Chạy `git submodule update --init --recursive` và `bash native/build.sh linux` trước các lệnh trên, thêm `bash native/build.sh android` trước khi đóng gói APK. Xem [native/README.md](native/README.md).

Các bài kiểm chia làm hai nhóm. CI (`core.yml`) chạy `bash native/check_all_tests.sh`, gồm mọi `scripts/test_*.gd` không cần gói nội dung, trong đó có 15 bài `test_*_checks.gd` tách từ `app/check.gd` cũ. Nhóm cần gói nội dung thật hoặc dữ liệu C# gốc chạy tay theo bảng trong [native/README.md](native/README.md#bài-kiểm-phải-chạy-tay).

Verification needs free loopback ports 41980 and 28761. It checks dependency edges, imports the project and exercises protocol, touch, equipment and NPC animation through the headless client. Use `python3 scripts/fixture.py` for content preparation alone. A second run checks pinned revisions, conversion code, library versions and output hashes before reusing the packs. It resets the test origin to v1. Missing inputs stop the command. `out/http/prepared.json` records the hashes.

## Build Android once

Use JDK 17, Android SDK 36, Build Tools 36.1.0 and set `ANDROID_HOME`. Run after importing the project. For repeat installs with a stable signing key, set Godot's release keystore environment variables (path, user and password) outside Git. Without them the script creates and removes a temporary key suitable for a clean emulator.

```bash
bash scripts/package.sh
sha256sum -c out/SHA256SUMS
```

Keep `out/field.apk` when changing only server data or test cases. Re-export for changes to application code, presets, engine, templates or signing.

## Run the same APK

In one terminal run `python3 scripts/serve.py`. For login, set `SESSION_CONFIG` before starting the server to an authorized local JSON file. The allowed fields are `sdk_port` and `game_port` (numeric forwarded device ports), plus the two protocol strings `login_marker` and `verify_marker`. Keep the file private. Only use this development server on a trusted workstation and isolated test devices. The local endpoint returns those four fields on request. Enter the test account in the app. Without the file the map still works and authentication cannot complete.

In a second terminal use a fresh disposable Android 11 x86_64 emulator with 1080×1920 display, landscape rotation 1 and the SDK platform tools on PATH. Check the serial before running.

```bash
export ANDROID_SERIAL=emulator-5584
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
python3 scripts/android_matrix.py out/field.apk
```

The test installs once, verifies the installed digest, forwards port 41980 and changes only the server responses. It checks cold load, restart, single-pack update, invalid hash, short transfer, incompatible catalog, two-finger input, two sets and the optional outfit cache. Review `out/android-pair.png`, `out/outfit.png` and `out/requests.log`. The final launch restores v2. Run one device at a time while changing origin modes.

For manual checks on a separate device, select its ADB serial, install the same APK and forward `adb reverse tcp:41980 tcp:41980`. For the isolated login test also forward the SDK and game ports to the local tunnels, for example `adb reverse tcp:41970 tcp:41970` and `adb reverse tcp:41911 tcp:41911`. Open the app, enter the QA account, tap **Đăng nhập**, then select the character. Confirm map 6 using the app's ENTER_OK log. Movement and combat in this PoC are local. Remove test port forwards when finished.

This revision covers local Android. Earlier hosted screenshots and the previous two-package test results describe older revisions.

[Theo dõi migration và cách chạy kiểm tra độ phủ](docs/migration/README.md)

### Bộ hình giao diện Thủy Mặc

Client tải `regions/ui.json`, rồi gói `chung` và gói font, cùng các gói hình khác. Gói nào chưa có trong máy thì tải ngay trong màn tải, có tiến độ, nên lần mở đầu đã đủ hình (khoảng 80 MB). Tải chậm vẫn chờ; mạng đứng yên 8 giây, hoặc thiếu, hỏng gói `chung` hay font thì phiên đó dùng giao diện cũ. Gói đã có trong máy thì không tải lại. `client/src/ui/kit.gd` là chỗ duy nhất tra hình theo `nhóm/món`. Hiện có hộp hỏi (`message_box.gd`), Hành Trang (`bag.gd`), hội thoại NPC (`conversation.gd`), chi tiết món và kỹ năng (`item_details.gd`), hộp hệ thống (`dialog_frame.gd`), Mất Kết Nối (`disconnected.gd`), hồi sinh (`revival.gd`), dòng báo và dải chạy ngang (`notifications.gd`), vật phẩm vừa nhận (`reward_hint.gd`), Nhân Vật, Kỹ Năng, rèn đúc, các bảng xã hội, Nhiệm Vụ, kho, tiệm NPC, Kỳ Trân Các, bày bán, giao dịch, Thiết Lập Hệ Thống, Tự Đánh, hoạt động, quay sò, xếp hạng, Chúc Phúc, Bản Đồ, Phúc Lợi và cả màn chính (`hud_dress.gd`) dùng bộ hình này.

Gói `chan-dung`, `ky-nang`, `trang-bi`, `vat-pham`, `bieu-cam`, `nhan-ten`, `hud`, `nhan-vat`, `hoat-dong`, `xa-hoi` và `vao-game` thiếu hay hỏng gói nào thì chỉ các màn dùng gói đó giữ hình cũ. `chan-dung`, `ky-nang`, `trang-bi`, `vat-pham` và `bieu-cam` thay chân dung, icon kỹ năng, icon vật phẩm và biểu cảm chat theo từng món, món thiếu giữ hình cũ. `hud` và `nhan-vat` dùng cho bảng Nhân Vật, Kỹ Năng và rèn đúc, `hoat-dong` dùng cho Mất Kết Nối, hồi sinh, tiệm NPC, Kỳ Trân Các, Thiết Lập Hệ Thống và các bảng hoạt động, xếp hạng, Bản Đồ, Phúc Lợi; bảng nào thiếu một món thì cả bảng giữ hình cũ, màn chính cũng vậy.

**Nhãn trên đầu** (KiemTheMobile#335): gói `nhan-ten` có khung, shader và hiệu ứng cho tên, bang hội, danh hiệu, tài phú, quan hàm, thanh máu, biển bày bán và tên đồ rơi. Tên đồ rơi giữ màu server gửi, đồ quý (khác màu trắng và xanh lá) có khung. Client nạp gói trong màn chờ vào map đầu tiên và giữ tới khi thoát game. Gói thiếu, hỏng, máy không vẽ được một hiệu ứng, hoặc map đã sẵn sàng mà 3 giây sau chưa nạp xong thì vào game bằng nhãn cũ, lý do ghi ở dòng `NAME_PLATES` trong log. Bản debug hoặc bản có feature `qa_shortcuts` có nút **Nhãn mới** cạnh nút Trang phục trong Thiết Lập để tắt và so sánh; nút chỉ nhớ trong lần chạy đó và không gửi gì lên server. Bật lại thì đợi lần qua map kế tiếp. `scripts/test_name_plates.gd` kiểm phần này, thêm `--packs=<thư mục có nhan-ten.zip và font.zip>` để chạy với gói thật.

Hình trong `client/app/boot/assets/` là hình tự vẽ, chép từ repo Sketch (`UI/ThuyMac/asset/icon/xuat/hiep/` và `UI/ThuyMac/asset/vao-game/mon/logo.png`, commit `4824fd67`). `splash.png` là màn bật app: logo đặt trên khung 2230x1080, đúng chỗ màn mở đầu vẽ logo. `splash_icon.png` là hình của màn chờ Android 12+. APK dựng sẵn không cho đổi màu nền màn chờ này, nên hình là một đĩa giấy đục.

Màn mở đầu, màn tải và màn đọc dữ liệu hiện trước khi tải được gì, nên bốn hình của chúng nằm sẵn trong app: `client/src/infra/content/opening.zip`, dựng bằng `python3 scripts/opening_pack.py <thư mục UI/ThuyMac/asset của Sketch>`.

```sh
"$G" --headless --path client --script "$PWD/scripts/test_interface_kit.gd" -- --packs=<thư mục có chung.zip và font.zip>
```

Bỏ `--packs` thì test chạy bằng hình tự sinh. `scripts/test_first_run.gd` thử lần mở đầu với một máy chủ HTTP nhỏ: mạng chậm, mạng đứng, thiếu gói. Chụp màn bằng `scripts/window_capture.gd` với một tên trong `OPENERS` của file đó. Các màn trước khi vào game chụp bằng `scripts/login_capture.gd` (có đo tương phản) và `scripts/startup_capture.gd`. Ngoài các hình nói trên, không đưa hình và font của bộ này vào repo.

### Bảng giao diện dựng từ prefab Unity

`scripts/panel_layouts.py` đọc prefab ở commit ghim, sinh `panels.json` và ảnh ghép `panel_<tên>.webp` vào gói `world`. Client nạp vào `visuals.panels` của `Assets`, còn `client/src/ui/prefab_view.gd` dựng thành cây Control và tra node theo đường dẫn trong prefab. Gói cũ thiếu các file này vẫn chạy được.

Để thêm một bảng, thêm một dòng vào `PANELS` rồi chạy script. Gặp thành phần chưa hỗ trợ, script dừng và in đường dẫn từng node.

```sh
python3 scripts/panel_layouts.py out/panels
python3 scripts/test_unity_prefab.py
"$G" --headless --path client --script "$PWD/scripts/test_prefab_view.gd"
python3 scripts/panel_compare.py --reference <ảnh chụp client Unity>
```

`panel_compare.py` cần màn hình hoặc Xvfb. Script đặt ảnh Godot cạnh ảnh Unity và in độ lệch từng ô vào `out/panel-compare`. Không đưa ảnh này lên repo công khai.

Danh sách cuộn dùng dòng mẫu có sẵn trong prefab: `add()` nhân bản một dòng, `clear()` bỏ các dòng đã thêm. Chữ dài thì dòng tự cao lên và đẩy các dòng sau xuống. Chữ ngoài danh sách thu nhỏ cho vừa ô.

Bảng Nhân Vật trong game dùng khung này qua `client/src/ui/role_window.gd`. Gói thiếu bố cục hoặc thiếu node cần dùng thì `profile.gd` giữ bảng vẽ bằng code. `scripts/role_panel_capture.gd` mở chính client với một nhân vật giả, bấm qua các tab và chụp lại, không cần máy chủ game:

```sh
"$G" --headless --path client --script "$PWD/scripts/test_role_window.gd"
python3 scripts/serve.py &
"$G" --path client --resolution 1920x1200 --script "$PWD/scripts/role_panel_capture.gd" -- \
    --ktm-origin=http://127.0.0.1:41980/ --out=<thư mục> --name=tablet
```

Thêm `--watch` để chụp ở chế độ khán giả, `--big` để thử số dài nhất.

Bảng Bản Đồ dùng khung này qua `client/src/ui/map_window.gd`. Hình bản đồ, điểm đánh dấu và danh sách địa điểm do client tự vẽ, nên trong `PANELS` các phần đó khai là `hold` (giữ số đo và hình làm mẫu, không dựng node) hoặc `drop` (bỏ hẳn). Gói thiếu bố cục thì `local_map.gd` giữ bảng vẽ bằng code.

`client/src/ui/keyboard_lift.gd` nâng giao diện lên khi bàn phím ảo che ô đang gõ, dùng chung cho mọi ô nhập và không cần gói nội dung mới.

```sh
"$G" --headless --path client --script "$PWD/scripts/test_map_window.gd"
"$G" --path client --resolution 2504x2256 --script "$PWD/scripts/map_panel_capture.gd" -- \
    --ktm-origin=http://127.0.0.1:41980/ --out=<thư mục> --name=fold --keyboard=0.5
```

Thêm `--old` để chụp giao diện khi gói chưa có bố cục. Nguồn nội dung cần có thêm gói `regions`.

Bảng cộng điểm tiềm năng mở từ bảng Nhân Vật dùng khung này qua `client/src/ui/allocation_window.gd`, test bằng `scripts/test_allocation_window.gd`. Chụp bằng `scripts/window_capture.gd --panel=tiem-nang`, tham số khác như `role_panel_capture.gd`.

Bảng Nhiệm Vụ dùng `client/src/ui/quest_window.gd`: nhánh chính có hơn 400 nhiệm vụ nên chỉ dựng đủ số dòng phủ khung nhìn rồi dùng lại khi cuộn. `item_slot.gd` là ô vật phẩm chung cho các bảng dựng từ prefab. Test bằng `scripts/test_quest_window.gd`, chụp bằng `--panel=nhiem-vu`.

Bảng Hộp Thư dùng `client/src/ui/mail_window.gd`. Test bằng `scripts/test_mail_window.gd`, chụp bằng `--panel=hop-thu`.

Bảng Hảo Hữu dùng `client/src/ui/friends_window.gd`. Nút "Kết Bạn Nhanh" mở danh sách lời mời đang chờ, như `UIFriendBox.cs`. Test bằng `scripts/test_friends_window.gd`, chụp bằng `--panel=hao-huu`.

Bảng Tán Gẫu dùng `client/src/ui/chat_window.gd`. Test bằng `scripts/test_chat_window.gd`, chụp bằng `--panel=tan-gau`.

Bảng Phúc Lợi dùng `client/src/ui/welfare_window.gd`. Hình trong sáu tab đã có sẵn ở ảnh khác của gói nên `places` chỉ lấy chỗ đặt và kiểu chữ, các trang cũ nhận qua `arrange()`. Test bằng `scripts/test_welfare_window.gd`, chụp bằng `--panel=phuc-loi`.

Kỳ Trân Các dùng khung này qua `client/src/ui/token_window.gd`: hàng tab, lưới món và gói nạp là các bản sao của mẫu trong phần `hold`, `stamp()` nhân bản và `stack()` xếp lại tên, giá khi tên dài hai dòng. Chụp bằng `scripts/shop_panel_capture.gd`, test bằng `scripts/test_token_window.gd`.

Font UTM Cafeta của bản Unity mặc định đi kèm gói (`panel_font.ttf`), không nằm trong repo này. Đặt `PANEL_FONT=0` khi chạy `fixture.py` hoặc `panel_layouts.py` để bỏ font, khi đó client dùng font mặc định của Godot. Metadata của font ghi miễn phí nhưng cờ `fsType` hạn chế nhúng, nên phải xác nhận quyền trước khi phát hành công khai.

### Bản đồ và nhân vật trong vùng

Sau khi chuẩn bị đầu vào theo phiên bản đã ghim, chạy từ thư mục gốc trong môi trường Python của dự án.

```sh
python3 scripts/map_packs.py --workers 4
python3 scripts/music_packs.py
python3 scripts/test_map_packs.py
python3 scripts/field_actors.py --actions
python3 scripts/test_field_actors.py --actions
python3 scripts/layer_packs.py --workers 3
python3 scripts/test_layer_packs.py
"${GODOT:-godot}" --headless --path client --script "$PWD/scripts/test_components.gd"
python3 scripts/minimaps.py
python3 scripts/test_minimaps.py
python3 scripts/world_art.py
python3 scripts/unit_audio.py
python3 scripts/spell_packs.py
python3 scripts/spell_audio.py
python3 scripts/aura_packs.py
python3 scripts/cast_audio.py
"${GODOT:-godot}" --headless --path client --script "$PWD/scripts/test_spells.gd"
```

Lần đầu, chạy đủ hai lệnh về lớp trang phục để tạo và kiểm tra chỉ mục cho mọi động tác. Nếu bị gián đoạn, chạy lại lệnh chuyển đổi. Script dùng lại từng gói theo mã Git của tệp nguồn và phiên bản bộ chuyển đổi sau khi kiểm tra dung lượng và SHA-256. Để chỉ xử lý một số động tác, truyền tên động tác vào sau `scripts/layer_packs.py`. Các chỉ mục và gói nằm trong `out/regions`.

### Kiểm tra độ đầy đủ và lưu gói lên git

Đối chiếu toàn bộ bundle `.unity3d` của Client.Resources_001 với các gói đã tạo. Lệnh báo lỗi khi thiếu hoặc hỏng gói game có dùng, và ghi kết quả từng file vào `out/audit.csv`. Thêm `--find <chuỗi>` để tra gói của một bundle.

```sh
python3 scripts/audit_content.py
```

Bundle giao diện không chuyển 1-1 nên nằm trong nhóm `XEM TAY`.

Tìm hình trong suốt hoàn toàn trong mọi gói ở `out/regions`:

```sh
python3 scripts/audit_content.py --images
```

`scripts/fixture.py` cũng kiểm bốn gói chính và dừng khi có hình như vậy.

Gói được lưu ở nhánh `godot` của Client.Resources_001, đặt tên theo đường dẫn Unity, ví dụ `character/Female/Armor/armor00/DartThrow_0.zip`. `export` tạo cây tên dễ đọc từ `out/regions` và `out/http/v2`. `publish` dựng lại bộ tên SHA-256 cho CDN từ cây đó. Cả hai cần thư mục đích trống.

```sh
python3 scripts/content_tree.py export <thư mục cây>
python3 scripts/content_tree.py publish <thư mục cây> <thư mục CDN>
```

Client vẽ nhân vật mặc `armor00` và `helm00` bằng tấm ghép sẵn trong `base/actors.zip`. Khi đổi các lớp `armor00`, `helm00`, `kongshou` hoặc `danshoujian01` trong cây, ghép lại tấm đó rồi mới commit:

```sh
python3 scripts/content_tree.py outfit <thư mục cây>
```

`publish` và `content_sync.py` từ chối cây có `base/actors.zip` cũ hơn các lớp trên.

Khi nén lại hay xếp lại các lớp trên thì cũng chạy `outfit`, vì mã băm của gói đổi dù hình giống hệt.

Gói ASTC 4x4 của nhân vật (KiemTheMobile#361) nằm ở `astc4x4/character/...` với chỉ mục `index/layers-<động tác>.astc4x4.json`. Quái, kỹ năng và hiệu ứng nằm ở `astc4x4/{monster,skill,effect}/...` với chỉ mục `units*.astc4x4.json`, `spells.astc4x4.json`, `auras.astc4x4.json`. `actors.zip` và `outfit.zip` nằm ở `astc4x4/base/` với chỉ mục `base.astc4x4.json`, không theo khóa `textures`. Khóa `"textures": {"astc4x4": 1}` trong `index/layers.json` bật loại gói này, bỏ khóa thì client dùng PNG từ lần mở sau. Log `TEXTURES` cho biết máy đang dùng loại nào. Máy chủ gói phải chạy bản `serve.py` cho phép tên chỉ mục này, bản cũ trả 404 và client dùng PNG.

```sh
"$G" --headless --path client --script "$PWD/scripts/test_texture_profiles.gd"
```

Trên server asset, `content_sync.py` chuyển sang đúng một commit của nhánh đó. Lệnh chỉ tải file server chưa có, kiểm tra xong mới chuyển, và hỏi lại nếu commit đổi tường hoặc cổng của map. Cần `gh` đã đăng nhập tài khoản đọc được repo.

```sh
python3 scripts/content_sync.py --root <thư mục asset> version
python3 scripts/content_sync.py --root <thư mục asset> sync [commit]
```

`serve.py` phục vụ bản đang chọn khi truyền `<thư mục asset>/current/main` và đặt `PACKS=<thư mục asset>/packs`.

Máy chủ local `scripts/serve.py` đọc các gói trong `out/regions`. Client lấy hình đứng theo mã và hướng của NPC, quái và cổng gần màn hình. Nếu thiếu hình, client bỏ qua clip đó. Bộ chuyển đổi dùng lại các gói đã kiểm tra theo mã băm.
Khi đã vào game, chạm tên bản đồ ở cạnh trên để mở bản đồ khu vực. Chạm một điểm trên ảnh hoặc nhập tọa độ ô rồi chọn **Đến**. Ảnh thu nhỏ là gói tùy chọn, dùng chung theo mã băm.

### Kiểm tra hiệu ứng và âm thanh

Dùng cùng phiên bản dữ liệu đầu vào với phần địa hình. Các lệnh từ `unit_audio.py` đến `cast_audio.py` ghi chỉ mục và gói vào `out/regions`. Chạy lại nhóm lệnh này khi thay đổi dữ liệu kỹ năng, hiệu ứng hoặc âm thanh. Giữ thư mục đầu ra để trình đóng gói kỹ năng tái sử dụng các gói đã có theo mã nội dung.

Đọc riêng số tham chiếu thiếu trong báo cáo tạo gói. `test_spells.gd` chỉ kiểm tra khả năng nạp các gói có trong chỉ mục. Bài kiểm tra này không xác nhận tất cả tham chiếu đều có tệp nguồn hay âm thanh phát đúng thời điểm trên thiết bị.

### Kiểm thử và nghiệm thu Android trên tablet

Dùng cùng một tablet cho các đợt tích hợp, đo hiệu năng và nghiệm thu cuối. Chỉ chạy các lệnh bên dưới trên ứng dụng QA. Giữ nguyên dữ liệu, thiết lập hệ thống và cache qua các lượt.

Dùng SM-X236B ở chế độ ngang 1920×1200, đã mở khóa và cho phép ADB. Trỏ các cổng local 41911, 41970 và 42980 đến SDK, máy chủ game và CDN QA tương ứng. Dùng hồ sơ QA riêng, nhập sẵn `QA_USER` và `QA_PASSWORD` qua môi trường riêng của máy dev. Cần `adb` và `aapt` từ Android SDK.

```sh
python3 scripts/tablet_smoke.py --serial "$TABLET_SERIAL" --apk "$APK"
```

Sau khi bắt đầu chạy ứng dụng, script đóng riêng app QA khi hoàn tất, gặp lỗi hoặc nhận SIGTERM, rồi kiểm tra tiến trình đã dừng. Nếu ADB mất kết nối hoặc thiết bị không đúng mẫu, script báo lỗi. CI chạy `python3 scripts/test_tablet_cleanup.py` bằng thiết bị giả lập trong mã kiểm thử.

Script giữ dữ liệu và cache, chỉ cài đè khi APK khác, thêm chuyển tiếp ADB nếu chưa có rồi mở lại ứng dụng QA. Luồng thử đi qua đăng nhập, chọn nhân vật, vào bản đồ và mở túi. Script dừng khi ứng dụng mất tiêu điểm trước thao tác. Thêm `--team` để mở và đóng bảng đội trước khi mở túi, hoặc `--team-image /tmp/team.png` để lưu riêng ảnh bảng đội. Với nhân vật QA riêng ở bản đồ 6, thêm `--gates` để đi bộ qua cổng 6 → 28 → 6. Nhân vật sẽ đứng gần cổng khi hoàn tất, vị trí có thể được máy chủ lưu. Mặc định không chụp ảnh. Thêm `--evidence /tmp/map.png` để lưu ảnh bản đồ và túi. Chỉ dùng `--guest` khi màn đăng nhập trống. Kiểm tra và che thông tin riêng trước khi chia sẻ ảnh.

Để kiểm tra lỗi gián đoạn, dùng `--gates --gate-rounds 9`. Mỗi vòng gồm hai lần nhập tọa độ riêng, đi từ bản đồ 6 sang 28 rồi quay lại. Script dừng ở chặng lỗi đầu tiên. Khi dùng `--evidence`, chỉ vòng đầu lưu ảnh hai cổng. Mặc định `--gates` chạy một vòng.

### Đo thời gian tải trên bản QA

Bản phát hành mặc định tắt phép đo này. Dùng đường dẫn tuyệt đối cho Godot và khóa ký QA trùng với ứng dụng trên tablet. Script tạo bản sao tạm có tính năng `qa_load_perf`, giữ nguyên preset gốc và APK thông thường.

```sh
bash scripts/package_load_perf.sh
python3 scripts/tablet_smoke.py --serial "$TABLET_SERIAL" --apk out/field-perf.apk --perf --team --gates
```

Để kiểm tra thêm âm thanh đăng nhập, bảng ảnh đại diện, tin nhắn trống, cửa sổ cài đặt và nhịp đồng hồ 831, chạy lượt mở rộng sau. Lưu ảnh trong thư mục tạm ngoài Git, chỉ đăng ảnh đã soát nội dung. Lượt này không gửi tin nhắn, thay ảnh hay lưu cài đặt.

```sh
mkdir -p out/qa
python3 scripts/tablet_smoke.py --serial "$TABLET_SERIAL" --apk out/field-perf.apk \
  --perf --login-audio --team --portrait-image out/qa/portrait.png --chat \
  --settings-image out/qa/settings.png --gates --clock
```

Runner thêm `--ez ktmLoadPerf true` khi khởi chạy. Bỏ `--perf` để kiểm tra cùng APK không ghi log đo tải. Trên bản web phát triển, thêm `ktmLoadPerf=1` vào query. Mỗi hành trình có một số `flow` riêng trong log `[KTMLoadPerf]`.

| Cần đo | Cách đọc |
|---|---|
| Người chơi chờ | `summary totalMs` theo từng hành trình. `startup` tính từ đồng hồ Godot đến lúc đặt giao diện đầu, `login` đến danh sách, `enter_game` và `portal` đến khung hình sau khi đóng màn tải. |
| Tài nguyên | `resources` ghi thời gian HTTP, dung lượng tải thành công, số gói dùng cache và thời gian đọc dữ liệu chính. Khi khởi động, `config_group` tách thời gian đọc theo nhóm và bỏ thời gian đợi khung hình giữa các lần cập nhật tiến độ. Nhạc bản đồ có giai đoạn riêng. Số đo chưa bao gồm mọi tài nguyên tải nền. |
| GameServer | `server_receive ms` từ lúc gửi tới phản hồi cùng lệnh, gồm cả truyền tải và xử lý phía máy chủ. Lệnh vào bản đồ dùng cập nhật tốc độ nhân vật làm mốc. |
| Client dựng hình | Xem thời gian cấu hình cảnh, chờ hình và `overlay_closedMs` đến hết khung hình. `first_step` có thể bao gồm thời gian người chơi chưa thao tác. |

Khi đo qua cổng, `portal` bắt đầu ngay trước khi gửi yêu cầu 123 và kết thúc ở `frame_post_draw` đầu tiên sau khi đóng màn tải. Mỗi lần gửi lại bắt đầu một phép đo mới. Thời gian đi đến cổng và các lần thử trước nằm ngoài số đo này. Nếu thấy `portal_pending`, đối chiếu cả lần thử trước.

`MAP_PRESENTED wait_ms` chỉ đo giai đoạn cuối từ `map_entry.begin` đến khi đủ điều kiện đóng màn tải, bao gồm khoảng chờ tối thiểu 350 ms. Để báo thời gian người chơi chờ qua cổng, lấy `totalMs` trên dòng `summary journey=portal` có `result=world_frame`.

Các phép đo có thể chồng thời gian. Không cộng từng lệnh mạng vào tổng thời gian chờ. Giữ riêng kết quả có cache và tải mới.

## Mobile preview

Pull requests run source checks without private inputs. For the APK and iPhone simulator smoke test, select a reviewed branch in **Mobile preview → Run workflow**. The manual preview job uses the `port-smoke` environment and reuses the repository secret `KIEMTHE_PROJECT_TOKEN` for the input preparation step. In addition to project access, the token needs Contents and Metadata read access to the three pinned repositories under the repository owner. Restrict deployments to trusted branches. The environment rules apply to this job, while the repository secret remains available to other eligible workflows. The preparer fetches the pinned revisions into the temporary runner directory. It never commits or uploads source bundles. The simulator starts a local origin and waits for the map-ready marker before saving `iphone.png`. A code check alone does not establish a device pass.

## License

All rights reserved. This repository is public for viewing only. No use, copying, modification or distribution is allowed without prior written permission. See [LICENSE](LICENSE).
