"""Run exported Greenfall on a clean native CI runner without Steam or a display."""
import argparse
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile


def check_log(log, demo=False):
    errors = [line for line in log.splitlines() if "ERROR:" in line]
    if errors:
        raise RuntimeError("\n".join(errors[:15]))
    if ("[steam] demo build;" in log) != demo:
        raise RuntimeError("Wrong edition loaded. Check the demo export feature tag.")
    for line in log.splitlines():
        if "[loader] ready in " in line and "res://scenes/slice.tscn" in line:
            print(line)
            return
    raise RuntimeError("Verdance did not finish loading\n" + log[-1200:])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--demo", action="store_true")
    args = parser.parse_args()
    name = "GreenfallDemo" if args.demo else "Greenfall"
    folder = args.folder.resolve()
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        if sys.platform == "darwin":
            subprocess.run(["ditto", "-x", "-k", folder / (name + ".zip"), root], check=True)
            app = root / (name + ".app")
            subprocess.run(["codesign", "--verify", "--strict", app], check=True)
            contents = app / "Contents"
            info = plistlib.loads((contents / "Info.plist").read_bytes())
            exe = contents / "MacOS" / info["CFBundleExecutable"]
            subprocess.run(["lipo", exe, "-verify_arch", "arm64", "x86_64"], check=True)
        elif sys.platform == "win32":
            exe = folder / (name + ".exe")
            if not exe.with_suffix(".pck").is_file():
                raise FileNotFoundError("Missing Windows game data beside " + str(exe))
        else:
            raise SystemExit("Use a Windows or macOS runner")
        log = root / "launch.log"
        subprocess.run([exe, "--headless", "--log-file", log, "--max-fps", "60",
                        "--quit-after", "2400", "--", "--orbit", "--no-steam", "--fresh",
                        "--no-intro", "--save-dir=ci-" + root.name, "--load-report"],
                       cwd=exe.parent, timeout=300, check=True)
        check_log(log.read_text(encoding="utf-8", errors="replace"), args.demo)


if __name__ == "__main__":
    main()
