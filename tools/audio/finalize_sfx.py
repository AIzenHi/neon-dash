"""Finalize Neon Dash SFX.

Reads raw earshot outputs from audio/_raw/<name>.wav (relative to the project
root), converts to 48 kHz stereo 16-bit PCM with ffmpeg, then applies a tiny
tail fade, peak-normalizes to -1.5 dBFS (sample peak) and writes
audio/sfx/<name>.wav. Fully deterministic.

Prerequisites: `ffmpeg` on PATH (or set the FFMPEG environment variable to its
full path) and Python with numpy.
"""
import math
import os
import shutil
import subprocess
import sys
import wave

import numpy as np

FFMPEG = os.environ.get("FFMPEG") or shutil.which("ffmpeg") or "ffmpeg"
ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "audio")
RAW = os.path.join(ROOT, "_raw")
OUT = os.path.join(ROOT, "sfx")
TMP = os.path.join(RAW, "_tmp48.wav")

NAMES = ["magnet", "shield_break", "boost", "double_jump", "perfect", "ghost", "mode_switch", "record"]
TARGET_PEAK_DB = -1.5
MAX_DUR = 2.0


def read_wav(path):
    w = wave.open(path, "rb")
    ch = w.getnchannels()
    sr = w.getframerate()
    sw = w.getsampwidth()
    n = w.getnframes()
    data = w.readframes(n)
    w.close()
    assert sw == 2, "expected 16-bit pcm, got %d bytes/sample" % sw
    x = np.frombuffer(data, dtype="<i2").astype(np.float32) / 32768.0
    x = x.reshape(-1, ch)
    return x, sr, ch


def write_wav(path, x, sr):
    x = np.clip(x, -1.0, 1.0)
    pcm = np.round(x * 32767.0).astype("<i2")
    w = wave.open(path, "wb")
    w.setnchannels(x.shape[1])
    w.setsampwidth(2)
    w.setframerate(sr)
    w.writeframes(pcm.tobytes())
    w.close()


def finalize(name):
    src = os.path.join(RAW, name + ".wav")
    if not os.path.exists(src):
        print("MISSING raw", src)
        return False
    subprocess.run([FFMPEG, "-y", "-v", "error", "-i", src, "-ar", "48000", "-ac", "2", "-c:a", "pcm_s16le", TMP], check=True)
    x, sr, ch = read_wav(TMP)
    os.remove(TMP)
    # hard cap to <= 2 s (keep the attack, trim excess tail)
    max_n = int(MAX_DUR * sr)
    if len(x) > max_n:
        x = x[:max_n]
    peak = float(np.max(np.abs(x)))
    if peak < 1e-5:
        print("SILENT raw", name)
        return False
    # scale to -1.5 dBFS sample peak
    target = 10.0 ** (TARGET_PEAK_DB / 20.0)
    x = x * (target / peak)
    # tiny fades (2 ms in, 18 ms out) to avoid clicks and cut tails
    n_in = int(0.002 * sr)
    n_out = int(0.018 * sr)
    if n_in > 0 and len(x) > n_in:
        x[:n_in] *= np.linspace(0.0, 1.0, n_in, dtype=np.float32)[:, None]
    if n_out > 0 and len(x) > n_out:
        x[-n_out:] *= np.linspace(1.0, 0.0, n_out, dtype=np.float32)[:, None]
    dst = os.path.join(OUT, name + ".wav")
    write_wav(dst, x, sr)
    # verify from disk
    y, sr2, ch2 = read_wav(dst)
    pk = float(np.max(np.abs(y)))
    clipped = int(np.sum(np.abs(y) >= 0.9999))
    dur = len(y) / sr2
    print("%-14s %dHz ch=%d dur=%.3fs peak=%.2f dBFS clipped=%d size=%d" % (name, sr2, ch2, dur, 20 * math.log10(pk), clipped, os.path.getsize(dst)))
    return dur <= MAX_DUR and pk <= 10 ** (-1.0 / 20.0) and clipped == 0


ok = True
for nm in NAMES:
    ok = finalize(nm) and ok
print("FINALIZE SFX:", "PASS" if ok else "FAIL")
sys.exit(0 if ok else 1)
