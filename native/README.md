# M1 bridge smoke

[Inventory](../docs/migration/core.md) · [Core epic](https://github.com/TrdHuy/ktmcore/issues/1) · [API version PR](https://github.com/TrdHuy/ktmcore/pull/2)

The optional smoke scene creates a RefCounted bridge and reads the linked library's API version. It owns the object and performs no gameplay calls. On iOS the probe writes its result in the app sandbox for the simulator runner. The core is standalone C++20. Only the adapter depends on godot-cpp 10.0.1 (API 4.7). The ktmcore pin uses the draft API branch pending review. Re-pin to the reviewed master SHA before landing.

Use a dedicated checkout with Godot 4.7.2, Python 3, CMake 3.22+, Ninja and a C++20 compiler. Close the editor during smoke runs. Outputs live under `out/`. No extension is present in normal game exports. The runner stages the probe under `client/infra/platform/core_probe/` and temporarily changes the main scene and export preset for mobile and Web. It restores the project and extension cache on exit. After a hard interruption, review local changes before restoring these files and reimporting.

```bash
git submodule update --init --recursive
export G=/path/to/Godot_v4.7.2-stable_linux.x86_64
bash native/build.sh linux
python3 native/smoke.py host
```

For cross-builds install the matching release export templates and build the Linux host first. The iOS script builds its own macOS host.

| Target | Requirements | Commands |
|---|---|---|
| Android | ANDROID_NDK_HOME r28, ANDROID_HOME with build-tools 36.1.0 | `bash native/build.sh android` then `python3 native/smoke.py android` and `bash native/sign_probe.sh` |
| Web | Activated Emscripten 4.0.11, web_dlink_nothreads_release.zip, Chrome and Python playwright | `bash native/build.sh web` then `python3 native/smoke.py web` and `python3 native/web_smoke.py` |
| iOS | Intel macOS (the 4.7.2 release simulator archive contains x86_64 objects only), Xcode, iPhone simulator | `bash native/build.sh ios` then `python3 native/smoke.py ios` and `bash native/ios_smoke.sh` on the disposable CI runner |

Expect `KTMCORE_PASS api=1 platform=… arch=…` from the target. The host marker and Android archive verification alone cannot establish target runtime parity. Only the CI emulator script installs the Android probe. Its package `org.wayfarerlab.coreprobe.m3` is separate from the QA game. Each signing run uses a fresh temporary key. Never replace an existing app with a different signature.

## M2 comparisons

The host probe also runs GDScript comparisons for the native codecs. After preparing the pinned private inputs and environment from the main README, use `python3 native/smoke.py host --contracts` from the repository root for the additional C# corpus. CI runs only the synthetic tests. See [scope and results](../docs/migration/core-m2.md).

Run `python3 native/smoke.py host --frozen` with the pinned private input checkouts to verify the Windows envelope and resource samples. The runner sends the fixture via stdin and reports only the result. Keep that data out of logs and the repository.

### QA trên game thật

Chạy trong một worktree riêng, không mở đồng thời editor. Đồng bộ hai submodule rồi build host và Android bằng cùng checkout. Mỗi lệnh dưới đây chỉ tạm bật thư viện cho đúng một lần chạy. Cảnh khởi động vẫn là main.tscn. Bản xuất bình thường giữ GDScript.

```sh
git submodule update --init --recursive
bash native/build.sh linux
bash native/build.sh android
python3 native/runtime.py compare "$G" --headless --path client --script "$PWD/scripts/test_core_framing.gd"
python3 native/runtime.py compare bash scripts/package.sh
# Kiểm tra bản compare trước khi thay APK bằng bản native.
python3 native/runtime.py native bash scripts/package.sh
```

Chế độ `compare` so từng mảng byte gửi, từng danh sách gói nhận và cờ lỗi của bộ đọc. Chỉ kết quả GDScript được đưa tiếp vào phiên. Chế độ `native` sử dụng kết quả C++ cho cả hai chiều. Mỗi kết nối có bộ đọc riêng. Socket, điều phối và trạng thái game vẫn do client quản lý. Log chỉ ghi dấu TX/RX, không ghi nội dung gói.

Khi ghép với #128 từ e245c94, thêm `--framing compare` hoặc `--framing native` cho runner tablet cùng APK tương ứng. Bài kiểm tra phải thấy cả hai chiều và không có báo lỗi đối chiếu. Chạy lại lệnh đóng gói thường để quay về GDScript. Không thay bản cài của người chơi.

### Smoke test theo phần vừa sửa

Sau khi build Linux incremental, truyền tên các bộ cần chạy cho script. Mỗi bộ chạy ở hai chế độ compare và native, không kết nối máy chủ.

```sh
JOBS=3 bash native/build.sh linux
bash native/check_runtime.sh team contacts groups commerce
```

Không truyền tên sẽ chạy toàn bộ, dành cho kiểm tra tích hợp. Trên tablet QA định sẵn, dùng scripts/tablet_smoke.py với --serial, --apk và --core-social để chỉ xem tổ đội và danh sách bạn bè sau khi vào game. Có thể truyền --team-image để lưu ảnh tổ đội. Không chụp danh sách bạn bè, không gửi lời mời. Không ghép --core-social với --core-session hoặc --gates.
