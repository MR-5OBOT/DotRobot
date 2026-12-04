"""Run with a visible target on an idle Hyprland desktop. No mouse clicks are sent."""
import json
import subprocess
import time


def overlay_visible():
    monitors = json.loads(subprocess.check_output(["hyprctl", "layers", "-j"]))
    return any(layer["namespace"] == "vimyx" for monitor in monitors.values()
               for layers in monitor["levels"].values() for layer in layers)


def wait_for(visible):
    for _ in range(100):
        if overlay_visible() == visible:
            return
        time.sleep(.01)
    raise AssertionError(f"Expected overlay visibility {visible}")


def submap():
    return subprocess.check_output(["hyprctl", "submap"], text=True).strip()


assert submap() == "default", "Close the active keyboard mode before running this test."
try:
    for args in ([], ["close"], ["open"]):
        subprocess.run(["./vimyx", *args], check=True)
    wait_for(True)
    assert submap() == "vimyx"
finally:
    subprocess.run(["./vimyx", "close"], check=True)
wait_for(False)
assert submap() == "default"
