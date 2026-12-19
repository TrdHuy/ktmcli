# Architecture v1

> [!CAUTION]
> **CRITICAL: CẤM SỬA FILE NÀY KHI CHƯA ĐƯỢC OWNER CHO PHÉP.**
>
> Đây là hợp đồng kiến trúc của dự án. Mọi thay đổi trong file, kể cả sửa câu chữ, đều phải xin phép owner và được
> đồng ý rõ ràng **trước khi sửa**. Quy định này áp dụng cho mọi agent và người đóng góp.
>
> Nếu mã không khớp với file này thì sửa mã, hoặc dừng lại và hỏi owner. Không sửa file để hợp thức hóa mã.
> PR có thay đổi file này phải ghi rõ nội dung thay đổi và dẫn link tới sự đồng ý của owner.

## Ownership

A folder groups responsibilities. It implies neither inheritance nor a matching scene hierarchy. Put a coordinator at the common parent. Keep roughly four or five direct feature groups at most and only add groups when code needs them. Place feature scenes beside their scripts.

```text
client/
  project.godot  export_presets.cfg  main.tscn  main.gd  check.gd
  app/    flow.gd  boot/                 configuration and session decisions
  ui/     view.gd  hud/  account/login/  presentation and intent queue
  game/   field.gd  actors/  world/  input/   simulation, rendering and gestures
  infra/  services.gd  content/  network/  platform/   IO and device observations
  tests/  touch.gd                       input samples and assertions
```

Tooling, docs and GitHub automation live outside client. Generated files, server fixtures, temporary exports and logs belong in out. ResourceBuilder owns production packaging and publication. The local converter reads selected bundles and versioned XML from three pinned checkouts. A test origin changes the data served to the same application.

## Calling convention

Only the closest common ancestor coordinates peers. A child may return a value, expose a snapshot or own a queue of data. The caller polls or awaits a result. No service pointers, executable messages, parent references, upward node searches, Autoload, event bus or cross-module signal handlers. Engine lifecycle callbacks and local button events are allowed inside the component that owns them. Receiving input from the engine does not permit calling an ancestor. The root check script drives production and test helpers independently.

Good example
```gdscript
infra.start_update(flow.config())
ui.show_update_status(infra.get_update_status())
```
Bad examples
```gdscript
world.install_http_client(infra)
updater.finished.connect(main.show_world)
get_parent().enter()
```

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

- [ ] Exactly one tracked project and five categories. Check direct imports including the session driver.
- [ ] Inspect dynamic loads, signals, shared mutable values, scene ownership and test helpers by hand. Static path checks cover literal references and common forbidden lookups, not all executable behavior.
- [ ] Inspect mobile package entries. No gameplay art or test code. Check that the installed APK digest stays constant across tests.
- [ ] One Android install must show required-only cold, cache restart, one changed pack, invalid digest, truncated body, incompatible schema and verified fallback on restart. Test optional retrieval separately.
- [ ] Exercise eight directions, independent touch release, equipment and ordered layers. Link device and hosted evidence with revisions, checksums and limitations.

## ktmcore

Luật game, giao thức và trạng thái phiên đã chuyển sang C++ nằm trong ktmcore. Mỗi file gọi thẳng lớp `Ktm*` mình cần và truyền dữ liệu vào, không truyền hàm. Không thêm bản GDScript song song vào `client/`. Phần so sánh nằm ở `scripts/test_core_*.gd`. Xem [core-runtime.md](migration/core-runtime.md).
