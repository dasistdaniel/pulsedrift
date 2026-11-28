#!/usr/bin/env python3
"""Synthetisiert 5 Musik-Tracks (135 BPM) und alle SFX als 16-bit-WAV nach assets/audio/.

Platzhalter, bis echte Tracks vorliegen. Nutzung: python3 tools/synth_audio.py
"""
import os
import wave

import numpy as np

SR = 44100
BPM = 135
BEAT = 60 / BPM  # 0.4444 s = exakt 19600 Samples
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(1350)


def save(name, x, peak=0.89):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def t_of(dur):
    return np.arange(int(dur * SR)) / SR


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def sweep(f0, f1, dur, rate):
    t = t_of(dur)
    f = f1 + (f0 - f1) * np.exp(-t * rate)
    return np.sin(2 * np.pi * np.cumsum(f) / SR), t


def saw(freq, t):
    return 2 * ((t * freq) % 1.0) - 1


def square(freq, t):
    return np.sign(np.sin(2 * np.pi * freq * t))


def note(n):  # MIDI -> Hz
    return 440 * 2 ** ((n - 69) / 12)


def place(buf, x, start_s, gain=1.0):
    i = int(round(start_s * SR))
    j = min(len(buf), i + len(x))
    if i < len(buf):
        buf[i:j] += x[: j - i] * gain


# ------------------------------------------------------------------ Musik
# Alle Tracks: 135 BPM, 16 Takte (64 Beats = 1 254 400 Samples) – gleiche Länge, damit
# BeatSync taktgenau zwischen ihnen wechseln kann.
BARS = 16
N_BEATS = BARS * 4


def empty_track():
    return np.zeros(int(round(N_BEATS * BEAT * SR)))


def svf_lowpass(x, cutoff, q):
    """Resonanter 2-Pol-Tiefpass (Chamberlin). q klein = viel Resonanz."""
    f = 2 * np.sin(np.pi * min(cutoff, 6000) / SR)
    low = band = 0.0
    y = np.empty_like(x)
    for i, v in enumerate(x):
        low += f * band
        high = v - low - q * band
        band += f * high
        y[i] = low
    return y


def make_kick(f0=160, f1=44, rate=28, decay=6.5, drive=1.6, click=0.25):
    k, t = sweep(f0, f1, 0.42, rate)
    x = k * np.exp(-t * decay) + click * rng.standard_normal(len(t)) * np.exp(-t * 300)
    return np.tanh(x * drive)


def make_hat(dur=0.05, hp=7000, decay=90):
    t = t_of(dur)
    return highpass(rng.standard_normal(len(t)), hp) * np.exp(-t * decay)


def make_clap(tail=18):
    tc = t_of(0.3)
    n = highpass(lowpass(rng.standard_normal(len(tc)), 2500), 700)
    env = np.exp(-tc * tail)
    for d in (0.0, 0.011, 0.022):
        env += np.where(tc >= d, np.exp(-(tc - d) * 160), 0) * 0.6
    return n * env


def make_ride():
    t = t_of(0.35)
    metal = sum(square(f, t) for f in (3150, 4270, 5920, 7310))
    return highpass(metal * 0.3 + rng.standard_normal(len(t)) * 0.4, 5000) * np.exp(-t * 9)


def snare_roll(total, bar, gain=0.2):
    """Wirbel im letzten Takt als Übergang zum Loop-Anfang."""
    t = t_of(0.12)
    for k in range(16):
        n = highpass(rng.standard_normal(len(t)), 1200 + k * 120) * np.exp(-t * 30)
        place(total, n, (bar * 4 + k / 4) * BEAT, gain * (0.4 + 0.6 * k / 15))


def offbeat_bass(f, cutoff, length=0.48, drive=1.0):
    tb = t_of(BEAT * length)
    b = (saw(f, tb) * 0.7 + np.sin(2 * np.pi * f * tb)) * np.exp(-tb * 7)
    return np.tanh(lowpass(b, cutoff) * drive)


def stab(root, intervals=(0, 3, 7), dur=0.3, cutoff=1800, decay=11):
    t = t_of(dur)
    chord = sum(saw(note(root + iv) * d, t) for iv in intervals for d in (0.997, 1.003))
    return lowpass(chord * np.exp(-t * decay), cutoff)


def track_drive_a():
    """A-Moll, Offbeat-Bass, Stabs – der ursprüngliche Loop, auf 16 Takte erweitert."""
    total = empty_track()
    kick, hat, ohat, clap, ride = make_kick(), make_hat(), make_hat(0.16, 6000, 22), make_clap(), make_ride()
    line = [33, 33, 33, 36, 33, 33, 31, 31] * 2
    for b in range(N_BEATS):
        bar, beat = divmod(b, 4)
        s = b * BEAT
        place(total, kick, s)
        for sub in range(4):
            if sub == 2:
                place(total, ohat, s + sub * BEAT / 4, 0.16 if bar >= 1 else 0.0)
            else:
                place(total, hat, s + sub * BEAT / 4, 0.07 if sub % 2 else 0.11)
        if beat in (1, 3) and bar >= 2:
            place(total, clap, s, 0.28)
        if bar >= 12:
            place(total, ride, s + BEAT / 2, 0.05)
        place(total, offbeat_bass(note(line[bar]), 380 + 300 * (bar % 4) / 3), s + BEAT / 2, 0.55)
        if 4 <= bar < 15 and beat in (0, 2) and (b % 3 != 1):
            place(total, stab(line[bar] + 24), s + BEAT * 0.75, 0.05)
    snare_roll(total, 15)
    return total


def track_drive_b():
    """D-Moll, rollender 16tel-Bass, Ride, Arpeggio-Lead."""
    total = empty_track()
    kick, hat, clap, ride = make_kick(150, 46, 24), make_hat(0.04, 8000, 110), make_clap(16), make_ride()
    roots = [38, 38, 41, 36] * 4                      # D F C pro Takt
    arp = [0, 7, 12, 15, 12, 7, 3, 7]
    t16 = t_of(BEAT / 4 * 0.9)
    for b in range(N_BEATS):
        bar, beat = divmod(b, 4)
        s = b * BEAT
        place(total, kick, s)
        if beat in (1, 3):
            place(total, clap, s, 0.26)
        place(total, ride, s + BEAT / 2, 0.06)
        for sub in range(4):
            place(total, hat, s + sub * BEAT / 4, 0.09 if sub == 2 else 0.05)
            if sub > 0:  # rollender Bass zwischen den Kicks
                f = note(roots[bar] - 12 + (12 if sub == 3 and bar % 2 else 0))
                n = lowpass((saw(f, t16) * 0.8 + np.sin(2 * np.pi * f * t16)) * np.exp(-t16 * 14), 520)
                place(total, n, s + sub * BEAT / 4, 0.42)
            if bar >= 4 and bar != 15:
                f = note(roots[bar] + 24 + arp[(b * 4 + sub) % 8])
                lead = (square(f, t16) * 0.4 + np.sin(2 * np.pi * f * t16)) * np.exp(-t16 * 18)
                place(total, lowpass(lead, 2600), s + sub * BEAT / 4, 0.045 + 0.02 * (bar >= 8))
    snare_roll(total, 15, 0.18)
    return total


def track_drive_c():
    """Acid: 303-artige 16tel-Linie mit resonantem Filter-Sweep über 16 Takte."""
    total = empty_track()
    kick, hat, ohat, clap = make_kick(170, 42, 30, 6.0, 2.0), make_hat(), make_hat(0.14, 6500, 25), make_clap()
    pattern = [0, 0, 12, 0, 3, 0, 15, 10, 0, 0, 12, 7, 0, 5, 3, 12]
    accent = [1, 0, 1, 0, 0, 1, 1, 0, 1, 0, 1, 0, 0, 1, 0, 1]
    t16 = t_of(BEAT / 4)
    for b in range(N_BEATS):
        bar, beat = divmod(b, 4)
        s = b * BEAT
        place(total, kick, s)
        if beat in (1, 3) and bar >= 1:
            place(total, clap, s, 0.24)
        for sub in range(4):
            place(total, ohat if sub == 2 else hat, s + sub * BEAT / 4, 0.14 if sub == 2 else 0.06)
            step = (b * 4 + sub) % 16
            if bar < 2 and sub % 2:
                continue  # Intro: halbe Linie
            f = note(33 + pattern[step])
            sweep_pos = 0.5 - 0.5 * np.cos(2 * np.pi * (b * 4 + sub) / (N_BEATS * 4))
            cutoff = 350 + 2200 * sweep_pos + 900 * accent[step]
            env = np.exp(-t16 * (9 if accent[step] else 16))
            acid = svf_lowpass(saw(f, t16) * env, cutoff, 0.18)
            place(total, np.tanh(acid * 2.2), s + sub * BEAT / 4, 0.32)
    snare_roll(total, 15, 0.16)
    return total


def track_boss():
    """E-Phrygisch, verzerrte Kick + Rumble, Alarm-Stabs, Tom-Fills – für den Heavy."""
    total = empty_track()
    kick = make_kick(190, 38, 26, 5.0, 3.2, 0.35)
    hat, clap = make_hat(0.04, 7500, 100), make_clap(10)
    tr = t_of(BEAT * 0.5)
    line = [28, 28, 29, 28, 28, 28, 31, 29] * 2
    for b in range(N_BEATS):
        bar, beat = divmod(b, 4)
        s = b * BEAT
        place(total, kick, s, 1.0)
        rumble = lowpass(rng.standard_normal(len(tr)), 120) * np.exp(-tr * 5) * 3
        place(total, np.tanh(rumble), s + BEAT * 0.25, 0.35)
        for sub in range(4):
            place(total, hat, s + sub * BEAT / 4, 0.1 if sub % 2 else 0.05)
        if beat in (1, 3):
            place(total, clap, s, 0.3)
        place(total, offbeat_bass(note(line[bar] + 12), 600, 0.45, 2.5), s + BEAT / 2, 0.45)
        if bar % 2 == 0 and beat == 0 and bar < 15:  # Alarm: Halbton-Wechsel
            ta = t_of(BEAT * 2)
            seq = np.where((ta // (BEAT / 2)) % 2 == 0, note(76), note(77))
            alarm = np.sign(np.sin(2 * np.pi * np.cumsum(seq) / SR)) * np.exp(-ta * 1.2)
            place(total, lowpass(alarm, 2200), s, 0.05)
        if bar in (7, 15) and beat >= 2:  # Tom-Fill
            for k in range(4):
                tom, tt = sweep(180 - k * 25, 70 - k * 8, 0.18, 14)
                place(total, tom * np.exp(-tt * 14), s + (beat - 2) * BEAT * 0 + k * BEAT / 4, 0.35)
    return total


def track_menu():
    """Ruhig: weiche Kick, Pads (Am–F–C–G), Sub-Bass, sanftes Arpeggio ab Takt 9."""
    total = empty_track()
    kick = lowpass(make_kick(110, 45, 18, 7.0, 1.0, 0.05), 900)
    hat = make_hat(0.03, 9000, 120)
    chords = [(45, (0, 3, 7)), (41, (0, 4, 7)), (48, (0, 4, 7)), (43, (0, 4, 7))]  # Am F C G
    bar_len = 4 * BEAT
    tp = t_of(bar_len * 2)
    t8 = t_of(BEAT / 2)
    for i in range(BARS // 2):
        root, ivs = chords[i % 4]
        pad = sum(saw(note(root + 12 + iv) * d, tp) for iv in ivs for d in (0.995, 1.0, 1.005))
        env = np.minimum(1, tp / 0.6) * np.minimum(1, (tp[-1] - tp) / 0.5)
        place(total, lowpass(pad * env, 900), i * 2 * bar_len, 0.06)
        sub = np.sin(2 * np.pi * note(root - 12) * tp) * env
        place(total, sub, i * 2 * bar_len, 0.22)
    for b in range(N_BEATS):
        bar, beat = divmod(b, 4)
        s = b * BEAT
        place(total, kick, s, 0.5)
        place(total, hat, s + BEAT / 2, 0.05)
        if bar >= 8:
            root, ivs = chords[(bar // 2) % 4]
            for h in range(2):
                iv = (0, ivs[1], ivs[2], 12)[(b * 2 + h) % 4]
                f = note(root + 24 + iv)
                pluck = np.sin(2 * np.pi * f * t8) * np.exp(-t8 * 9)
                place(total, pluck, s + h * BEAT / 2, 0.06)
    return total


TRACKS = {
    "music_menu": track_menu,
    "music_drive_a": track_drive_a,
    "music_drive_b": track_drive_b,
    "music_drive_c": track_drive_c,
    "music_boss": track_boss,
}


# ------------------------------------------------------------------ SFX
def sfx():
    out = {}
    t = t_of(0.06)
    f = 1500 - 900 * t / t[-1]
    out["shoot"] = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.exp(-t * 60)

    t = t_of(0.07)
    out["hit"] = (rng.standard_normal(len(t)) * 0.6 + np.sin(2 * np.pi * 520 * t)) * np.exp(-t * 55)

    s, t = sweep(220, 35, 0.4, 9)
    out["explode_small"] = (lowpass(rng.standard_normal(len(t)), 1800) * 1.4 + s) * np.exp(-t * 9)

    s, t = sweep(160, 28, 1.0, 4)
    n = lowpass(rng.standard_normal(len(t)), 1200)
    out["explode_big"] = np.tanh((n * 1.8 + s * 1.2) * np.exp(-t * 3.5) * 2)

    s, t = sweep(420, 70, 0.4, 8)
    out["player_hit"] = np.tanh(saw(1, t) * 0 + (s + 0.5 * square(90, t)) * 3) * np.exp(-t * 6)

    t = t_of(0.24)
    seq = np.where(t < 0.07, note(76), np.where(t < 0.14, note(81), note(88)))
    out["pickup"] = np.sign(np.sin(2 * np.pi * np.cumsum(seq) / SR)) * np.exp(-((t % 0.07) * 18)) * 0.6

    s, t = sweep(1400, 50, 0.9, 5)
    out["emp"] = (s + lowpass(rng.standard_normal(len(t)), 3000) * 0.5 * np.exp(-t * 4)) * np.exp(-t * 3)

    t = t_of(BEAT * 2)  # loopbar
    f = 110 * (1 + 0.02 * np.sin(2 * np.pi * 16 * t))
    ph = np.cumsum(f) / SR
    out["beam"] = np.tanh((2 * (ph % 1) - 1 + 0.5 * (2 * ((ph * 2.01) % 1) - 1)) * 1.5) * 0.7

    t = t_of(0.5)
    f = 200 * np.exp(t * 3.2)
    out["overdrive"] = np.tanh(np.sin(2 * np.pi * np.cumsum(f) / SR) * 2) * np.minimum(1, (0.5 - t) * 8)

    t = t_of(0.7)
    out["shield"] = sum(np.sin(2 * np.pi * note(n) * t) for n in (69, 76, 81, 88)) * np.exp(-t * 4) * (1 + 0.3 * np.sin(2 * np.pi * 12 * t))

    t = t_of(0.05)
    out["ui_hover"] = square(note(84), t) * np.exp(-t * 70) * 0.4
    t = t_of(0.2)
    seq = np.where(t < 0.06, note(79), note(91))
    out["ui_select"] = np.sign(np.sin(2 * np.pi * np.cumsum(seq) / SR)) * np.exp(-t * 14)

    t = t_of(0.6)
    seq = np.select([t < 0.1, t < 0.2, t < 0.3], [note(69), note(72), note(76)], note(81))
    out["wave_clear"] = (saw(1, t) * 0 + np.sign(np.sin(2 * np.pi * np.cumsum(seq) / SR))) * np.exp(-t * 3) * 0.6

    t = t_of(1.4)
    seq = np.select([t < 0.25, t < 0.5, t < 0.75], [note(64), note(60), note(57)], note(45))
    out["game_over"] = np.tanh(saw(1, t) * 0 + np.sin(2 * np.pi * np.cumsum(seq) / SR) * 2) * np.exp(-t * 1.5)

    t = t_of(0.5)
    out["telegraph"] = np.sin(2 * np.pi * 880 * t) * np.exp(-t * 30) * 0.3
    return out


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    import subprocess
    for name, fn in TRACKS.items():
        save(name, fn(), 0.8)
        # Musik als OGG Vorbis (~90 % kleiner, wichtig für den Web-Export); WAV danach löschen
        wav = os.path.join(OUT, name + ".wav")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "6",
                        os.path.join(OUT, name + ".ogg")], check=True)
        os.remove(wav)
    for name, x in sfx().items():
        save(name, x, 0.7)
    print("ok:", sorted(os.listdir(OUT)))
