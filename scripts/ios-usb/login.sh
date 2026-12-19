#!/usr/bin/env bash
# Chạy trực tiếp trong terminal của chủ tài khoản, không ghi lại đầu vào.
set +x
set -euo pipefail
if [[ ! -t 0 || ! -t 1 || ! -t 2 ]]; then
    echo "Cần đăng nhập trực tiếp trong terminal tương tác." >&2
    exit 2
fi
umask 077
read -r -p 'Apple ID test: ' account
[[ -n "$account" ]] || exit 2
initial_state=$(stty -g)
restore_terminal() {
    stty "$initial_state"
    printf '\n'
}
trap restore_terminal EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
stty -echo
"${PLUMESIGN_BIN:-plumesign}" account login --username "$account"
