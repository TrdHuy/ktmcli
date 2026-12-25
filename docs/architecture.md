# KTMCli — Kiến trúc v2

> [!CAUTION]
> **CRITICAL: CẤM SỬA FILE NÀY KHI CHƯA ĐƯỢC OWNER CHO PHÉP.**
>
> Đây là hợp đồng kiến trúc của dự án. Mọi thay đổi trong file, kể cả sửa câu chữ, đều phải xin phép owner và được
> đồng ý rõ ràng **trước khi sửa**. Quy định này áp dụng cho mọi agent và người đóng góp.
>
> Nếu mã không khớp với file này thì sửa mã, hoặc dừng lại và hỏi owner. Không sửa file để hợp thức hóa mã.
> PR có thay đổi file này phải ghi rõ nội dung thay đổi và dẫn link tới sự đồng ý của owner.

Kiến trúc này theo đúng khung của ktmbot (`docs/architecture.md` §7–§9 của ktmbot): modular monolith phân cấp,
contract-first. Chỗ khác ktmbot là do GDScript và Godot, ghi rõ ở từng mục.

## 1. Modular monolith phân cấp, contract-first

**Mọi folder trong `client/src/`, ở mọi cấp, là một module**, trừ chính các folder `contract/` và `tests/`, và folder chỉ
chứa ảnh hoặc dữ liệu, không có code ở mọi cấp bên dưới. Mỗi module gồm:

```text
<module>/
  AGENTS.md      module làm gì, contract cung cấp và contract dùng, cách test riêng, điều cấm
  module.gd      cửa duy nhất của module: hàm tạo module và tên các kiểu trong contract/
  contract/      chỉ interface và kiểu dữ liệu module cung cấp cho cha; không có logic
  tests/         test riêng của module, mock các module con qua contract của chúng
  ...            cài đặt bên trong, file lắp ráp và các module con
```

Bố cục:

```text
client/
  project.godot  export_presets.cfg
  app/           điểm vào: main.tscn, main.gd, check.gd. Chỉ gọi vào src/module.gd
  src/
    AGENTS.md  module.gd  contract/  tests/
    client_app.gd        file lắp ráp: dựng và nối các module con
    flow/                quyết định phiên và cấu hình (folder app/ hiện nay, đổi tên)
    ui/                  trình bày và hàng đợi intent
    game/                mô phỏng, vẽ, cử chỉ
    infra/               IO và quan sát thiết bị
  libs/<tên>/src/        thư viện độc lập hoàn toàn, cấu trúc y hệt src/
```

Thư viện nằm trong `client/` vì Godot chỉ nạp file dưới `res://`. Công cụ, tài liệu và GitHub automation nằm ngoài
`client/`. File sinh ra, fixture server, bản export tạm và log nằm trong `out`. ResourceBuilder sở hữu việc đóng gói và
phát hành gói nội dung. Bộ chuyển đổi trên máy đọc các bundle và XML có phiên bản từ ba checkout được ghim. Origin test
chỉ đổi dữ liệu phục vụ cho cùng một ứng dụng.

Quy tắc:

1. **Phụ thuộc một chiều.** Module cha chỉ dùng `module.gd` của module con trực tiếp. Module con không biết cha và mọi
   tổ tiên: không preload gì của cha, kể cả `module.gd` hay `contract/` của cha. Hai module anh em không gọi nhau trực tiếp; cha nối
   chúng.
2. **Mỗi module một cửa.** Một file trong module M chỉ được `preload`, `load` hoặc `extends`:
   - file của chính M (không tính phần bên trong module con);
   - `module.gd` của module con trực tiếp của M;
   - `src/module.gd` của một thư viện trong `libs/` (quy tắc 9);
   - lớp của engine và lớp `Ktm*` của ktmcore.

   File trong `contract/` chỉ tham chiếu `contract/` của cùng module hoặc `module.gd` của thư viện. Tham chiếu tới file
   trong repo viết bằng đường tương đối để cổng CI kiểm được; riêng `.tscn` và `.tres` được dùng `res://`, vẫn kiểm
   ranh giới module. Cấm `class_name` và Autoload, vì chúng tạo tên toàn cục đi
   vòng qua ranh giới.
3. **Ép bằng CI.** GDScript không có target build theo module, nên cổng kiến trúc (§2.1) là chỗ ép duy nhất.
4. **Cửa của module.** `module.gd` chỉ chứa hàm tạo (ví dụ `static func make(config)`) và `const` đặt tên cho các file
   trong `contract/` mà bên ngoài cần; không có logic. Cha tạo con và lấy kiểu của con đều qua file này.

   ```gdscript
   # game/quest/module.gd
   const Quests = preload("contract/quests.gd")
   static func make(config) -> Quests:
       return preload("quests.gd").new(config)

   # game/field.gd
   const Quest = preload("quest/module.gd")
   var quests: Quest.Quests = Quest.make(config)
   ```
5. **Kiểu dữ liệu dùng chung** cho nhiều module đặt trong một thư viện ở `libs/`, không đặt ở `contract/` của tổ tiên.
   Port chỉ một module cần thì module đó tự khai báo trong `contract/` của nó (quy tắc 8).
6. **Module không cần thiết thì gộp.** Folder quá nhỏ, không có gì đáng khai báo trong contract, thì gộp vào cha. Scene
   đặt cạnh script của tính năng.
7. **Test trong từng module** (`<module>/tests/`), độc lập, mock module con theo contract, chạy bằng script nằm ngoài
   `client/`. Test liên module và test với
   server thật nằm ở `client/tests/`. Bản export không chứa `tests/` và `app/check.gd`.
8. **Cha nối anh em bằng file lắp ráp.** Việc dựng và nối các module con nằm trong một file lắp ráp đặt ngay trong folder
   cha (ví dụ `src/client_app.gd`). Đây là nơi duy nhất thấy contract của cả hai module anh em.
   - Module con cần đưa dữ liệu hoặc gọi ra ngoài thì tự khai báo port trong `contract/` của chính nó (lớp `@abstract`),
     hoặc dùng interface trong một thư viện khi nhiều module cùng dùng.
   - File lắp ráp chuyển cài đặt của anh em này thành port của anh em kia (adapter), rồi đưa vào lúc dựng.
9. **Thư viện độc lập hoàn toàn.** Thư viện trong `libs/` theo đúng quy tắc 1–8 bên trong nó. Thư viện không tham chiếu
   gì trong `src/`, `app/` hay thư viện khác. Hai thư viện cần chung một kiểu dữ liệu thì gộp làm một, hoặc mỗi thư viện
   khai báo kiểu riêng và module trong `src/` tự chuyển đổi. Chỉ đặt logic vào thư viện khi ít nhất hai module ở hai
   nhánh khác nhau cùng cần.

`contract/` trong GDScript gồm: lớp `@abstract` chỉ có hàm `@abstract`, lớp dữ liệu chỉ có biến, `enum` và `const`.

### Chiều gọi

Chỉ tổ tiên chung gần nhất điều phối các module ngang hàng. Module con trả giá trị, mở snapshot hoặc sở hữu hàng đợi dữ
liệu; bên gọi poll hoặc await kết quả. Không con trỏ service, message thực thi được, tham chiếu lên cha, tìm node
ngược lên, event bus hay signal handler xuyên module. Callback vòng đời của engine và sự kiện nút bấm nội bộ được phép
trong module sở hữu chúng. Nhận input từ engine không cho phép gọi tổ tiên.

```gdscript
# Đúng
infra.start_update(flow.config())
ui.show_update_status(infra.get_update_status())

# Sai
world.install_http_client(infra)
updater.finished.connect(main.show_world)
get_parent().enter()
```

## 2. Ép và chuyển đổi

### 2.1 Cổng CI kiến trúc

`scripts/architecture_gate.py` chạy ở mọi PR và push, thay `scripts/boundaries.py`. Nó kiểm:

1. Tham chiếu theo quy tắc 1, 2, 9 trên mọi file `.gd`, `.tscn`, `.tres`, `.gdshader` của `client/`.
2. Mỗi folder trong `src/` và `libs/<tên>/src/` (trừ `contract/`, `tests/` và folder không có code) có `AGENTS.md`, `module.gd`, `contract/`, `tests/`.
3. `contract/` không có logic; `module.gd` chỉ có hàm tạo và `const`.
4. Không `class_name`, Autoload hay tra cứu node lên cha.
5. `game/`, `ui/`, `flow/` không tự làm IO (HTTP, file, `user://`, socket).
6. Bản export không chứa test.

Vi phạm có sẵn lúc bật cổng ghi trong `scripts/architecture_baseline.txt`. Cổng hỏng khi có vi phạm ngoài danh sách, và
khi danh sách còn dòng đã hết vi phạm. Danh sách chỉ được giảm; thêm dòng là đổi kiến trúc và phải qua owner. PR từ
nhánh tích hợp vào `master` chỉ ready khi danh sách rỗng.

Ở PR, CI cảnh báo khi một PR vừa sửa `contract/` vừa sửa phần cài đặt.

### 2.2 Trong lúc chuyển đổi

Mã hiện tại chưa theo bố cục trên. Cho tới khi một phần được dời, phần đó nằm trong danh sách vi phạm; mã mới phải đúng
kiến trúc này. Các mục bên dưới còn gọi tên folder cũ: `app/flow` là `src/flow`, `main` và `check` là file trong `app/`
và phần lắp ráp `src/client_app.gd`.

## 3. Agent theo module và quy trình đổi contract

**Phạm vi agent.** Mỗi module, kể cả module của thư viện, có một agent sở hữu. Agent của một module:

- chỉ sửa file trong module đó (trừ các module con có agent riêng);
- nắm module con làm gì qua `AGENTS.md` và `contract/` của con, không cần đọc phần cài đặt bên trong;
- tự sửa phần cài đặt mà không cần duyệt contract, miễn không đổi `contract/`.

**Đổi contract** (thêm, sửa, xóa interface hoặc kiểu dữ liệu trong bất kỳ `contract/` nào):

1. Agent điều phối mở **PR riêng chỉ chứa contract**: chỉ sửa file trong `contract/`, `AGENTS.md` liên quan và test của
   contract. Test này là tiêu chí xong của các module phải cài đặt.
2. **Owner duyệt** PR contract. Chưa duyệt thì không module nào bắt đầu cài đặt theo contract mới.
3. PR contract được merge vào **nhánh tích hợp** của đợt thay đổi, không merge thẳng vào `master`.
4. Mỗi module bị ảnh hưởng giao cho đúng agent sở hữu. Mỗi agent dùng worktree, nhánh và PR riêng nhắm vào nhánh tích
   hợp.
5. Agent phát hiện contract sai hoặc thiếu thì dừng và báo agent điều phối; không tự sửa.
6. Đủ các module và toàn bộ test đạt thì agent điều phối mở PR từ nhánh tích hợp vào `master` để owner merge.

## 4. Phát triển hướng dữ liệu

Nhiệm vụ, NPC, map, vật phẩm, kỹ năng và hình ảnh lấy từ gói nội dung và cấu hình game lúc chạy. Code viết theo loại,
không viết riêng cho từng nhiệm vụ, NPC hay map. Gặp loại chưa hỗ trợ thì báo rõ, không đoán.

## Content v1

The bootstrap carries code, a mark and built-in font. Fetch catalog.json from the loopback HTTP origin. The trusted fixture catalog lists schema, content version, compatible application range and logical packs with group, relative URL, byte size and SHA-256. Required world and actors ZIPs start play. Request the optional outfit separately. ZIP contains data only, never scripts. World carries UI artwork and shared tables, and no map. Every map has its own packs under regions/ with WebP tiles, collision bytes and map points, fetched once the server names the map. Actor metadata groups ordered source rectangles and foot offsets by direction, frame and period. Neither raw engine bundles nor a monolithic game archive are inputs.

## Runtime and API review

| Caller | API and data returned | Responsibility |
|---|---|---|
| main → app/flow | config → origin and compatibility, decide(intent) → operation, observe(snapshot) | Authorize session transitions including selection and reconnect |
| main → ui/view | drain → array of input dictionaries, show_update_status, show_session, draw_state | Drain once per frame. Form fields stay in the form. Never persist or log passwords. |
| main → game/field | accept, pause, open, equip, advance → visible tile IDs, render → presentation values, snapshot → observable input state | Feed input and ready resources down. Clear motion on loss of focus. |
| game/field → input, world, actors | pad returns commands, terrain returns visible IDs and collision results, sprites consume ordered regions | Apply animation time and move only through walkable cells. Draw in depth order. |
| main → infra/services | start_update, get_update_status → phase/version/reason, take_assets → one transfer, tiles → texture table, request_outfit → data or empty dictionary | Process IO away from world and UI. Parent treats textures as immutable. |
| infra/services → network/session | perform and snapshot → transport result, selected role and spawn | Adapter reports observations. App decides permissible actions. The same driver is compiled into the client. Runtime ports and protocol parameters come from a trusted local origin at login. |
| main → infra/services → platform | margin, toggle_trial, stats, sample and report_frame | Apply safe area and record frame observations. |
| check → tests and runtime | create touch events, submit to viewport, inspect snapshots | Test entry point and support files are excluded from both normal exports. |

On boot the UI can display progress or retry without content. A single writer fetches the catalog and resolves each required pack by digest under user://content/. An exact size and hash match skips transfer. New bytes go into a .part file. Only verified files can acquire their digest name. Validate the candidate set before replacing active.json by a same-directory rename. A verified but unreferenced file is inert. A failed request can reopen a previously verified compatible set, reporting the reason. No valid set means an error state. Retry starts another check. Optional data is requested against the active catalog, with no mutation on failure. Terrain textures are decoded on demand for visible IDs. No cleanup of old digest files in this PoC.

The client checks schema 1 and an inclusive min_app to max_app range against the app compatibility integer. Changing content version alone does not invalidate unchanged hashes. URLs in this fixture are fixed relative names under one configured origin. HTTP and unsigned catalogs are for trusted local experiments only. Integrity checks do not authenticate publishers. Production requires authenticated distribution, capacity limits for decoded data, eviction and rollback policy. The loopback test server publishes no real release.

## Unity reference

Use the pinned Unity client as the behavior reference. Compare NativeBundleInventory for size and digest checks, MonsterAnimationManager for directional action names and MonsterAnimation2D for missing frames. The Godot transport uses data ZIPs and a local catalog. Its digest unit is a converted pack. An invalid NPC animation does not invalidate unrelated actors or roll back the map. Skip that animation and continue drawing the other entries. Keep transfer failures separate from unavailable animations.

## Acceptance checklist

- [ ] Exactly one tracked project. The architecture gate (§2.1) passes, including the session driver.
- [ ] Inspect dynamic loads, signals, shared mutable values, scene ownership and test helpers by hand. Static path checks cover literal references and common forbidden lookups, not all executable behavior.
- [ ] Inspect mobile package entries. No gameplay art or test code. Check that the installed APK digest stays constant across tests.
- [ ] One Android install must show required-only cold, cache restart, one changed pack, invalid digest, truncated body, incompatible schema and verified fallback on restart. Test optional retrieval separately.
- [ ] Exercise eight directions, independent touch release, equipment and ordered layers. Link device and hosted evidence with revisions, checksums and limitations.

## ktmcore

Luật game, giao thức và trạng thái phiên đã chuyển sang C++ nằm trong ktmcore. Mỗi file gọi thẳng lớp `Ktm*` mình cần và truyền dữ liệu vào, không truyền hàm. Không thêm bản GDScript song song vào `client/`. Phần so sánh nằm ở `scripts/test_core_*.gd`. Xem [core-runtime.md](migration/core-runtime.md).
