"""Exercise world interactions headlessly without the private resource packs."""
import os
from pathlib import Path
import subprocess


CASES = {
    "mailbox": "mailbox flow",
    "load_perf": "load timings",
    "map_entry": "map entry",
    "scene_combat": "scene combat",
    "sprite_motion": "sprite motion",
    "sprite_queue": "sprite queue",
    "stand_events": "stand events",
    "sprite_events": "sprite events",
    "sprite_buffs": "sprite buffs",
    "scene_updates": "scene updates",
    "scene_headers": "scene headers",
    "dialog_frame": "dialog frame",
    "first_screen": "first screen",
    "loading_panels": "loading panels",
    "login_audio": "login audio repeat",
    "login_panels": "login panels",
    "advertise_item": "warehouse inspection",
    "reward_flags": "reward flags",
    "link_input": "link input across colors",
    "query_progress": "query overlay frames",
    "portrait_picker": "portrait picker grid",
    "control_input": "scaled contact press",
    "team_contracts": "team models",
    "bag_window": "bag viewport",
    "item_box": "item box",
    "grid_callers": "grid caller placement",
    "tooltip": "tooltip geometry",
    "slots": "slots and reward list",
    "select_item": "selection strip",
    "top_functions": "top functions 616",
    "system_menu": "system menu",
    "welcome": "explicit welcome",
    "hud_spacing": "player name, team button",
    "event_board": "event board 50061",
    "welfare_hints": "welfare six independent hints",
    "rounds": "rounds 50095",
    "wallet": "wallet icons",
    "prayer": "prayer wheel",
    "exchange_flow": "exchange flow",
    "forge_dispatch": "forge tooltip dispatch",
    "texture_formats": "legacy PNG and lossless WebP",
    "map_download": "map download",
    "resource_bonus": "resource bonus",
    "broadcast": "scrolling broadcast",
    "interaction_guards": "interaction guards",
    "nearby": "nearby ten persistent slots",
    "action_progress": "action progress",
    "input_windows": "input windows",
    "submission": "submission grids",
    "mini_tasks": "mini task tracker",
    "skill_windows": "skill windows",
    "hand_skill": "hand skill editor",
    "task_box": "task box",
    "stall_open": "stall open",
    "reconnect_prompt": "reconnect prompt",
    "hit_labels": "hit labels",
    "reward_layer": "reward layer",
    "prompt_stack": "prompt stack",
    "gain_queue": "gain queue",
    "player_shop": "player shop",
    "shop_lifetime": "shop lifetime",
    "local_scroll": "local scroll",
    "map_tabs": "map tabs",
    "map_actions": "map actions",
    "activity_windows": "activity windows",
    "guild_query": "guild and world territory",
    "lua_dialog": "NPC and item dialogs",
    "world_click": "peer hitbox",
    "leader_motion": "leader movement",
    "drop_timing": "drop timing",
    "drop_click": "drop click",
    "scene_actions": "scene actions",
    "contact_pick": "contact clicks",
    "quest_resident": "quest resident",
    "quest_farm": "quest farm",
    "quest_cycle": "quest cycle",
    "quest_routes": "quest routes",
    "auto_path": "single selection",
    "sprite_index": "sprite index",
    "portal_replies": "portal reply",
    "map_lifecycle": "map lifecycle",
    "map_tiles": "60-slot map windows",
    "map_points": "ordered map labels",
    "index_requests": "coalesced scene indexes",
    "map_layers": "map layers and navigation",
    "character_travel": "character travel",
    "leader": "leader lifecycle",
    "challenge_ui": "challenge ui",
    "voice_http": "voice http",
    "sdk_http": "sdk http",
    "connection": "connection lifecycle",
    "scene_idle": "scene idle",
    "scene_transfer": "scene transfer",
    "character_pose": "character pose",
    "mini_chat": "populated HUD mini feed",
    "family_ui": "integrated family viewport",
    "stall_name": "stall name",
    "character_background": "character background",
}


def main():
    root = Path(__file__).resolve().parents[1]
    for name, marker in CASES.items():
        path = root / "scripts" / f"test_{name}.gd"
        result = subprocess.run(
            [os.environ["G"], "--headless", "--path", root / "client", "--script", path],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=45,
        )
        # A failed GDScript assertion can return to the caller and still exit zero.
        if result.returncode or "ERROR:" in result.stdout or f"PASS {marker}" not in result.stdout:
            raise SystemExit(f"Failed {name}\n{result.stdout}")
        print(f"PASS {name}")


if __name__ == "__main__":
    main()
