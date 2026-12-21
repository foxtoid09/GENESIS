"""Batch-evaluate all .sculta scripts into assets/models/*.glb."""
import os
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCULTA_DIR = ROOT / "tools" / "sculta"
MODEL_DIR = ROOT / "assets" / "models"
SCULTA_EXE = Path(os.environ.get("LOCALAPPDATA", "")) / "sculta" / "bin" / "sculta.exe"


def main() -> None:
    if not SCULTA_EXE.exists():
        raise FileNotFoundError(f"Sculta CLI not found at {SCULTA_EXE}")

    MODEL_DIR.mkdir(parents=True, exist_ok=True)
    scripts = sorted(SCULTA_DIR.glob("*.sculta"))
    for script in scripts:
        out_glb = MODEL_DIR / f"{script.stem}.glb"
        cmd = [str(SCULTA_EXE), "eval", "--strict", "--scene", "--out", str(out_glb), str(script)]
        res = subprocess.run(cmd, capture_output=True, text=True, check=False)
        if res.returncode != 0:
            print(f"ERROR evaluating {script.name}:\n{res.stdout}\n{res.stderr}")
            raise SystemExit(res.returncode)
        first_line = res.stdout.splitlines()[0] if res.stdout else "OK"
        print(f"Sculta -> {out_glb.name}: {first_line}")


if __name__ == "__main__":
    main()
