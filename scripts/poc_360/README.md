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

Gộp số đo thành CSV, JSON, bảng và biểu đồ (cần `pillow`; chạy được khi đang đo dở):

```bash
python3 scripts/poc_360/report.py <thư mục kết quả>/runs.jsonl <thư mục báo cáo>
```

`sequence.tscn` chạy đứng → ném → đứng và đổi hướng giữa clip bằng bộ đếm frame của game
(`character_cycle.gd`), chụp mỗi lần đổi frame. Mở cảnh này trên bản desktop do `build.sh … linux` dựng:

```bash
"$G" --path "$(cat <thư mục ra>/stage.txt)" res://poc_360/sequence.tscn -- --out=<thư mục ảnh>
```

Chấm ảnh bằng `sequence.py` ở `tools/poc-360` của repo Sketch.

Lưu ý khi đọc số: bộ đếm `texture` của Godot cộng dư 1/3 cho texture không có mipmap, nên dùng `bytes`
(byte pixel thật) và PSS. Mali trên tablet thử không trả thời gian GPU, cột đó là N/A.
