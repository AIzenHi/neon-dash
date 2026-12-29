"""Synthesize Neon Dash BGM loops (sector 2 purple-pink, sector 3 gold-orange).

Needs only numpy and ffmpeg (ffmpeg on PATH, or set the FFMPEG environment
variable). Renders 44.1 kHz stereo 16-bit WAV then encodes to OGG Vorbis with
ffmpeg. 138 BPM, 16 bars = 27.826 s seamless loop (all delay / reverb tails are
wrapped back into the loop start). Output goes to <project>/audio/music.
"""
import math
import os
import shutil
import subprocess
import sys
import wave

import numpy as np

SR = 44100
BPM = 138.0
BARS = 16
BEATS_PER_BAR = 4
BEAT = 60.0 / BPM
BAR = BEAT * BEATS_PER_BAR
N = int(round(BARS * BAR * SR))
FFMPEG = os.environ.get("FFMPEG") or shutil.which("ffmpeg") or "ffmpeg"
_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(_ROOT, "audio", "music")
TMP_DIR = os.path.join(_ROOT, "audio", "_raw")


def midi_f(m):
    return 440.0 * (2.0 ** ((m - 69) / 12.0))


def add(buf, start, sig_l, sig_r=None):
    if sig_r is None:
        sig_r = sig_l
    n = len(sig_l)
    idx = (start + np.arange(n)) % N
    np.add.at(buf[:, 0], idx, sig_l)
    np.add.at(buf[:, 1], idx, sig_r)


def saw(freq, dur, harmonics=14, rolloff=1600.0, detune=0.0, square=False, vib=0.0, vib_rate=5.5):
    n = max(1, int(dur * SR))
    t = np.arange(n) / SR
    f = freq * (2.0 ** (detune / 1200.0))
    if vib > 0.0:
        f_arr = f * (1.0 + vib * np.sin(2 * np.pi * vib_rate * t))
        phase = 2 * np.pi * np.cumsum(f_arr) / SR
    else:
        phase = 2 * np.pi * f * t
    out = np.zeros(n)
    k = 1
    while k <= harmonics:
        if k * f > SR * 0.42:
            break
        if square and k % 2 == 0:
            k += 1
            continue
        amp = (1.0 / k) * math.exp(-k * f / rolloff)
        out += amp * np.sin(k * phase)
        k += 1
    return out


def env_adsr(n, a=0.005, d=0.08, s=0.7, r=0.06):
    t = np.arange(n) / SR
    total = n / SR
    e = np.ones(n) * s
    if a > 0:
        e = np.where(t < a, t / a, e)
    if d > 0:
        mask = (t >= a) & (t < a + d)
        e = np.where(mask, 1.0 + (s - 1.0) * (t - a) / d, e)
    if r > 0 and total > r:
        mask = t > (total - r)
        e = np.where(mask, e * np.maximum(0.0, (total - t) / r), e)
    return e


def kick(dur=0.32, f0=150.0, f1=44.0, decay=13.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-t * 28.0)
    phase = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(phase) * np.exp(-t * decay)
    click = np.exp(-t * 260.0) * 0.35 * np.sin(2 * np.pi * 2100.0 * t)
    return body + click


def noise_burst(dur, decay, highpass=0.0, lowpass=0.0, seed=1, attack=0.001):
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = rng.standard_normal(n)
    # cheap FFT band shaping
    X = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    if highpass > 0:
        X *= 1.0 / (1.0 + (highpass / np.maximum(freqs, 1.0)) ** 4)
    if lowpass > 0:
        X *= 1.0 / (1.0 + (freqs / lowpass) ** 4)
    x = np.fft.irfft(X, n)
    x /= (np.max(np.abs(x)) + 1e-9)
    e = np.exp(-t * decay)
    if attack > 0:
        e *= np.minimum(1.0, t / attack)
    return x * e


def reverb_ir(seconds=1.3, seed=7, decay=4.2, lowpass=5200.0):
    rng = np.random.default_rng(seed)
    n = int(seconds * SR)
    t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-t * decay)
    # soften the top end
    X = np.fft.rfft(ir)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    X *= 1.0 / (1.0 + (freqs / lowpass) ** 2)
    ir = np.fft.irfft(X, n)
    ir /= (np.sqrt(np.sum(ir * ir)) + 1e-9)
    return ir


def convolve_loop(sig, ir):
    # circular convolution of equal-length signals -> seamless on loop
    n = N
    s = np.zeros(n)
    r = np.zeros(n)
    m = min(len(sig), n)
    s[:m] = sig[:m]
    k = min(len(ir), n)
    r[:k] = ir[:k]
    return np.fft.irfft(np.fft.rfft(s) * np.fft.rfft(r), n)


def delay_pingpong(buf_l, buf_r, delay_samples, fb=0.38, taps=5, mix=0.55):
    out_l = buf_l.copy()
    out_r = buf_r.copy()
    dl = buf_l.copy()
    dr = buf_r.copy()
    for k in range(1, taps + 1):
        g = fb ** (k - 1) * mix if k > 0 else 1.0
        g = fb ** (k - 1) * mix
        if k % 2 == 1:
            src_swapped_l = np.roll(dr, k * delay_samples)
            src_swapped_r = np.roll(dl, k * delay_samples)
        else:
            src_swapped_l = np.roll(dl, k * delay_samples)
            src_swapped_r = np.roll(dr, k * delay_samples)
        out_l += src_swapped_l * g
        out_r += src_swapped_r * g
    return out_l, out_r


def write_wav(path, stereo):
    x = np.clip(stereo, -1.0, 1.0)
    pcm = np.round(x * 32767.0).astype("<i2")
    w = wave.open(path, "wb")
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(pcm.tobytes())
    w.close()


# ----------------------------------------------------------------------------
def build_track(spec):
    name = spec["name"]
    prog = spec["prog"]          # 4 chords (list of 4 midi notes), roots (midi)
    roots = spec["roots"]
    downbeat = [i * BEAT for i in range(BEATS_PER_BAR)]
    # buses
    drums = np.zeros((N, 2), dtype=np.float64)
    bass_bus = np.zeros((N, 2), dtype=np.float64)
    pad_bus = np.zeros((N, 2), dtype=np.float64)
    arp_bus = np.zeros((N, 2), dtype=np.float64)
    lead_bus = np.zeros((N, 2), dtype=np.float64)
    verb_send = np.zeros(N, dtype=np.float64)

    # ---- sidechain duck envelope from every kick (4-on-floor)
    duck = np.ones(N, dtype=np.float64)
    for b in range(BARS * BEATS_PER_BAR):
        st = int(round(b * BEAT * SR))
        ln = int(0.30 * SR)
        idx = (st + np.arange(ln)) % N
        e = 1.0 - 0.55 * np.exp(-(np.arange(ln) / SR) / 0.10)
        duck[idx] = np.minimum(duck[idx], e)

    # ---- drums
    kick_s = kick()
    snare_n = noise_burst(0.30, 16.0, highpass=900.0, lowpass=7000.0, seed=11)
    snare_body = np.sin(2 * np.pi * 185.0 * np.arange(int(0.18 * SR)) / SR) * np.exp(-np.arange(int(0.18 * SR)) / SR * 22.0)
    for bar in range(BARS):
        b0 = bar * BAR
        for beat_i in range(4):
            t0 = b0 + beat_i * BEAT
            st = int(round(t0 * SR))
            add(drums, st, kick_s * 0.78, kick_s * 0.78)
            if beat_i == 1 or beat_i == 3:
                sn = np.zeros(int(0.32 * SR))
                sn[:len(snare_n)] += snare_n * 0.62
                sn[:len(snare_body)] += snare_body * 0.30
                add(drums, st, sn * 0.92, sn)
                # snare reverb
                sv = np.zeros(N)
                iv = (st + np.arange(len(sn))) % N
                np.add.at(verb_send, iv, sn * 0.35)
        # hats: 16ths
        for step in range(16):
            t0 = b0 + step * BEAT / 4.0
            acc = 0.55 if step % 4 == 2 else (0.40 if step % 2 == 0 else 0.28)
            if bar >= 8 and step % 8 == 6:
                h = noise_burst(0.14, 26.0, highpass=6000.0, seed=20 + step, attack=0.002) * 0.50
            else:
                h = noise_burst(0.05, 70.0, highpass=6500.0, seed=20 + step + bar) * acc
            pan = 0.32 * (1 if step % 2 == 0 else -1)
            add(drums, int(round(t0 * SR)), h * (1.0 - pan), h * (1.0 + pan))
        # reverse cymbal riser into bar 9 and loop wrap
        if bar == 7 or bar == 15:
            rn = int(BEAT * SR)
            rng = np.random.default_rng(31 + bar)
            ris = rng.standard_normal(rn)
            ris = ris * (np.linspace(0.0, 1.0, rn) ** 2.2)
            Xr = np.fft.rfft(ris)
            fr = np.fft.rfftfreq(rn, 1.0 / SR)
            Xr *= 1.0 / (1.0 + (3200.0 / np.maximum(fr, 1.0)) ** 3)
            ris = np.fft.irfft(Xr, rn)
            ris /= (np.max(np.abs(ris)) + 1e-9)
            add(drums, int(round((b0 + 3 * BEAT) * SR)), ris * 0.13, ris * 0.13)

    # ---- bass
    bass_roll = spec["bass_rolloff"]
    bass_steps = spec["bass_steps"]
    for bar in range(BARS):
        ch = (bar // 1) % 4
        root = roots[ch]
        b0 = bar * BAR
        for step in range(16):
            pat = bass_steps[step]
            if pat is None:
                continue
            note, dur_16 = pat
            midi = root + note
            freq = midi_f(midi)
            dur_s = dur_16 * BEAT / 4.0
            s = saw(freq, dur_s, harmonics=18, rolloff=bass_roll, square=False)
            # sub sine for weight
            tt = np.arange(len(s)) / SR
            s += 0.35 * np.sin(2 * np.pi * freq * tt)
            s *= env_adsr(len(s), a=0.004, d=0.06, s=0.72, r=0.025)
            s = np.tanh(s * 1.2) * 0.30
            add(bass_bus, int(round((b0 + step * BEAT / 4.0) * SR)), s, s)

    # ---- pad chords
    for bar in range(BARS):
        chord = prog[bar % 4]
        b0 = bar * BAR
        dur_s = BAR * 1.02
        pl = np.zeros(int(dur_s * SR))
        pr = np.zeros(int(dur_s * SR))
        for m in chord:
            f = midi_f(m)
            pl += saw(f, dur_s, harmonics=12, rolloff=spec["pad_rolloff"], detune=-7.0)
            pr += saw(f, dur_s, harmonics=12, rolloff=spec["pad_rolloff"], detune=7.0)
        e = env_adsr(len(pl), a=0.12, d=0.3, s=0.82, r=0.28)
        pl *= e * 0.34
        pr *= e * 0.34
        add(pad_bus, int(round(b0 * SR)), pl, pr)

    # ---- arp (16ths)
    arp_pat = spec["arp_pat"]
    for bar in range(BARS):
        chord = prog[bar % 4]
        b0 = bar * BAR
        tones = chord + [chord[0] + 12, chord[1] + 12]
        for step in range(16):
            idx = arp_pat[step % len(arp_pat)]
            m = tones[idx % len(tones)] + 12
            f = midi_f(m)
            dur_s = BEAT / 4.0 * 0.92
            s = saw(f, dur_s, harmonics=10, rolloff=spec["arp_rolloff"], square=True)
            tt = np.arange(len(s)) / SR
            s *= np.exp(-tt * 18.0) * np.minimum(1.0, tt / 0.003)
            amp = 0.44 if step % 4 == 0 else 0.30
            pan = 0.35 * (1 if step % 2 == 0 else -1)
            add(arp_bus, int(round((b0 + step * BEAT / 4.0) * SR)), s * amp * (1.0 - pan), s * amp * (1.0 + pan))

    # ---- lead melody (bars specified in spec["lead"])
    for bar, seq in spec["lead"].items():
        b0 = bar * BAR
        for (beat_pos, midi, dur_beats) in seq:
            f = midi_f(midi)
            dur_s = dur_beats * BEAT
            s = saw(f, dur_s, harmonics=12, rolloff=spec["lead_rolloff"], detune=-4.0, vib=0.006)
            s2 = saw(f, dur_s, harmonics=12, rolloff=spec["lead_rolloff"], detune=+6.0, vib=0.006)
            tt = np.arange(len(s)) / SR
            e = env_adsr(len(s), a=0.015, d=0.12, s=0.75, r=0.09)
            s = (s + 0.6 * s2) * e * 0.42
            add(lead_bus, int(round((b0 + beat_pos * BEAT) * SR)), s * 0.95, s * 1.0)
            # light reverb send
            iv = (int(round((b0 + beat_pos * BEAT) * SR)) + np.arange(len(s))) % N
            np.add.at(verb_send, iv, s * 0.16)

    # ---- sidechain pads/bass/arp
    pad_bus[:, 0] *= duck
    pad_bus[:, 1] *= duck
    bass_bus[:, 0] *= (0.55 + 0.45 * duck)
    bass_bus[:, 1] *= (0.55 + 0.45 * duck)
    arp_bus[:, 0] *= (0.75 + 0.25 * duck)
    arp_bus[:, 1] *= (0.75 + 0.25 * duck)

    # ---- lead delay (dotted 8th ping-pong)
    dly = int(round(BEAT * 0.75 * SR))
    lead_l, lead_r = delay_pingpong(lead_bus[:, 0], lead_bus[:, 1], dly, fb=0.34, taps=4, mix=0.35)
    arp_l, arp_r = delay_pingpong(arp_bus[:, 0], arp_bus[:, 1], int(round(BEAT * 0.75 * SR)), fb=0.32, taps=3, mix=0.30)

    # ---- reverb (circular convolution)
    ir_l = reverb_ir(1.25, seed=5)
    ir_r = reverb_ir(1.25, seed=6)
    send_in = verb_send + pad_bus[:, 0] * 0.22 + pad_bus[:, 1] * 0.22 + lead_bus[:, 0] * 0.12 + arp_bus[:, 1] * 0.08
    rev_l = convolve_loop(send_in, ir_l) * 0.30
    rev_r = convolve_loop(send_in, ir_r) * 0.30

    mix_l = drums[:, 0] + bass_bus[:, 0] + pad_bus[:, 0] + arp_l + lead_l + rev_l + 0.0
    mix_r = drums[:, 1] + bass_bus[:, 1] + pad_bus[:, 1] + arp_r + lead_r + rev_r + 0.0

    # gentle highpass on master (remove sub-30 Hz DC)
    for arr in (mix_l, mix_r):
        Xm = np.fft.rfft(arr)
        fm = np.fft.rfftfreq(N, 1.0 / SR)
        Xm *= 1.0 / (1.0 + (26.0 / np.maximum(fm, 1e-3)) ** 3)
        arr[:] = np.fft.irfft(Xm, N)

    master = np.stack([mix_l, mix_r], axis=1)
    # master tone shaping: tame sub/bass, lift mids and air to sit next to the sector-1 track
    eq_f = np.array([20.0, 60.0, 120.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0])
    eq_g = np.array([0.45, 0.55, 0.72, 1.0, 1.10, 1.30, 1.95, 2.9, 3.7, 4.1])
    for ci in range(2):
        Xm = np.fft.rfft(master[:, ci])
        fm = np.fft.rfftfreq(N, 1.0 / SR)
        gain = np.interp(np.log10(np.maximum(fm, 10.0)), np.log10(eq_f), eq_g)
        master[:, ci] = np.fft.irfft(Xm * gain, N)
    # normalize to target RMS with a peak cap (no soft clipping: keep the transient punch)
    target_rms = 10.0 ** (-19.0 / 20.0)
    rms = np.sqrt(np.mean(master * master))
    master *= target_rms / (rms + 1e-9)
    peak = np.max(np.abs(master))
    if peak > 0.72:
        master *= 0.72 / peak
        rms2 = np.sqrt(np.mean(master * master))
        print("  peak-limited; rms now %.2f dB" % (20 * math.log10(rms2)))
    # safety fade-free loop: nothing to do, everything wraps
    wav_path = os.path.join(TMP_DIR, name + ".wav")
    write_wav(wav_path, master)
    ogg_path = os.path.join(OUT_DIR, name + ".ogg")
    subprocess.run([FFMPEG, "-y", "-v", "error", "-i", wav_path, "-c:a", "libvorbis", "-q:a", "5", "-ar", "44100", "-ac", "2", ogg_path], check=True)
    os.remove(wav_path)
    rms_f = np.sqrt(np.mean(master * master))
    print("%s: dur=%.3fs rms=%.2f dB peak=%.3f -> %s (%d bytes)" % (name, N / SR, 20 * math.log10(rms_f), float(np.max(np.abs(master))), ogg_path, os.path.getsize(ogg_path)))
    return ogg_path


def seq(*items):
    return list(items)


SECTOR2 = {
    "name": "neon_dash_bgm_sector2",
    # Dm | Bb | F | C  (purple / pink zone, dreamy, airy)
    "prog": [[50, 53, 57, 62], [46, 50, 53, 58], [53, 57, 60, 65], [48, 52, 55, 60]],
    "roots": [38, 34, 41, 36],
    "pad_rolloff": 2100.0,
    "arp_rolloff": 3600.0,
    "lead_rolloff": 2600.0,
    "bass_rolloff": 620.0,
    "drive": 1.15,
    "bass_steps": [
        (0, 1), None, (0, 2), None,
        (0, 1), None, (12, 1), None,
        (0, 1), None, (0, 2), None,
        (7, 1), None, (12, 1), (0, 1),
    ],
    "arp_pat": [0, 1, 2, 3, 2, 1, 4, 2, 0, 1, 2, 5, 3, 2, 1, 2],
    "lead": {
        8: seq((0.0, 69, 2.4), (2.3, 65, 0.8), (3.2, 74, 0.7)),
        9: seq((0.0, 65, 2.2), (2.2, 62, 0.8), (3.1, 70, 0.8)),
        10: seq((0.0, 72, 2.3), (2.3, 69, 0.8), (3.2, 77, 0.7)),
        11: seq((0.0, 67, 2.0), (2.0, 64, 0.9), (3.0, 67, 0.9)),
        12: seq((0.0, 74, 1.6), (1.6, 69, 1.2), (2.9, 65, 0.8), (3.7, 69, 0.2)),
        13: seq((0.0, 70, 1.8), (1.9, 65, 1.0), (3.0, 74, 0.9)),
        14: seq((0.0, 77, 1.6), (1.7, 72, 1.0), (2.8, 69, 0.9)),
        15: seq((0.0, 67, 1.2), (1.3, 64, 1.0), (2.4, 67, 1.4)),
    },
}

SECTOR3 = {
    "name": "neon_dash_bgm_sector3",
    # Em | C | G | D  (gold / orange zone, faster feel, bright lead)
    "prog": [[52, 55, 59, 64], [48, 52, 55, 60], [43, 47, 50, 55], [50, 54, 57, 62]],
    "roots": [40, 36, 43, 38],
    "pad_rolloff": 2500.0,
    "arp_rolloff": 4200.0,
    "lead_rolloff": 3000.0,
    "bass_rolloff": 720.0,
    "drive": 1.35,
    "bass_steps": [
        (0, 1), None, (0, 1), (0, 1),
        None, (0, 1), (12, 1), None,
        (0, 1), None, (0, 1), (0, 1),
        None, (7, 1), (12, 1), (0, 1),
    ],
    "arp_pat": [0, 2, 1, 3, 2, 4, 3, 5, 0, 2, 1, 4, 2, 5, 4, 3],
    "lead": {
        4: seq((0.0, 76, 1.3), (1.4, 71, 0.9), (2.4, 67, 0.8), (3.3, 71, 0.6)),
        5: seq((0.0, 72, 1.4), (1.5, 67, 0.9), (2.5, 64, 0.8), (3.4, 67, 0.6)),
        6: seq((0.0, 74, 1.3), (1.4, 71, 0.9), (2.4, 79, 0.8), (3.3, 74, 0.6)),
        7: seq((0.0, 74, 1.6), (1.7, 69, 0.9), (2.7, 66, 1.1)),
        8: seq((0.0, 76, 1.3), (1.4, 71, 0.8), (2.3, 76, 0.8), (3.2, 79, 0.7)),
        9: seq((0.0, 72, 1.4), (1.5, 76, 0.8), (2.4, 79, 0.8), (3.3, 76, 0.6)),
        10: seq((0.0, 74, 1.3), (1.4, 79, 0.8), (2.3, 83, 0.8), (3.2, 79, 0.7)),
        11: seq((0.0, 78, 1.5), (1.6, 74, 0.9), (2.6, 69, 1.2)),
        12: seq((0.0, 76, 1.2), (1.3, 79, 0.8), (2.2, 83, 0.8), (3.1, 79, 0.8)),
        13: seq((0.0, 79, 1.4), (1.5, 76, 0.8), (2.4, 72, 0.8), (3.3, 76, 0.6)),
        14: seq((0.0, 86, 1.2), (1.3, 83, 0.8), (2.2, 79, 0.8), (3.1, 74, 0.8)),
        15: seq((0.0, 78, 1.3), (1.4, 74, 0.8), (2.3, 69, 0.9), (3.3, 74, 0.6)),
    },
}


os.makedirs(TMP_DIR, exist_ok=True)
os.makedirs(OUT_DIR, exist_ok=True)
which = sys.argv[1] if len(sys.argv) > 1 else "all"
if which in ("all", "sector2"):
    build_track(SECTOR2)
if which in ("all", "sector3"):
    build_track(SECTOR3)
print("SYNTH BGM DONE")
