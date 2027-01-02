# Module `src/flow`

Trạng thái: có contract và hàm tạo. `flow.gd` cài các cửa của phiên và nội dung, `accounts.gd` cài cửa tài khoản.
`outbox.gd` là hàng đợi hộp thoại chung của hai cửa; `client_dialog.gd` giữ chữ của hộp thoại, `session_rules.gd` hỏi ktmcore
thao tác nào được phép.

## Làm gì

Quyết định phiên: thao tác nào được phép ở phase nào, khi nào hỏi người chơi, chữ của hộp thoại hệ thống, các bước đăng ký
và đổi mật khẩu.

## Contract cung cấp

Hàm tạo: `static func make() -> Flow`.

| Interface | Việc | Tần suất |
|---|---|---|
| `Flow` | `start` ra `Plan`; `decide` ra `Verdict`; `observe(Frame)`; hàng đợi `Dialog` | `observe`, `take_dialogs` mỗi khung, `decide` theo thao tác |
| `Accounts` | Các bước tài khoản, ra `AccountPage` | theo thao tác |

Không cần port nào: `Verdict` và `AccountPage.submit` cho gốc biết phải gọi gì.

## Contract dùng

`libs/gamedata`: `Frame`. ktmcore: `KtmSession`, `KtmRecovery`.

## Ghi chú cho người cài đặt

- `KtmSession.decide()` chưa biết mười op mới của `ui`: `open_map`, `talk_npc`, `visit_stall`, `quick_item`, `auto_fight`, `aim`, `dojo`, `preview_pose`,
  `toggle_trial`, `save_feel`. flow tự cho phép: bảy op đầu khi `playing` và không xem bot hoặc đang giữ quyền điều khiển bot, `preview_pose` và `save_feel` ở mọi phase, cả khi xem bot,
  `toggle_trial` khi không xem bot. Không sửa ktmcore.
- `control_take`, `control_return` cũng do flow tự cho phép, chỉ khi xem bot: `control_take` khi `Frame.watch.grip` là `BOT`,
  `control_return` khi là `ASKING` hoặc `MINE`.
- Hộp thoại chờ đăng nhập, gói hình lỗi, tiến độ nạp kênh xem bot và lỗi đổi phase đều ra từ `observe()`.

## Điều cấm

- Không vẽ, không mạng, không file, không đọc `OS`. Điều kiện của máy tới qua `Setup`.
- Đường dẫn cửa hàng chỉ lấy từ cấu hình của bản cài.

Test: `scripts/test_module_contracts.gd`; tiêu chí xong ở `tests/criteria_test.gd`. Đổi `contract/` phải qua PR riêng và
owner duyệt (docs/architecture.md §3).
