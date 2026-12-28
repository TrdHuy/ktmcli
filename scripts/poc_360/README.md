# Harness benchmark của POC #360

Đo các cách đóng gói và vẽ nhân vật cho [ticket #360](https://github.com/TrdHuy/KiemTheMobile/issues/360).
Không sửa `client/`: `build.sh` chép client ra thư mục tạm, gắn cảnh đo vào bản chép rồi dựng APK với tên gói
`synclab.wayfarer.bench`, nên không đè game đang cài.

- `S`, `T`, `Tx`, `D`, `Dx` vẽ bằng `sprites.gd` của production.
- `Txm`, `Dxm`, `A`, `B`, `C`, `Cx` vẽ bằng `mesh_stage.gd` (mã thử nghiệm).

```bash
export G=/duong/dan/godot ANDROID_HOME=/duong/dan/sdk
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=… GODOT_ANDROID_KEYSTORE_RELEASE_USER=… GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=…
bash scripts/poc_360/build.sh <thư mục có data/ và data46/> <thư mục libktmbridge> <thư mục ra>
export ANDROID_SERIAL=<máy>
adb install -r <thư mục ra>/poc360.apk
python3 scripts/poc_360/device.py jobs.json <thư mục kết quả>
```

`data/` và `data46/` do exporter ở `tools/poc-360` của repo Sketch tạo; `convert.gd` thêm bản ASTC.
`device.py` ghi `runs.jsonl` và bỏ qua case đã đo nên chạy tiếp được sau khi dừng.

`device.py` tự nối lại adb khi Wi-Fi rớt và chạy lại case hỏng tối đa ba lần. Trong job, `pss_start` là số giây chờ
trước mẫu PSS đầu tiên; đặt 35 để máy ổn định rồi mới lấy mẫu.

`supplement.py` đo bù, dùng lại `device.py`. Mỗi lượt có mã riêng nên không nhận nhầm log của lượt trước:

```bash
python3 scripts/poc_360/supplement.py <jobs cần đo lại>.json <thư mục kết quả mới>
```

- Đo lại các case trong file jobs.
- PSS trước khi nạp, đang giữ, sau khi bỏ gói, và đỉnh RSS (`VmHWM`).
- Tải GPU của cả máy, đọc từ `/sys/kernel/gpu`.

Gộp số đo thành CSV, bảng và biểu đồ (cần `pillow`; chạy được khi đang đo dở):

```bash
python3 scripts/poc_360/report.py <thư mục báo cáo> <kết quả 1>/runs.jsonl [<kết quả 2>/runs.jsonl …] --assets <assets.csv của Sketch>
```

## Số đo đã lưu

`so-do/` là lượt đo ngày 28–29/12/2026 trên SM-X236B, APK SHA-256
`2e2c73d6349db6bc1a4a9faf17eb00cbdca2b5f7853d03f55a6cc13a2843a19f`, dựng từ commit `56e2103c`.

| File | Nội dung |
|---|---|
| `so-do.jsonl` | Từng cửa sổ đo, từng mẫu bộ nhớ, nhiệt độ và pin của 159 case và 30 lượt đo thêm; 8 dòng cuối là lượt đã loại kèm lý do, cả 8 đã được đo lại |
| `bench.csv` | FPS, frame time, CPU, lệnh vẽ theo số nhân vật |
| `pss-on-dinh.csv` | PSS khi máy đã ổn định, 3 lần mở app mỗi bản |
| `bo-hinh.csv` | PSS và thời gian nạp theo số action khác nhau |
| `bo-goi.csv` | PSS trước khi nạp, đang giữ, sau khi bỏ gói, và đỉnh RSS |
| `tai-gpu.csv` | Tải GPU của cả máy khi vẽ 200 nhân vật |
| `nap.csv` | Nạp lần đầu, nạp lại, bộ đếm sau khi bỏ |
| `assets.csv` | Byte asset, do `assets.py` của Sketch ghi ra |
| `bang.md` | Mọi bảng, dạng đọc được |

Dựng lại bảng và biểu đồ từ số đã lưu:

```bash
python3 scripts/poc_360/report.py <thư mục báo cáo> scripts/poc_360/so-do/so-do.jsonl --assets scripts/poc_360/so-do/assets.csv
```

`sequence.tscn` chạy đứng → ném → đứng và đổi hướng giữa clip bằng bộ đếm frame của game
(`character_cycle.gd`), chụp mỗi lần đổi frame. Mở cảnh này trên bản desktop do `build.sh … linux` dựng:

```bash
"$G" --path "$(cat <thư mục ra>/stage.txt)" res://poc_360/sequence.tscn -- --out=<thư mục ảnh>
```

Chấm ảnh bằng `sequence.py` ở `tools/poc-360` của repo Sketch.

## Lưu ý khi đọc số

- **Log cũ lẫn vào case mới:** nếu adb đứt đúng lúc bắt đầu case, `logcat -c` không chạy và `device.py` đọc lại log của
  case trước. Dòng đó không có cờ `failed`. `report.py` so `job` do app báo với `job` được yêu cầu để loại. Lượt chính
  có ba case như vậy: `S` 100 và 200 `mixed`, `Txm` 200 `idle`; cả ba đã đo lại bằng `supplement.py`.
- **Màn hình chặn 90 Hz:** `build.sh` đặt `vsync_mode=0` nhưng máy vẫn báo `vsync: 1`. Hai bản cùng 90,7 fps không có nghĩa là
  ngang nhau.
- **Ba cửa sổ đo nằm trong một lần mở app,** nên biến động giữa chúng không phải biến động giữa các lần mở app.
- **PSS tụt dần qua các mẫu đầu:** chỉ so các mẫu cùng thứ tự và cùng thời điểm. `pss-on-dinh.csv`, `bo-goi.csv` và
  `tai-gpu.csv` lấy mẫu theo ba cách khác nhau, không trộn số giữa các file.
- **Đỉnh RSS** (`VmHWM`) thấp hơn RSS của dumpsys, nên chưa tính hết bộ nhớ đồ họa.
- **Tải GPU là số của cả máy,** không phải thời gian GPU mỗi khung.
- Bộ đếm `texture` của Godot cộng dư 1/3 cho texture không có mipmap, nên dùng `bytes` (byte pixel thật) và PSS.
- Mali trên tablet thử không trả thời gian GPU, cột đó là N/A.
