"""Generate small mono envelope strips offline. Runtime needs no audio decoder or plugin."""
from array import array
import json
import math
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
BARS = 128


def envelope(song):
    audio = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(song), "-ac", "1", "-ar", "2000",
        "-f", "s16le", "-",
    ])
    pcm = array("h", audio)
    if sys.byteorder != "little":
        pcm.byteswap()
    values = []
    for index in range(BARS):
        chunk = pcm[len(pcm) * index // BARS:len(pcm) * (index + 1) // BARS]
        values.append(math.sqrt(sum(sample * sample for sample in chunk) / max(1, len(chunk))))
    peak = max(1, max(values))
    return [round(100 * (v / peak) ** 1.6) for v in values]


if __name__ == "__main__":
    waves = {p.stem: envelope(p) for p in sorted((ROOT / "audio/songs").rglob("*"))
             if p.suffix.lower() in (".mp3", ".ogg", ".wav")}
    (ROOT / "data/album_waves.json").write_text(json.dumps(waves, separators=(", ", ": ")) + "\n")
