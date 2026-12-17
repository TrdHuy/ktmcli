#!/usr/bin/env bash
# Run the same client scripts as the QA package without opening a socket.
set -euo pipefail
cd "$(dirname "$0")/.."
log=$(mktemp)
trap 'rm -f "$log"' EXIT
# Suites that only print "PASS <suite> <mode>".
PLAIN=(roles session lifecycle scene_queues headers relations scene_events character bag scene_objects crowd camp enemy_order effect_state hits supplies aid combat_run casting automation intervals gathering quest_resident quest_trace quest_casting submission bag_grid forge_selection stall_poses equipment leader conversions pickup merchant effects shells item_details npc_shortcut protocol trade warehouse stalls shop orders legacy)
# Existing client scripts that also run in both modes after a suite.
declare -A RELATED=(
    [trade]="test_exchange_flow test_interaction_guards"
    [warehouse]="test_money_prompt"
    [stalls]="test_player_shop test_stall_name test_shop_lifetime"
    [shop]="test_shop_lifetime test_player_shop"
)
# Python harnesses that also run in both modes after a suite.
declare -A HARNESS=(
    [session]="test_access"
)
# Parity scripts that instantiate the bridge directly. Run once without arguments.
DIRECT=(test_core_envelope test_core_protobuf test_core_activity test_core_combat test_core_dialog test_core_inventory test_core_social test_core_transport)
suites=("$@")
if (( ! ${#suites[@]} )); then
    suites=(roles session lifecycle scene_queues headers relations scene_events character bag scene_objects crowd camp enemy_order effect_state hits supplies aid combat_run casting automation intervals gathering quest_resident quest_trace quest_casting submission bag_grid forge_selection stall_poses equipment leader conversions pickup merchant effects shells item_details npc_shortcut protocol trade warehouse stalls shop orders legacy typed service_io spatial resource_blocks combat_frames calendar draw dates direct battle pulse forge crafting commerce tasks framing navigation skill_support clock skill_tree entry gear world_login travel contacts team groups goods server_switch welfare lua_dialog population actor_turns)
fi
for name in "${suites[@]}"; do
    [[ $name =~ ^[a-z_]+$ && -f scripts/test_core_$name.gd ]] || { echo "Unknown suite $name" >&2; exit 2; }
done
for mode in compare native; do
    for suite in "${suites[@]}"; do
        python3 native/runtime.py "$mode" "${G:?set G}" --headless --path client --quit-after 600 \
            --script "$PWD/scripts/test_core_$suite.gd" >"$log" 2>&1 || { cat "$log"; exit 1; }
        if grep -Eq 'ERROR:|mismatch|missing extension' "$log"; then
            grep -E 'ERROR:|mismatch|missing extension' "$log" | head -12
            exit 1
        fi
        if [[ " ${PLAIN[*]} " == *" $suite "* ]]; then
            grep -F "PASS $suite $mode" "$log"
        elif [[ $suite == typed ]]; then
            grep -F "PASS typed $mode" "$log"
        elif [[ $suite == service_io ]]; then
            grep -F "PASS service_io $mode" "$log"
        elif [[ $suite == spatial ]]; then
            grep -F "PASS spatial $mode" "$log"
        elif [[ $suite == resource_blocks ]]; then
            grep -F "PASS resource_blocks $mode" "$log"
        elif [[ $suite == combat_frames ]]; then
            grep -F "PASS combat_frames $mode" "$log"
        elif [[ $suite == navigation ]]; then
            grep -Fq "KTM_ROUTE $mode maps" "$log"
            grep -Fq "KTM_ROUTE $mode cells" "$log"
            grep -F "PASS 1200 graph paths and 202 grid paths $mode" "$log"
        elif [[ $suite == contacts ]]; then
            for step in REQUEST SNAPSHOT; do grep -Fq "KTM_CONTACTS $mode $step" "$log"; done
            grep -F "PASS contact driver $mode " "$log"
        elif [[ $suite == server_switch ]]; then
            for step in CROSS HOME RESUME; do grep -Fq "KTM_SWITCH $mode $step" "$log"; done
            grep -F "PASS server switch driver $mode" "$log"
        elif [[ $suite == lua_dialog ]]; then
            for code in 50005 50006 50030 50031 50033; do grep -Fq "KTM_DIALOG $mode $code" "$log"; done
            grep -F "PASS lua dialog driver $mode" "$log"
        elif [[ $suite == actor_turns ]]; then
            for step in STATUS AURA; do grep -Fq "KTM_TURNS $mode $step" "$log"; done
            grep -F "PASS status turns $mode" "$log"
        elif [[ $suite == population ]]; then
            grep -Fq "KTM_POPULATION $mode SNAPSHOT" "$log"
            grep -F "PASS population driver $mode" "$log"
        elif [[ $suite == welfare ]]; then
            for step in OPEN SNAPSHOT EVENTS; do grep -Fq "KTM_WELFARE $mode $step" "$log"; done
            grep -F "PASS welfare driver $mode" "$log"
        elif [[ $suite == goods ]]; then
            for code in 130 131 163 237 428; do grep -Fq "KTM_GOODS $mode $code" "$log"; done
            grep -F "PASS goods driver $mode" "$log"
        elif [[ $suite == groups ]]; then
            for group in MAIL GUILD FAMILY; do grep -Fq "KTM_$group $mode SNAPSHOT" "$log"; done
            grep -F "PASS groups driver $mode" "$log"
        elif [[ $suite == team ]]; then
            for step in REQUEST SNAPSHOT; do grep -Fq "KTM_TEAM $mode $step" "$log"; done
            grep -F "PASS team driver $mode " "$log"
        elif [[ $suite == world_login ]]; then
            for branch in ROSTER VILLAGES; do grep -Fq "KTM_WORLD_LOGIN $mode 20 100 101 $branch" "$log"; done
            grep -Fq "KTM_ENTRY $mode 106 READY" "$log"
            grep -F "PASS world login $mode " "$log"
        elif [[ $suite == entry ]]; then
            for step in 104 105 "106 READY"; do grep -Fq "KTM_ENTRY $mode $step" "$log"; done
            grep -F "PASS role entry $mode " "$log"
        elif [[ $suite == dates ]]; then
            grep -F "PASS date fields $mode" "$log"
        elif [[ $suite == direct ]]; then
            grep -F "PASS direct packets $mode" "$log"
        elif [[ $suite == pulse ]]; then
            grep -F "PASS heartbeat $mode" "$log"
        elif [[ $suite == clock ]]; then
            for cmd in 105 831 832; do grep -Fq "KTM_CLOCK $mode $cmd" "$log"; done
            grep -F "PASS clock sync $mode" "$log"
        elif [[ $suite == skill_support ]]; then
            grep -Fq "KTM_SKILLS $mode bonus" "$log"
            grep -F "PASS native skill support 190/221 $mode" "$log"
        elif [[ $suite == travel ]]; then
            grep -F "PASS travel $mode" "$log"
        elif [[ $suite == calendar ]]; then
            grep -F "PASS calendar $mode" "$log"
        elif [[ $suite == draw ]]; then
            grep -F "PASS draw $mode" "$log"
        elif [[ $suite == battle ]]; then
            grep -F "PASS battle $mode" "$log"
        elif [[ $suite == forge ]]; then
            grep -F "PASS forge $mode" "$log"
        elif [[ $suite == crafting ]]; then
            grep -F "PASS crafting $mode" "$log"
        elif [[ $suite == commerce ]]; then
            grep -F "PASS commerce $mode" "$log"
        elif [[ $suite == tasks ]]; then
            grep -F "PASS tasks $mode" "$log"
        elif [[ $suite == gear ]]; then
            grep -F "PASS gear $mode" "$log"
        elif [[ $suite == skill_tree ]]; then
            grep -F "PASS skill tree $mode " "$log"
        else
            grep -Fq "KTM_FRAME $mode TX" "$log"
            grep -Fq "KTM_FRAME $mode RX" "$log"
            grep -F "PASS core framing parity" "$log"
        fi
        for extra in ${RELATED[$suite]:-}; do
            python3 native/runtime.py "$mode" "$G" --headless --path client --quit-after 3000 \
                --script "$PWD/scripts/$extra.gd" >"$log" 2>&1 || { cat "$log"; exit 1; }
            if grep -Eq 'ERROR:|mismatch|missing extension' "$log" || ! grep -q '^PASS' "$log"; then
                echo "FAIL $extra $mode"
                grep -E 'ERROR:|mismatch|missing extension' "$log" | head -12
                exit 1
            fi
            echo "PASS $extra $mode"
        done
        for extra in ${HARNESS[$suite]:-}; do
            python3 native/runtime.py "$mode" python3 "scripts/$extra.py" >"$log" 2>&1 || { cat "$log"; exit 1; }
            grep -m1 '^PASS' "$log" | sed "s/\$/ $mode/"
        done
    done
done
if (( ! $# )); then
    for name in "${DIRECT[@]}"; do
        python3 native/runtime.py native "$G" --headless --path client --quit-after 3000 \
            --script "$PWD/scripts/$name.gd" >"$log" 2>&1 || { cat "$log"; exit 1; }
        if grep -Eq 'ERROR:|mismatch|missing' "$log" || ! grep -q '^PASS' "$log"; then
            echo "FAIL $name"
            grep -E 'ERROR:|mismatch|missing' "$log" | head -12
            exit 1
        fi
        grep -m1 '^PASS' "$log"
    done
fi
