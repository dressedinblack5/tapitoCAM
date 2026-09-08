#!/usr/bin/env python3
"""CLI helper for tapitocam.sh — loads camera config and prints shell-parseable output."""

import sys

from cameraconfig import CONFIG_DIR_DEFAULT as CONFIG_DIR
from cameraconfig import ConfigManager


def load_json_config() -> list[dict]:
    """Load cameras via ConfigManager (keyring-aware)."""
    return ConfigManager(CONFIG_DIR).load()


def _get(camera: dict, key: str) -> str | None:
    value = camera.get(key)
    return str(value) if value is not None else None


def print_camera_shell(camera: dict) -> bool:
    """Print camera as shell variable assignments. Returns False if malformed."""
    # ponytail: password travels via command-substitution stdout (process-local,
    # never argv), the shell needs it to build the RTSP URL — full fix is a
    # redesign (helper writes the playlist file directly). Kept minimal on purpose.
    username, password, ip = (
        _get(camera, "username"),
        _get(camera, "password"),
        _get(camera, "ip"),
    )
    if not username or password is None or not ip:
        print("Error: camera entry missing username/password/ip.", file=sys.stderr)
        return False
    print(f"TAPO_USER='{username}'")
    # Password needs to be escaped for shell
    password = password.replace("'", "'\\''")
    print(f"TAPO_PASS='{password}'")
    print(f"TAPO_IP='{ip}'")
    print(f"TAPO_QUALITY='{camera.get('quality', 'hd')}'")
    return True


def print_camera_list() -> None:
    """Print all cameras for shell consumption (no passwords — listing only)."""
    cameras = load_json_config()
    if not cameras:
        return

    # Print count
    print(f"TAPO_CAM_COUNT={len(cameras)}")
    for i, cam in enumerate(cameras):
        print(f"TAPO_CAM_{i}_ID={cam.get('id', i)}")
        print(f"TAPO_CAM_{i}_NAME='{cam.get('name', '')}'")
        print(f"TAPO_CAM_{i}_USER='{cam.get('username', '')}'")
        print(f"TAPO_CAM_{i}_IP='{cam.get('ip', '')}'")
        print(f"TAPO_CAM_{i}_QUALITY='{cam.get('quality', 'hd')}'")


def print_single_camera(camera_id: int | None = None) -> bool:
    """Print a single camera (by id or first). Returns True if found."""
    cameras = load_json_config()
    if not cameras:
        return False

    if camera_id is not None:
        cam = next((c for c in cameras if c.get("id") == camera_id), None)
        if not cam:
            return False
    else:
        cam = cameras[0]

    return print_camera_shell(cam)


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--list":
        print_camera_list()
    elif len(sys.argv) > 1 and sys.argv[1] == "--camera":
        try:
            cam_id = int(sys.argv[2]) if len(sys.argv) > 2 else None
        except ValueError:
            print(f"Error: invalid camera id '{sys.argv[2]}'.", file=sys.stderr)
            sys.exit(1)
        if not print_single_camera(cam_id):
            sys.exit(1)
    else:
        # Default: print first camera for backward compatibility
        if not print_single_camera():
            sys.exit(1)


if __name__ == "__main__":
    main()
