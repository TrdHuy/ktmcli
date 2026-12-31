# Module `src/game/tutorial`

## Làm gì

Hướng dẫn người chơi mới (KiemTheMobile#437): mỗi khung hình chọn một lời chỉ dẫn theo kịch bản trong gói nội dung, xác nhận
người chơi đã làm đúng, và nhớ tiến độ. Module con của `game`; ngoài `game` không ai gọi.

## Contract cung cấp

- `Tutorial`: `open(scenario)` một lần, `resume(progress)` khi vào game, `step(Sight)` mỗi khung hình trả `Cue` hoặc null.
- `Sight`: những gì module được thấy. Cần thêm loại điều kiện mới thì thêm ở đây và ở `Scenario.CONDITIONS`.
- `Scenario`: hình dạng `tutorial.json` và các loại điều kiện.

## Contract dùng

`libs/gamedata`: `Cue`.

## Bên trong

- `guide_runner.gd`: chọn bước, giữ tiến độ, nhận ra nhân vật cũ.
- `rules.gd`: thử từng loại điều kiện; đếm thời gian đứng yên và số ô tự đi.

## Điều cấm

- Không ghi mã nhiệm vụ, NPC, món đồ hay câu chữ nào trong code: tất cả nằm trong `tutorial.json`.
- Không chặn chạm, không gửi lệnh, không mở bảng thay người chơi.
- Không đọc, ghi file: tiến độ đi qua `resume()` và `take_progress()`.
- Không coi một bước là xong khi chưa thấy kết quả trong `Sight`.

Test: `scripts/test_module_contracts.gd` chạy `tests/contract_test.gd` và `tests/criteria_test.gd`. Đổi `contract/` phải qua PR riêng và owner duyệt (docs/architecture.md §3).
