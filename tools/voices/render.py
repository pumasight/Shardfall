# Shardfall - GPL-3.0-or-later
# Renders every line of scripts/voice_lines.gd to assets/voice/<role>/<id>.ogg (24 kHz mono, ~48 kbps, radio filter).
# Needs the voice maker outside the repo (Kokoro, Apache-2.0): see render.sh. The model is never copied into the game.
import os, re, subprocess, sys, tempfile
import numpy as np, soundfile as sf
from kokoro_onnx import Kokoro

repo = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
src = open(os.path.join(repo, "scripts", "voice_lines.gd")).read()
model_dir = os.environ.get("SHARDFALL_VOICE_DIR", os.path.expanduser("~/Projects/shardfall-voices"))
k = Kokoro(os.path.join(model_dir, "model/kokoro-v1.0.onnx"), os.path.join(model_dir, "model/voices-v1.0.bin"))

lines = re.findall(r'^\t"(\w+)": \["([^"]+)", "(\w+)", "(\w+)", "([^"]*)"\],$', src, re.M)
voices = dict((m[0], (m[1], m[2])) for m in re.findall(r'^\t"(\w+)": \["(\w+)", "([\w-]+)"\],$', src, re.M))
pool = re.findall(r'\["(\w+)", "([\w-]+)"\]', src.split("const OFFICER_POOL")[1].split("\n\n")[0])
only = sys.argv[1:]   # optional: render only these line ids


def radio(samples, sr, out):
    rng = np.random.default_rng(7)   # same crackle every render
    x = samples / (np.max(np.abs(samples)) + 1e-9) * 0.8
    x = x + rng.normal(0, 0.004, len(x))   # faint hiss
    for _ in range(max(1, len(x) // 9000)):   # a few tiny crackles
        i = int(rng.integers(0, len(x) - 40))
        x[i:i + 20] += rng.normal(0, 0.03, 20)
    tmp = tempfile.mktemp(suffix=".wav")
    sf.write(tmp, np.concatenate([x, np.zeros(int(sr * 0.15))]), sr)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-af",
                    "highpass=f=320,lowpass=f=3400,acompressor=threshold=-20dB:ratio=3,loudnorm=I=-18:TP=-2:LRA=7",
                    "-ar", "24000", "-ac", "1", "-c:a", "libvorbis", "-b:a", "48k", out], check=True)
    os.remove(tmp)


n = 0
for lid, text, kind, role, kw in lines:
    if only and lid not in only:
        continue
    targets = []
    if role == "officer":
        targets = [("officer%d" % i, v) for i, v in enumerate(pool)]
    else:
        targets = [(role, voices[role])]
    for folder, (voice, lang) in targets:
        s, sr = k.create(text, voice=voice, speed=1.0, lang=lang)
        radio(s, sr, os.path.join(repo, "assets", "voice", folder, lid + ".ogg"))
        n += 1
print("rendered", n, "files")
