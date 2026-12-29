# -*- coding: utf-8 -*-
"""Neon Dash M1 — D3：用 ffmpeg loudnorm 重刷源音频电平。

* audio/music/*.ogg（3 首，44.1 kHz 立体声 Vorbis）：两遍 loudnorm（I=-14 LUFS / TP=-1.0 dBTP，
  linear=true 只做线性增益，不做动态压缩 → 保持原有 27.826 s 无缝循环长度与节拍），写回原文件。
* audio/sfx/*.wav（15 个，48 kHz 立体声 16-bit PCM）：volumedetect 量峰值后做线性增益归一到
  峰值 -1.5 dBFS（削波保护：若已高于 -1.5 dBFS 则只衰减），写回原文件。

用法:
  python -X utf8 tools/audio/renorm_audio.py --root <项目根目录> --report report.json [--only music|sfx]
本脚本只依赖 ffmpeg / ffprobe（PATH 里找得到即可，也可用 --ffmpeg 指定 ffmpeg 完整路径）与标准库。
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

FFMPEG = shutil.which("ffmpeg") or "ffmpeg"
FFPROBE = shutil.which("ffprobe") or "ffprobe"
BGM_TARGET_I = -14.0
BGM_TARGET_TP = -1.0
SFX_TARGET_PEAK = -1.5


def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    return r.returncode, (r.stdout or "") + (r.stderr or "")


def measure_loudnorm(path):
    rc, out = run([FFMPEG, "-hide_banner", "-nostats", "-i", path, "-af",
                   "loudnorm=I=%.1f:TP=%.1f:LRA=11:print_format=json" % (BGM_TARGET_I, BGM_TARGET_TP), "-f", "null", "-"])
    m = re.search(r"\{[^{}]*\"input_i\"[^{}]*\}", out, re.S)
    if not m:
        raise RuntimeError("loudnorm measure failed for %s: %s" % (path, out[-400:]))
    j = json.loads(m.group(0))
    return {k: float(j[k]) for k in ("input_i", "input_tp", "input_lra", "input_thresh", "target_offset")}


def probe_duration(path):
    rc, out = run([FFPROBE, "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path])
    try:
        return float(out.strip().splitlines()[0])
    except Exception:
        return -1.0


def process_bgm(path, tmpdir):
    before = measure_loudnorm(path)
    dur_before = probe_duration(path)
    out_path = os.path.join(tmpdir, os.path.basename(path))
    af = ("loudnorm=I=%.1f:TP=%.1f:LRA=11:measured_I=%.2f:measured_TP=%.2f:measured_LRA=%.2f:measured_thresh=%.2f:offset=%.2f:linear=true:print_format=json"
          % (BGM_TARGET_I, BGM_TARGET_TP, before["input_i"], before["input_tp"], before["input_lra"], before["input_thresh"], before["target_offset"]))
    rc, out = run([FFMPEG, "-hide_banner", "-nostats", "-y", "-i", path, "-af", af, "-ar", "44100", "-ac", "2", "-c:a", "libvorbis", "-q:a", "5", out_path])
    if rc != 0 or not os.path.exists(out_path):
        raise RuntimeError("loudnorm encode failed for %s: %s" % (path, out[-400:]))
    after = measure_loudnorm(out_path)
    dur_after = probe_duration(out_path)
    os.replace(out_path, path)
    return {"file": os.path.basename(path), "kind": "bgm", "before_i": round(before["input_i"], 2), "before_tp": round(before["input_tp"], 2),
            "after_i": round(after["input_i"], 2), "after_tp": round(after["input_tp"], 2), "dur_before": round(dur_before, 3), "dur_after": round(dur_after, 3),
            "size": os.path.getsize(path)}


def volumedetect(path):
    rc, out = run([FFMPEG, "-hide_banner", "-nostats", "-i", path, "-af", "volumedetect", "-f", "null", "-"])
    m_max = re.search(r"max_volume:\s*(-?[0-9.]+)\s*dB", out)
    m_mean = re.search(r"mean_volume:\s*(-?[0-9.]+)\s*dB", out)
    if not m_max:
        raise RuntimeError("volumedetect failed for %s: %s" % (path, out[-300:]))
    return float(m_max.group(1)), (float(m_mean.group(1)) if m_mean else 0.0)


def process_sfx(path, tmpdir):
    peak_db, mean_db = volumedetect(path)
    gain_db = SFX_TARGET_PEAK - peak_db
    out_path = os.path.join(tmpdir, os.path.basename(path))
    rc, out = run([FFMPEG, "-hide_banner", "-nostats", "-y", "-i", path, "-af", "volume=%.3fdB" % gain_db, "-ar", "48000", "-ac", "2", "-c:a", "pcm_s16le", out_path])
    if rc != 0 or not os.path.exists(out_path):
        raise RuntimeError("sfx gain failed for %s: %s" % (path, out[-300:]))
    peak_after, mean_after = volumedetect(out_path)
    size_after = os.path.getsize(out_path)
    os.replace(out_path, path)
    return {"file": os.path.basename(path), "kind": "sfx", "before_peak": round(peak_db, 2), "gain_db": round(gain_db, 2),
            "after_peak": round(peak_after, 2), "after_mean": round(mean_after, 2), "size": size_after}


def main():
    global FFMPEG, FFPROBE
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", required=True, help="project root containing audio/music and audio/sfx")
    ap.add_argument("--report", default="")
    ap.add_argument("--only", default="")
    ap.add_argument("--ffmpeg", default=FFMPEG)
    args = ap.parse_args()
    FFMPEG = args.ffmpeg
    FFPROBE = os.path.join(os.path.dirname(FFMPEG), "ffprobe.exe") if os.path.dirname(FFMPEG) else (shutil.which("ffprobe") or "ffprobe")
    rep = {"bgm": [], "sfx": []}
    tmpdir = tempfile.mkdtemp(prefix="nd_renorm_")
    if args.only in ("", "music", "bgm"):
        mdir = os.path.join(args.root, "audio", "music")
        for fn in sorted(os.listdir(mdir)):
            if fn.lower().endswith(".ogg"):
                r = process_bgm(os.path.join(mdir, fn), tmpdir)
                rep["bgm"].append(r)
                print("BGM %-32s I %.2f -> %.2f LUFS | TP %.2f -> %.2f dBTP | dur %.3f -> %.3f | %dB" % (r["file"], r["before_i"], r["after_i"], r["before_tp"], r["after_tp"], r["dur_before"], r["dur_after"], r["size"]), flush=True)
    if args.only in ("", "sfx"):
        sdir = os.path.join(args.root, "audio", "sfx")
        for fn in sorted(os.listdir(sdir)):
            if fn.lower().endswith(".wav"):
                r = process_sfx(os.path.join(sdir, fn), tmpdir)
                rep["sfx"].append(r)
                print("SFX %-16s peak %.2f -> %.2f dBFS (gain %+.2f dB) mean %.2f | %dB" % (r["file"], r["before_peak"], r["after_peak"], r["gain_db"], r["after_mean"], r["size"]), flush=True)
    try:
        os.rmdir(tmpdir)
    except Exception:
        pass
    if args.report:
        os.makedirs(os.path.dirname(args.report), exist_ok=True)
        open(args.report, "w", encoding="utf-8").write(json.dumps(rep, ensure_ascii=False, indent=1))
    print("RENORM DONE bgm=%d sfx=%d" % (len(rep["bgm"]), len(rep["sfx"])), flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
