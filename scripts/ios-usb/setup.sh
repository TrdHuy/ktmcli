#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$(realpath "$0")")"
source /etc/os-release
echo "$PRETTY_NAME $(uname -m)"
[[ $(uname -sm) == "Linux x86_64" && $(ps -p 1 -o comm=) == systemd ]] || exit 1
for cmd in openssl curl unzip zip python3 systemctl; do command -v "$cmd"; done
systemctl --user show-environment >/dev/null
root="$HOME/.local/share/kt-ios"
mkdir -p "$root" "$HOME/.config/systemd/user" "$HOME/.local/bin"
cd "$root"
fetch() {
    local file=${1##*/}
    if ! echo "$2  $file" | sha256sum --check --status 2>/dev/null; then
        curl --retry 2 -fsSL "https://github.com/$1" -o "$file.part"
        echo "$2  $file.part" | sha256sum -c -
        mv "$file.part" "$file"
    fi
    echo "$2  $file" | sha256sum -c -
}
fetch danielpaulus/go-ios/releases/download/v1.3.2/go-ios-linux.zip a55fdb4c507391c0548252e01d1deb6ae3c7fd99cfbce842c6f80569cc125604
fetch claration/impactor/releases/download/v2.7.3/plumesign-linux-x86_64 d7d631d04fd80bf134fef9a7c71f704e9ae92f3d8f7e4895f10de4236acdc177
fetch appium/WebDriverAgent/releases/download/v8.9.1/WebDriverAgentRunner-Runner.zip 3d08967f2c7f65130314e5d5cd099a9b2315f5dd7b2fd2118b3fcca1025862dc
unzip -p go-ios-linux.zip ios-amd64 >ios.new
chmod 700 ios.new plumesign-linux-x86_64
mv ios.new ios
stage=$(mktemp -d)
trap 'rm -r -- "$stage"' EXIT
unzip -q WebDriverAgentRunner-Runner.zip -d "$stage/Payload"
(cd "$stage" && zip -qry runner.ipa Payload)
mv "$stage/runner.ipa" .
if ! command -v usbmuxd >/dev/null && [[ ! -x /usr/sbin/usbmuxd ]]; then
    echo 'Cần cài usbmuxd bằng apt.' >&2
    exit 1
fi
export PATH="$root/deps/usr/bin:$PATH"
if ! command -v idevicepair >/dev/null || ! command -v iproxy >/dev/null; then
    (cd "$stage" && apt-get download libimobiledevice-utils libusbmuxd-tools)
    for pkg in "$stage"/*.deb; do dpkg-deb -x "$pkg" deps; done
fi
for cmd in idevice_id ideviceinfo idevicepair iproxy; do "$cmd" --help >/dev/null; done
cd - >/dev/null
install -m 700 kt_ios.py "$root/kt-ios"
install -m 700 login.sh "$root/login.sh"
ln -sfn "$root/kt-ios" "$HOME/.local/bin/kt-ios"
mkdir -p "$root/game"
install -m 700 game/renew.py game/kt-ios-game "$root/game/"
ln -sfn "$root/game/kt-ios-game" "$HOME/.local/bin/kt-ios-game"
install -m 600 kt-ios.service kt-ios-game.service kt-ios-game.timer "$HOME/.config/systemd/user/"
systemctl --user daemon-reload
loginctl show-user "$(id -un)" -p Linger
"$root/kt-ios" setup "$@"
systemctl --user enable --now kt-ios-game.timer
