"""
Generador procedural de efectos de sonido (SFX) y ambientes "FELT & WOOD COZY"
para Proyecto Limbo.

Estética sonora (inspirada en Gris, A Short Hike, Animal Crossing, Monument Valley):
  - Registro cálido medio-grave (F2–A4; ninguna nota principal por encima de 440 Hz).
  - Cero sweeps tipo arcade / Super Mario y cero campanillas agudas o estridentes.
  - Timbres orgánicos: piano con fieltro (felt piano), kalimba de madera, cuenco tibetano,
    arpa de nylon apagada, foley de tela/musgo/madera maciza/piedra lisa de río.
  - Filtrado pasa-bajos cálido universal (<= 1100–1450 Hz en tonales, <= 1200 Hz en ruido).
  - Ataques suaves (12–35 ms) y reverberación oscura aterciopelada (cola filtrada a 1100 Hz).

Ejecución:
  python tools/audio/generar_sfx_cozy.py
"""

from __future__ import annotations

import os
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

SR = 44100
ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "assets" / "audio" / "sfx"

# Paleta armónica Fmaj9 / Cmaj9 cálida (TODA <= A4 = 440 Hz)
NOTE = {
    "F2": 87.31,
    "G2": 98.00,
    "A2": 110.00,
    "C3": 130.81,
    "D3": 146.83,
    "E3": 164.81,
    "F3": 174.61,
    "G3": 196.00,
    "A3": 220.00,
    "B3": 246.94,
    "C4": 261.63,
    "D4": 293.66,
    "E4": 329.63,
    "F4": 349.23,
    "G4": 392.00,
    "F#4": 369.99,
    "A4": 440.00,
    "B4": 493.88,
    "C5": 523.25,
    "D5": 587.33,
    "E5": 659.25,
    "G5": 783.99,
    "A5": 880.00,
}

RNG = np.random.default_rng(108)


# ─────────────────────────────────────────────────────────────────────────────
# UTILIDADES DSP CÁLIDAS
# ─────────────────────────────────────────────────────────────────────────────

def time_axis(dur: float) -> np.ndarray:
    n = max(1, int(round(dur * SR)))
    return np.linspace(0.0, dur, n, endpoint=False, dtype=np.float64)


def env_soft(dur: float, attack_s: float = 0.018, tau_s: float = 0.16, tail_s: float = 0.018) -> np.ndarray:
    """Envolvente suave sin transitorios duros ni clicks."""
    t = time_axis(dur)
    env = np.exp(-t / max(tau_s, 1e-4))
    na = max(1, min(len(t), int(round(attack_s * SR))))
    if na > 1:
        # curva half-cosine muy sedosa
        env[:na] *= 0.5 - 0.5 * np.cos(np.linspace(0.0, np.pi, na))
    nt = max(1, min(len(t), int(round(tail_s * SR))))
    if nt > 1:
        env[-nt:] *= 0.5 + 0.5 * np.cos(np.linspace(0.0, np.pi, nt))
    return env


def env_adsr(dur: float, a: float = 0.025, d: float = 0.08, s: float = 0.45, r: float = 0.16) -> np.ndarray:
    n = max(1, int(round(dur * SR)))
    na = int(round(a * SR))
    nd = int(round(d * SR))
    nr = int(round(r * SR))
    ns = max(0, n - na - nd - nr)
    parts = []
    if na > 0:
        parts.append(0.5 - 0.5 * np.cos(np.linspace(0.0, np.pi, na)))
    if nd > 0:
        parts.append(np.linspace(1.0, s, nd))
    if ns > 0:
        parts.append(np.full(ns, s))
    if nr > 0:
        parts.append(s * (0.5 + 0.5 * np.cos(np.linspace(0.0, np.pi, nr))))
    out = np.concatenate(parts) if parts else np.ones(n)
    if len(out) < n:
        out = np.pad(out, (0, n - len(out)))
    return out[:n]


def lowpass(sig: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    nyq = 0.5 * SR
    c = float(np.clip(cutoff / nyq, 0.001, 0.99))
    sos = butter(order, c, btype="low", output="sos")
    return sosfilt(sos, sig, axis=0)


def highpass(sig: np.ndarray, cutoff: float, order: int = 1) -> np.ndarray:
    nyq = 0.5 * SR
    c = float(np.clip(cutoff / nyq, 0.0005, 0.99))
    sos = butter(order, c, btype="high", output="sos")
    return sosfilt(sos, sig, axis=0)


def bandpass(sig: np.ndarray, low: float, high: float, order: int = 2) -> np.ndarray:
    nyq = 0.5 * SR
    lo = float(np.clip(low / nyq, 0.001, 0.97))
    hi = float(np.clip(high / nyq, lo + 0.002, 0.99))
    sos = butter(order, [lo, hi], btype="band", output="sos")
    return sosfilt(sos, sig, axis=0)


def brown_noise(n: int) -> np.ndarray:
    w = RNG.standard_normal(n)
    sos = butter(1, 0.025, btype="low", output="sos")
    b = sosfilt(sos, w)
    m = np.max(np.abs(b)) + 1e-9
    return b / m


def pink_noise(n: int) -> np.ndarray:
    w = RNG.standard_normal(n)
    sos = butter(1, 0.06, btype="low", output="sos")
    p = sosfilt(sos, w)
    m = np.max(np.abs(p)) + 1e-9
    return (p / m) * 0.92 + w * 0.08


def soft_sweep(dur: float, f0: float, f1: float) -> np.ndarray:
    """Desplazamiento muy suave de frecuencia para cuerpo físico (no tipo arcade)."""
    t = time_axis(dur)
    u = t / max(dur, 1e-6)
    s = u * u * (3.0 - 2.0 * u)
    f = f0 + (f1 - f0) * s
    phase = 2.0 * np.pi * np.cumsum(f) / SR
    return np.sin(phase)


def felt_piano(freq: float, dur: float = 0.65, warmth: float = 1250.0) -> np.ndarray:
    """Piano con fieltro (felt piano): íntimo, apagado, suave y acogedor."""
    t = time_axis(dur)
    sig = (
        1.00 * np.sin(2.0 * np.pi * freq * t) * np.exp(-t / (dur * 0.48))
        + 0.24 * np.sin(2.0 * np.pi * freq * 2.0 * t) * np.exp(-t / (dur * 0.28))
        + 0.05 * np.sin(2.0 * np.pi * freq * 3.0 * t) * np.exp(-t / (dur * 0.16))
    )
    # suave sonido de fieltro del martillo
    felt = lowpass(brown_noise(len(t)), 520.0) * env_soft(dur, 0.008, 0.022, 0.01) * 0.14
    out = (sig + felt) * env_soft(dur, 0.018, dur * 0.62, 0.03)
    return lowpass(out, min(warmth, freq * 3.8))


def kalimba_wood(freq: float, dur: float = 0.36, warmth: float = 1150.0) -> np.ndarray:
    """Kalimba / marimba grave de madera redondeada."""
    t = time_axis(dur)
    sig = (
        1.00 * np.sin(2.0 * np.pi * freq * t) * np.exp(-t / (dur * 0.36))
        + 0.18 * np.sin(2.0 * np.pi * freq * 2.0 * t) * np.exp(-t / (dur * 0.14))
    )
    tap = bandpass(pink_noise(len(t)), 240.0, 920.0) * env_soft(dur, 0.008, 0.016, 0.008) * 0.12
    out = (sig + tap) * env_soft(dur, 0.014, dur * 0.55, 0.02)
    return lowpass(out, min(warmth, 1300.0))


def nylon_harp(freq: float, dur: float = 0.72, warmth: float = 1200.0) -> np.ndarray:
    """Cuerda de arpa de nylon / Rhodes apagado para notas etéreas cálidas."""
    t = time_axis(dur)
    sig = (
        0.95 * np.sin(2.0 * np.pi * freq * t) * np.exp(-t / (dur * 0.52))
        + 0.22 * np.sin(2.0 * np.pi * freq * 2.0 * t) * np.exp(-t / (dur * 0.32))
        + 0.06 * np.sin(2.0 * np.pi * freq * 3.0 * t) * np.exp(-t / (dur * 0.18))
    )
    # ligerísimo chorus cálido
    sig += 0.18 * np.sin(2.0 * np.pi * (freq * 1.003) * t) * np.exp(-t / (dur * 0.45))
    out = sig * env_soft(dur, 0.022, dur * 0.65, 0.04)
    return lowpass(out, min(warmth, 1250.0))


def singing_bowl(freq: float, dur: float = 0.95, warmth: float = 1150.0) -> np.ndarray:
    """Cuenco tibetano suave y meditativo (sin brillo metálico)."""
    t = time_axis(dur)
    lfo = 0.88 + 0.12 * np.sin(2.0 * np.pi * 2.2 * t)
    sig = (
        0.90 * np.sin(2.0 * np.pi * freq * t)
        + 0.28 * np.sin(2.0 * np.pi * (freq * 1.005) * t)
        + 0.12 * np.sin(2.0 * np.pi * (freq * 2.0) * t)
    ) * lfo
    out = sig * env_adsr(dur, 0.065, 0.16, 0.48, min(0.45, dur * 0.52))
    return lowpass(out, min(warmth, 1200.0))


def wood_tap(freq: float = 210.0, dur: float = 0.14) -> np.ndarray:
    """Toque cálido de madera maciza / fieltro (UI, botones, palancas)."""
    body = soft_sweep(dur, freq * 1.08, freq * 0.78) * env_soft(dur, 0.010, 0.032, 0.012)
    res = np.sin(2.0 * np.pi * freq * 0.52 * time_axis(dur)) * env_soft(dur, 0.012, 0.038, 0.012) * 0.38
    air = bandpass(brown_noise(len(body)), 180.0, 720.0) * env_soft(dur, 0.008, 0.020, 0.010) * 0.18
    return lowpass(body + res + air, 980.0)


def jelly_pop(
    f0: float,
    f1: float,
    dur: float,
    wobble_hz: float = 0.0,
    wobble_amt: float = 0.0,
    cutoff: float = 1750.0,
    snap_gain: float = 0.18,
) -> np.ndarray:
    """Pop suave y elástico tipo gelatina / burbuja mullida (tierno y satisfactorio)."""
    t = time_axis(dur)
    u = t / max(dur, 1e-6)
    s = u * u * (3.0 - 2.0 * u)
    f = f0 + (f1 - f0) * s
    if wobble_hz > 0.0 and wobble_amt > 0.0:
        f = f + wobble_amt * np.sin(2.0 * np.pi * wobble_hz * t) * np.exp(-t / max(dur * 0.48, 1e-4))
    phase = 2.0 * np.pi * np.cumsum(f) / SR
    body = np.sin(phase) + 0.14 * np.sin(2.0 * phase) * np.exp(-t / max(dur * 0.30, 1e-4))
    body *= env_soft(dur, min(0.009, dur * 0.18), dur * 0.48, min(0.014, dur * 0.22))
    snap = bandpass(pink_noise(len(t)), 450.0, 1500.0) * env_soft(dur, 0.004, 0.014, 0.008) * snap_gain
    return lowpass(body + snap, cutoff)


def wool_marimba(freq: float, dur: float = 0.36, cutoff: float = 2100.0) -> np.ndarray:
    """Marimba / gotita de madera con baqueta de lana: redonda, tierna y limpia."""
    t = time_axis(dur)
    sig = (
        1.00 * np.sin(2.0 * np.pi * freq * t) * np.exp(-t / (dur * 0.38))
        + 0.14 * np.sin(2.0 * np.pi * freq * 2.0 * t) * np.exp(-t / (dur * 0.16))
        + 0.03 * np.sin(2.0 * np.pi * freq * 3.0 * t) * np.exp(-t / (dur * 0.09))
    )
    attack_puff = bandpass(pink_noise(len(t)), 350.0, 1200.0) * env_soft(dur, 0.005, 0.014, 0.008) * 0.09
    out = (sig + attack_puff) * env_soft(dur, 0.010, dur * 0.58, 0.022)
    return lowpass(out, cutoff)


def ocarina_note(freq: float, dur: float = 0.45, vib_hz: float = 5.2, vib_amt: float = 4.0, cutoff: float = 1750.0) -> np.ndarray:
    """Flauta / ocarina dulce y tierna con ataque soplado suave y vibrato orgánico."""
    t = time_axis(dur)
    vib = vib_amt * np.sin(2.0 * np.pi * vib_hz * t) * np.clip(t / max(dur * 0.35, 1e-4), 0.0, 1.0)
    ph = 2.0 * np.pi * np.cumsum(freq + vib) / SR
    sig = 0.90 * np.sin(ph) + 0.12 * np.sin(2.0 * ph)
    breath = bandpass(pink_noise(len(t)), max(220.0, freq * 0.6), min(2200.0, freq * 2.4)) * env_soft(dur, 0.018, 0.065, 0.02) * 0.11
    env = env_adsr(dur, 0.028, 0.08, 0.62, min(0.24, dur * 0.42))
    return lowpass((sig + breath) * env, cutoff)


def plucked_harp(freq: float, dur: float = 0.85, cutoff: float = 2100.0) -> np.ndarray:
    """Arpa pulsada cálida con decaimiento natural de cuerda de nylon."""
    t = time_axis(dur)
    sig = (
        0.92 * np.sin(2.0 * np.pi * freq * t) * np.exp(-t / (dur * 0.54))
        + 0.30 * np.sin(2.0 * np.pi * freq * 2.0 * t) * np.exp(-t / (dur * 0.30))
        + 0.10 * np.sin(2.0 * np.pi * freq * 3.0 * t) * np.exp(-t / (dur * 0.18))
        + 0.04 * np.sin(2.0 * np.pi * freq * 4.0 * t) * np.exp(-t / (dur * 0.11))
    )
    pluck = bandpass(pink_noise(len(t)), 400.0, 1800.0) * env_soft(dur, 0.002, 0.009, 0.006) * 0.10
    return lowpass((sig + pluck) * env_soft(dur, 0.006, dur * 0.68, 0.03), cutoff)


def dark_reverb(sig: np.ndarray, mix: float = 0.24, decay: float = 0.44, stereo: bool = False) -> np.ndarray:
    """Reverberación oscura y aterciopelada (delegada a Schroeder hall suave)."""
    return lush_reverb(sig, mix=mix, rt_scale=clamp_rt(decay), stereo=stereo)


def clamp_rt(decay: float) -> float:
    return float(np.clip(decay * 2.1, 0.70, 1.15))


def lush_reverb(sig: np.ndarray, mix: float = 0.30, rt_scale: float = 1.0, stereo: bool = True) -> np.ndarray:
    """Reverberación estéreo real tipo Schroeder/Freeverb (4 combs paralelos + 2 allpass en serie)."""
    extra = int(round(0.95 * SR))
    if stereo and sig.ndim == 1:
        base = np.stack([sig, sig], axis=-1)
    else:
        base = sig
    n_tot = base.shape[0] + extra
    dry = np.zeros((n_tot,) + base.shape[1:], dtype=np.float64)
    dry[: base.shape[0]] = base

    def _schroeder_ch(x: np.ndarray, offset: int) -> np.ndarray:
        comb_delays = [1277 + offset, 1489 + offset, 1741 + offset, 2011 + offset]
        comb_gains = [0.79, 0.76, 0.73, 0.70]
        acc = np.zeros_like(x)
        for d, g in zip(comb_delays, comb_gains):
            gg = float(np.clip(g * (0.94 + 0.08 * rt_scale), 0.55, 0.85))
            a = np.zeros(d + 1, dtype=np.float64)
            a[0] = 1.0
            a[d] = -gg
            b = np.zeros(d + 1, dtype=np.float64)
            b[d] = 1.0
            acc += lfilter(b, a, x)
        y = acc * 0.25
        for d_ap, g_ap in [(227 + offset // 2, 0.5), (557 + offset // 2, 0.5)]:
            b_ap = np.zeros(d_ap + 1, dtype=np.float64)
            a_ap = np.zeros(d_ap + 1, dtype=np.float64)
            b_ap[0] = -g_ap
            b_ap[d_ap] = 1.0
            a_ap[0] = 1.0
            a_ap[d_ap] = -g_ap
            y = lfilter(b_ap, a_ap, y)
        return y

    if dry.ndim == 2:
        wet_l = _schroeder_ch(dry[:, 0], 0)
        wet_r = _schroeder_ch(dry[:, 1], 29)
        wet = np.stack([wet_l, wet_r], axis=-1)
    else:
        wet = _schroeder_ch(dry, 0)

    wet = lowpass(wet, 1850.0)
    out = dry * (1.0 - mix * 0.30) + wet * mix
    out = out - np.mean(out, axis=0, keepdims=True)
    n_in = min(out.shape[0], int(round(0.006 * SR)))
    n_out = min(out.shape[0], int(round(0.045 * SR)))
    if n_in > 1:
        w_in = np.sin(np.linspace(0.0, np.pi * 0.5, n_in))
        out[:n_in] *= w_in[:, None] if out.ndim == 2 else w_in
    if n_out > 1:
        w_out = np.cos(np.linspace(0.0, np.pi * 0.5, n_out))
        out[-n_out:] *= w_out[:, None] if out.ndim == 2 else w_out
    return out


def warm_saturate(sig: np.ndarray, _drive: float = 1.0) -> np.ndarray:
    """Bypass limpio sin distorsión armónica."""
    return sig


def body_resonator(sig: np.ndarray, f1: float = 195.0, f2: float = 460.0) -> np.ndarray:
    """Resonancia sutil de caja de madera acústica."""
    r1 = bandpass(sig, f1 * 0.78, f1 * 1.25, order=2) * 0.42
    r2 = bandpass(sig, f2 * 0.80, f2 * 1.22, order=2) * 0.28
    return sig + r1 + r2


def ks_harp(freq: float, dur: float = 1.1, damping: float = 0.996, brightness: float = 0.55) -> np.ndarray:
    """Arpa acústica real mediante modelado físico Karplus-Strong limpio."""
    n = max(1, int(round(dur * SR)))
    delay = max(2, int(round(SR / max(freq, 40.0))))
    exc = np.zeros(n, dtype=np.float64)
    pluck_len = min(delay, n)
    raw = pink_noise(pluck_len)
    raw = lowpass(raw, min(3200.0, 950.0 + brightness * 2400.0), order=1)
    raw -= np.mean(raw)
    win = np.sin(np.linspace(0.0, np.pi, pluck_len)) ** 2
    exc[:pluck_len] = raw * win
    d = float(np.clip(damping, 0.975, 0.9960))
    a = np.zeros(delay + 2, dtype=np.float64)
    a[0] = 1.0
    a[delay] = -0.5 * d
    a[delay + 1] = -0.5 * d
    y = lfilter([1.0], a, exc)
    y = body_resonator(y, 200.0, 480.0)
    y -= np.mean(y)
    env = env_soft(dur, 0.009, dur * 0.85, 0.050)
    return lowpass(y * env, min(2800.0, 1300.0 + brightness * 1500.0), order=2)


def ks_guitar(freq: float, dur: float = 1.05) -> np.ndarray:
    """Guitarra de nylon cálida (Karplus-Strong amortiguado con caja acústica)."""
    return body_resonator(ks_harp(freq, dur, damping=0.9945, brightness=0.38), 185.0, 420.0)


def bowed_pad(freqs: list[float], dur: float = 2.0, lfo_rate: float = 0.35, cutoff: float = 1550.0) -> np.ndarray:
    """Ensamble de cuerdas frotadas cálidas (chelo/viola suave con detune orgánico y vibrato lento)."""
    t = time_axis(dur)
    out = np.zeros_like(t)
    detunes = [-0.0045, 0.0, 0.0048]
    for f0 in freqs:
        for j, dt in enumerate(detunes):
            f = f0 * (1.0 + dt)
            vib = (0.0022 * f) * np.sin(2.0 * np.pi * (4.1 + j * 0.27) * t + j * 1.1)
            ph = 2.0 * np.pi * np.cumsum(f + vib) / SR
            # Forma de arco suave (rica en armónicos graves sin sonar a sierra digital)
            voice = (
                1.00 * np.sin(ph)
                + 0.42 * np.sin(2.0 * ph)
                + 0.16 * np.sin(3.0 * ph)
                + 0.07 * np.sin(4.0 * ph)
            )
            out += voice * (1.0 / (len(freqs) * len(detunes)))
    breath = 0.86 + 0.14 * np.sin(2.0 * np.pi * lfo_rate * t)
    rosin = bandpass(pink_noise(len(t)), 380.0, 1400.0) * 0.035
    sig = body_resonator((out + rosin) * breath, 190.0, 440.0)
    return lowpass(warm_saturate(sig, 1.32), cutoff)


def wood_flute(freq: float, dur: float = 0.65, vib_hz: float = 4.9, cutoff: float = 1950.0) -> np.ndarray:
    """Flauta dulce de madera con soplo respirado y vibrato natural."""
    t = time_axis(dur)
    ramp = np.clip(t / max(dur * 0.30, 1e-4), 0.0, 1.0)
    vib = (freq * 0.0085) * np.sin(2.0 * np.pi * vib_hz * t) * ramp
    ph = 2.0 * np.pi * np.cumsum(freq + vib) / SR
    tone = 0.88 * np.sin(ph) + 0.20 * np.sin(2.0 * ph) + 0.05 * np.sin(3.0 * ph)
    breath = bandpass(pink_noise(len(t)), max(260.0, freq * 0.65), min(2600.0, freq * 2.2)) * (0.14 * env_soft(dur, 0.025, 0.09, 0.03) + 0.05)
    env = env_adsr(dur, 0.032, 0.09, 0.66, min(0.28, dur * 0.44))
    return lowpass(warm_saturate((tone + breath) * env, 1.22), cutoff)


def overlay(buf: np.ndarray, clip: np.ndarray, start_s: float, gain: float = 1.0) -> np.ndarray:
    idx = int(round(start_s * SR))
    end = idx + clip.shape[0]
    if idx < 0:
        clip = clip[-idx:]
        idx = 0
    if end > buf.shape[0]:
        pad_shape = (end - buf.shape[0],) + buf.shape[1:]
        buf = np.concatenate([buf, np.zeros(pad_shape, dtype=np.float64)], axis=0)
    buf[idx:end] += clip * gain
    return buf


def to_stereo(sig: np.ndarray, pan: float = 0.0) -> np.ndarray:
    if sig.ndim == 2:
        return sig
    pan = float(np.clip(pan, -1.0, 1.0))
    angle = (pan + 1.0) * (np.pi * 0.25)
    return np.stack(
        [sig * np.cos(angle) * np.sqrt(2.0) * 0.707, sig * np.sin(angle) * np.sqrt(2.0) * 0.707],
        axis=-1,
    )


def normalize(sig: np.ndarray, peak: float = 0.72) -> np.ndarray:
    if not np.all(np.isfinite(sig)):
        raise ValueError("La señal contiene NaN o Inf")
    sig = sig - np.mean(sig, axis=0, keepdims=True)
    m = np.max(np.abs(sig))
    if m < 1e-9:
        return sig
    target = min(float(peak), 0.78)
    return np.clip(sig * (target / m), -0.92, 0.92)


def seamless_loop(sig: np.ndarray, fade_s: float = 0.55) -> np.ndarray:
    f = max(8, min(sig.shape[0] // 4, int(round(fade_s * SR))))
    n_out = sig.shape[0] - f
    out = sig[:n_out].copy()
    t = np.linspace(0.0, 1.0, f)
    w_in = 0.5 - 0.5 * np.cos(t * np.pi)
    w_out = 0.5 + 0.5 * np.cos(t * np.pi)
    if sig.ndim == 2:
        w_in = w_in[:, None]
        w_out = w_out[:, None]
    out[:f] = sig[:f] * w_in + sig[n_out:] * w_out
    return out


def save_wav(rel_path: str, sig: np.ndarray, peak: float = 0.76, stereo: bool = False) -> None:
    path = OUT_DIR / rel_path
    path.parent.mkdir(parents=True, exist_ok=True)
    if stereo and sig.ndim == 1:
        sig = np.stack([sig, sig], axis=-1)
    elif not stereo and sig.ndim == 2:
        sig = np.mean(sig, axis=-1)
    sig = normalize(sig, peak)
    pcm = np.int16(np.clip(sig, -1.0, 1.0) * 32767.0)
    channels = 2 if sig.ndim == 2 else 1
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(channels)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def save_ogg(rel_path: str, sig: np.ndarray, peak: float = 0.68, stereo: bool = False, quality: str = "7") -> None:
    path = OUT_DIR / rel_path
    path.parent.mkdir(parents=True, exist_ok=True)
    if stereo and sig.ndim == 1:
        sig = np.stack([sig, sig], axis=-1)
    elif not stereo and sig.ndim == 2:
        sig = np.mean(sig, axis=-1)
    sig = normalize(sig, peak)
    pcm = np.int16(np.clip(sig, -1.0, 1.0) * 32767.0)
    channels = 2 if sig.ndim == 2 else 1

    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp_wav = tf.name
    try:
        with wave.open(tmp_wav, "wb") as wf:
            wf.setnchannels(channels)
            wf.setsampwidth(2)
            wf.setframerate(SR)
            wf.writeframes(pcm.tobytes())
        cmd = [
            "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
            "-i", tmp_wav,
            "-c:a", "libvorbis", "-q:a", quality,
            str(path),
        ]
        subprocess.run(cmd, check=True)
    finally:
        if os.path.exists(tmp_wav):
            os.remove(tmp_wav)


# ─────────────────────────────────────────────────────────────────────────────
# 1. PERSONAJES (musgo, tela, madera suave — cero sweeps tipo Mario)
# ─────────────────────────────────────────────────────────────────────────────

def gen_personajes() -> None:
    # 3 pisadas orgánicas muy suaves y asentadas en el pasto (no suenan pegadas al oído)
    for i, (hp_g, lp_g, hp_t, lp_t, dur) in enumerate([
        (480, 1520, 140, 290, 0.050),
        (520, 1600, 155, 310, 0.046),
        (450, 1450, 130, 275, 0.054),
    ], start=1):
        n = int(round(dur * SR))
        grass = bandpass(pink_noise(n), hp_g, lp_g) * env_soft(dur, 0.005, 0.016, 0.010)
        tap = bandpass(brown_noise(n), hp_t, lp_t) * env_soft(dur, 0.004, 0.011, 0.008)
        sig = lowpass(grass * 0.62 + tap * 0.72, 1550.0)
        save_wav(f"personajes/vivo_paso_{i}.wav", sig, peak=0.46)

    # Salto vivo (un solo pop mullido, redondo, alegre y presente + ligero susurro de tela)
    dur = 0.14
    pop = jelly_pop(200.0, 390.0, 0.110, cutoff=2200.0, snap_gain=0.14)
    cloth = bandpass(pink_noise(int(dur * SR)), 500.0, 1700.0) * env_soft(dur, 0.010, 0.042, 0.016) * 0.24
    buf = overlay(cloth, pop, 0.0, 0.90)
    save_wav("personajes/vivo_salto.wav", lowpass(buf, 2200.0), peak=0.70)

    # Doble salto vivo (un solo sonido unificado y ágil, sin segunda nota ni reverb doble)
    dur = 0.145
    pop = jelly_pop(310.0, 550.0, 0.115, cutoff=2400.0, snap_gain=0.14)
    spin_air = bandpass(pink_noise(int(dur * SR)), 700.0, 2100.0) * env_soft(dur, 0.010, 0.044, 0.016) * 0.26
    buf = overlay(spin_air, pop, 0.0, 0.90)
    save_wav("personajes/vivo_doble_salto.wav", lowpass(buf, 2400.0), peak=0.70)

    # Súper salto (rebote acolchado + gotitas cálidas y tiernas)
    buf = np.zeros(int(0.58 * SR))
    pop = jelly_pop(200.0, 390.0, 0.15, wobble_hz=18.0, wobble_amt=14.0, cutoff=1700.0, snap_gain=0.14)
    buf = overlay(buf, pop, 0.0, 0.72)
    buf = overlay(buf, wool_marimba(NOTE["C4"], 0.36, 1800.0), 0.00, 0.38)
    buf = overlay(buf, wool_marimba(NOTE["E4"], 0.38, 1850.0), 0.05, 0.34)
    buf = overlay(buf, wool_marimba(NOTE["G4"], 0.42, 1900.0), 0.10, 0.32)
    save_wav("personajes/vivo_super_salto.wav", dark_reverb(buf, 0.22), peak=0.70)

    # Rebote sobre fantasma (jelly_pop tierno con ligero wobble elástico)
    buf = np.zeros(int(0.32 * SR))
    jb = jelly_pop(220.0, 360.0, 0.19, wobble_hz=22.0, wobble_amt=22.0, cutoff=1680.0, snap_gain=0.16)
    buf = overlay(buf, jb, 0.0, 0.80)
    buf = overlay(buf, wool_marimba(NOTE["G4"], 0.24, 1800.0), 0.02, 0.32)
    save_wav("personajes/vivo_rebote_fantasma.wav", dark_reverb(buf, 0.20), peak=0.68)

    # Aterrizar suave (juicy: squash mullido y elástico con pequeño rebote)
    dur = 0.125
    t = time_axis(dur)
    u = t / dur
    f_sq = np.where(u < 0.45, 185.0 + (82.0 - 185.0) * (u / 0.45), 82.0 + (118.0 - 82.0) * ((u - 0.45) / 0.55))
    ph_sq = 2.0 * np.pi * np.cumsum(f_sq) / SR
    squash = np.sin(ph_sq) * env_soft(dur, 0.005, 0.045, 0.016)
    puff = bandpass(pink_noise(len(t)), 450.0, 1600.0) * env_soft(dur, 0.006, 0.036, 0.012) * 0.30
    save_wav("personajes/vivo_aterrizar_suave.wav", lowpass(squash * 0.88 + puff, 2000.0), peak=0.72)

    # Aterrizar fuerte (juicy: squash más profundo y jugoso + impacto mullido)
    dur = 0.185
    t = time_axis(dur)
    u = t / dur
    f_sq = np.where(u < 0.48, 170.0 + (56.0 - 170.0) * (u / 0.48), 56.0 + (92.0 - 56.0) * ((u - 0.48) / 0.52))
    ph_sq = 2.0 * np.pi * np.cumsum(f_sq) / SR
    squash = np.sin(ph_sq) * env_soft(dur, 0.005, 0.068, 0.020)
    puff = bandpass(pink_noise(len(t)), 320.0, 1450.0) * env_soft(dur, 0.006, 0.056, 0.016) * 0.38
    save_wav("personajes/vivo_aterrizar_fuerte.wav", lowpass(squash * 0.92 + puff, 1900.0), peak=0.78)

    # Derrape (hojas/pasto suave)
    dur = 0.30
    slide = bandpass(brown_noise(int(dur * SR)), 260.0, 1050.0) * env_adsr(dur, 0.03, 0.08, 0.50, 0.14)
    scuff = soft_sweep(dur, 145, 92) * env_soft(dur, 0.018, 0.09, 0.025) * 0.16
    save_wav("personajes/vivo_derrape.wav", lowpass(slide * 0.74 + scuff, 1100.0), peak=0.62)

    # Embate / dash en suelo (ágil y limpio, sin grano de tierra pesado)
    dur = 0.165
    t = time_axis(dur)
    air = bandpass(pink_noise(len(t)), 650.0, 1850.0) * env_soft(dur, 0.014, 0.056, 0.02) * 0.42
    pop = jelly_pop(250.0, 470.0, 0.130, cutoff=2250.0, snap_gain=0.12)
    buf = overlay(air, pop, 0.0, 0.72)
    save_wav("personajes/vivo_embate.wav", lowpass(buf, 2250.0), peak=0.66)

    # Choque de dash (golpe acolchado de madera + tierra)
    buf = np.zeros(int(0.32 * SR))
    thud = soft_sweep(0.20, 132, 54) * env_soft(0.20, 0.010, 0.062, 0.018)
    wood = wood_tap(165.0, 0.16)
    buf = overlay(buf, thud * 0.82, 0.0, 1.0)
    buf = overlay(buf, wood, 0.01, 0.42)
    save_wav("personajes/vivo_choque_dash.wav", lowpass(buf, 980.0), peak=0.74)

    # Dive / dash aéreo (100% aire sedoso limpio, cero tierra)
    dur = 0.21
    t = time_axis(dur)
    u = t / dur
    f_d = np.where(u < 0.42, 320.0 + (580.0 - 320.0) * (u / 0.42), 580.0 + (340.0 - 580.0) * ((u - 0.42) / 0.58))
    body = np.sin(2.0 * np.pi * np.cumsum(f_d) / SR) * env_soft(dur, 0.014, 0.082, 0.026)
    silk_air = bandpass(pink_noise(len(t)), 950.0, 2200.0) * env_adsr(dur, 0.020, 0.06, 0.34, 0.11) * 0.36
    save_wav("personajes/vivo_dive.wav", lowpass(body * 0.46 + silk_air, 2200.0), peak=0.62)

    # Ground pound inicio (giro / anticipación clara y presente)
    dur = 0.24
    t = time_axis(dur)
    u = t / dur
    f_gp = np.where(u < 0.45, 240.0 + (440.0 - 240.0) * (u / 0.45), 440.0 + (170.0 - 440.0) * ((u - 0.45) / 0.55))
    spin = np.sin(2.0 * np.pi * np.cumsum(f_gp) / SR) * env_soft(dur, 0.008, 0.095, 0.022)
    whoosh = bandpass(pink_noise(len(t)), 450.0, 1900.0) * env_adsr(dur, 0.016, 0.06, 0.45, 0.10) * 0.44
    save_wav("personajes/vivo_ground_pound_inicio.wav", lowpass(spin * 0.80 + whoosh, 2200.0), peak=0.82)

    # Ground pound impacto (rotundo y audible en cualquier altavoz)
    buf = np.zeros(int(0.52 * SR))
    sub = soft_sweep(0.42, 120, 40) * env_soft(0.42, 0.006, 0.14, 0.03)
    punch = bandpass(pink_noise(int(0.32 * SR)), 160.0, 1600.0) * env_soft(0.32, 0.005, 0.095, 0.022) * 0.68
    thud_mid = soft_sweep(0.22, 185, 78) * env_soft(0.22, 0.005, 0.068, 0.018) * 0.62
    buf = overlay(buf, sub * 0.92, 0.0, 1.0)
    buf = overlay(buf, punch, 0.0, 1.0)
    buf = overlay(buf, thud_mid, 0.0, 1.0)
    save_wav("personajes/vivo_ground_pound_impacto.wav", dark_reverb(lowpass(buf, 1900.0), 0.18), peak=0.88)

    # Fantasma salto (flauta dulce suave + cuerda pulsada + seda en reverb de sala)
    buf = np.zeros(int(0.55 * SR))
    air = bandpass(pink_noise(int(0.30 * SR)), 380.0, 1150.0) * env_soft(0.30, 0.025, 0.095, 0.03) * 0.24
    fl = wood_flute(NOTE["A4"], 0.42, 4.8, 1750.0) * 0.34
    hp = ks_harp(NOTE["E4"], 0.48, 0.994, 0.42) * 0.30
    buf = overlay(buf, air, 0.0, 1.0)
    buf = overlay(buf, fl + overlay(np.zeros_like(fl), hp[:len(fl)], 0.0, 1.0), 0.012, 1.0)
    save_wav("personajes/fantasma_salto.wav", lush_reverb(buf, 0.32, 0.95, stereo=False), peak=0.60)

    # Fantasma aterrizar (plop gelatinoso etéreo y tierno)
    dur = 0.145
    t = time_axis(dur)
    u = t / dur
    f_sq = np.where(u < 0.45, 250.0 + (130.0 - 250.0) * (u / 0.45), 130.0 + (175.0 - 130.0) * ((u - 0.45) / 0.55))
    ph_sq = 2.0 * np.pi * np.cumsum(f_sq) / SR
    plop = np.sin(ph_sq) * env_soft(dur, 0.006, 0.056, 0.018)
    puff = bandpass(pink_noise(len(t)), 380.0, 1250.0) * env_soft(dur, 0.008, 0.042, 0.014) * 0.18
    save_wav("personajes/fantasma_aterrizar.wav", lush_reverb(lowpass(plop * 0.85 + puff, 1800.0), 0.24, 0.80, stereo=False), peak=0.62)

    # Fantasma squish (gelatina tierna)
    sq = jelly_pop(300.0, 210.0, 0.17, wobble_hz=20.0, wobble_amt=18.0, cutoff=1550.0, snap_gain=0.14)
    save_wav("personajes/fantasma_squish.wav", lush_reverb(sq, 0.22, 0.80, stereo=False), peak=0.62)

    # Cambio a Fantasma (rasgueo sutil de arpa acústica real A3-E4-B4 + velo de seda)
    dur_cf = 0.36
    t_cf = time_axis(dur_cf)
    swell_cf = bandpass(pink_noise(len(t_cf)), 480.0, 1500.0) * np.power(t_cf / dur_cf, 2.0) * env_soft(dur_cf, 0.04, 0.26, 0.05) * 0.24
    buf_cf = np.zeros((int(0.88 * SR), 2))
    buf_cf = overlay(buf_cf, to_stereo(swell_cf, 0.0), 0.0, 1.0)
    for i, (nn, pan) in enumerate([("A3", -0.22), ("E4", 0.0), ("B4", 0.22)]):
        buf_cf = overlay(buf_cf, to_stereo(ks_harp(NOTE[nn], 0.68, 0.995, 0.45), pan), 0.06 + i * 0.042, 0.34)
    save_wav("personajes/cambio_a_fantasma.wav", lush_reverb(buf_cf, 0.34, 1.0, stereo=True), peak=0.56, stereo=True)

    # Cambio a Vivo (rasgueo cálido de guitarra de nylon real F3-C4-A4)
    dur_cv = 0.30
    t_cv = time_axis(dur_cv)
    settle_cv = bandpass(pink_noise(len(t_cv)), 240.0, 880.0) * env_soft(dur_cv, 0.03, 0.16, 0.05) * 0.24
    buf_cv = np.zeros((int(0.82 * SR), 2))
    buf_cv = overlay(buf_cv, to_stereo(settle_cv, 0.0), 0.0, 1.0)
    for i, (nn, pan) in enumerate([("F3", -0.20), ("C4", 0.02), ("A4", 0.22)]):
        buf_cv = overlay(buf_cv, to_stereo(ks_guitar(NOTE[nn], 0.64), pan), 0.03 + i * 0.038, 0.38)
    save_wav("personajes/cambio_a_vivo.wav", lush_reverb(buf_cv, 0.26, 0.90, stereo=True), peak=0.56, stereo=True)

    # Respawn cozy (arpa acústica + flauta cálida)
    buf = np.zeros((int(0.95 * SR), 2))
    for i, (n_name, pan) in enumerate([("C4", -0.20), ("G4", -0.05), ("C5", 0.10), ("E5", 0.22)]):
        buf = overlay(buf, to_stereo(ks_harp(NOTE[n_name], 0.65, 0.995, 0.50), pan), i * 0.055, 0.34)
    buf = overlay(buf, to_stereo(wood_flute(NOTE["C5"], 0.52, 4.8, 1900.0), 0.0), 0.16, 0.28)
    save_wav("personajes/respawn_cozy.wav", lush_reverb(buf, 0.32, 1.0, stereo=True), peak=0.68, stereo=True)

    # Pareja corazón (dueto suave de arpa + flauta)
    buf = np.zeros(int(1.05 * SR))
    buf = overlay(buf, ks_harp(NOTE["C4"], 0.72, 0.995, 0.45), 0.0, 0.38)
    buf = overlay(buf, ks_harp(NOTE["E4"], 0.75, 0.995, 0.45), 0.14, 0.34)
    buf = overlay(buf, wood_flute(NOTE["G4"], 0.62, 5.0, 1800.0), 0.18, 0.28)
    save_wav("personajes/pareja_corazon.wav", lush_reverb(buf, 0.34, 1.0, stereo=False), peak=0.64)

    # Pareja saludo (guitarra + arpa)
    buf = np.zeros(int(0.75 * SR))
    buf = overlay(buf, ks_guitar(NOTE["C4"], 0.48), 0.0, 0.38)
    buf = overlay(buf, ks_harp(NOTE["G4"], 0.54, 0.995, 0.48), 0.10, 0.34)
    save_wav("personajes/pareja_saludo.wav", lush_reverb(buf, 0.28, 0.95, stereo=False), peak=0.64)


# ─────────────────────────────────────────────────────────────────────────────
# 2. HABILIDADES (cuenco tibetano + brisa grave)
# ─────────────────────────────────────────────────────────────────────────────

def gen_habilidades() -> None:
    # Aura activar (arpa real + cuerdas frotadas + flauta suave en reverb de sala)
    buf = np.zeros(int(1.25 * SR))
    buf = overlay(buf, bowed_pad([NOTE["G3"], NOTE["D4"]], 1.15, 0.45, 1380.0) * env_soft(1.15, 0.10, 0.62, 0.18), 0.0, 0.32)
    buf = overlay(buf, ks_harp(NOTE["D4"], 0.90, 0.995, 0.45), 0.0, 0.34)
    buf = overlay(buf, ks_harp(NOTE["A4"], 0.92, 0.995, 0.48), 0.08, 0.28)
    buf = overlay(buf, wood_flute(NOTE["D4"], 0.72, 4.8, 1500.0), 0.05, 0.26)
    save_wav("habilidades/aura_activar.wav", lush_reverb(buf, 0.36, 1.05, stereo=False), peak=0.64)

    # Aura retraer (cuerda + flauta descendiendo suavemente)
    buf = np.zeros(int(0.58 * SR))
    buf = overlay(buf, wood_flute(NOTE["G4"], 0.38, 4.5, 1450.0), 0.0, 0.32)
    buf = overlay(buf, ks_harp(NOTE["D4"], 0.46, 0.993, 0.35), 0.04, 0.30)
    save_wav("habilidades/aura_retraer.wav", lush_reverb(buf, 0.30, 0.95, stereo=False), peak=0.58)

    # Aura lista (dos cuerdas de arpa muy delicadas)
    buf = np.zeros(int(0.70 * SR))
    buf = overlay(buf, ks_harp(NOTE["D4"], 0.48, 0.995, 0.48), 0.0, 0.32)
    buf = overlay(buf, ks_harp(NOTE["G4"], 0.56, 0.995, 0.50), 0.11, 0.28)
    save_wav("habilidades/aura_lista.wav", lush_reverb(buf, 0.30, 1.0, stereo=False), peak=0.56)

    # Posesión picada (velo de aire + cuerda suave)
    dur = 0.38
    sw = soft_sweep(dur, 290, 150) * env_soft(dur, 0.02, 0.13, 0.04) * 0.32
    air = bandpass(pink_noise(len(sw)), 280.0, 1100.0) * env_soft(dur, 0.02, 0.12, 0.03) * 0.28
    hp = ks_harp(NOTE["A3"], 0.36, 0.992, 0.40) * 0.28
    buf = overlay(sw + air, hp, 0.0, 1.0)
    save_wav("habilidades/posesion_picada.wav", lush_reverb(buf, 0.26, 0.90, stereo=False), peak=0.64)

    # Posesión entrar (pop suave + acorde de arpa y cuerdas)
    buf = np.zeros(int(0.85 * SR))
    pop = soft_sweep(0.18, 140, 230) * env_soft(0.18, 0.012, 0.065, 0.020) * 0.42
    buf = overlay(buf, pop, 0.0, 1.0)
    buf = overlay(buf, bowed_pad([NOTE["A3"], NOTE["E4"]], 0.72, 0.5, 1300.0) * env_soft(0.72, 0.06, 0.38, 0.12), 0.02, 0.32)
    buf = overlay(buf, ks_harp(NOTE["E4"], 0.65, 0.995, 0.45), 0.04, 0.32)
    save_wav("habilidades/posesion_entrar.wav", lush_reverb(buf, 0.32, 1.0, stereo=False), peak=0.66)

    # Posesión salir
    buf = np.zeros(int(0.65 * SR))
    pop = soft_sweep(0.16, 220, 145) * env_soft(0.16, 0.012, 0.060, 0.020) * 0.38
    buf = overlay(buf, pop, 0.0, 1.0)
    buf = overlay(buf, ks_harp(NOTE["G3"], 0.50, 0.994, 0.42), 0.02, 0.34)
    save_wav("habilidades/posesion_salir.wav", lush_reverb(buf, 0.28, 0.95, stereo=False), peak=0.62)

    # Loop planeo (cuerdas frotadas cálidas + armónico de cristal respirando, cero pitidos)
    dur_pl = 5.4
    pad_pl = bowed_pad([NOTE["F3"], NOTE["C4"], NOTE["A4"]], dur_pl, lfo_rate=2.0 / dur_pl, cutoff=1650.0)
    silk_pl = bandpass(pink_noise(len(pad_pl)), 480.0, 1400.0) * 0.10
    rev_pl = lush_reverb(pad_pl * 0.76 + silk_pl, mix=0.40, rt_scale=1.1, stereo=False)
    loop = seamless_loop(lowpass(rev_pl[: int(round(dur_pl * SR))], 1750.0), 0.85)
    save_ogg("habilidades/loop_planeo.ogg", loop, peak=0.36)

    # Loop fantasma mover (murmullo íntimo de cuerda frotada muy tenue + seda aérea)
    dur_mv = 5.4
    pad_mv = bowed_pad([NOTE["C4"], NOTE["G4"]], dur_mv, lfo_rate=1.0 / dur_mv, cutoff=1450.0)
    silk_mv = bandpass(pink_noise(len(pad_mv)), 550.0, 1450.0) * 0.22
    rev_mv = lush_reverb(pad_mv * 0.48 + silk_mv, mix=0.36, rt_scale=1.05, stereo=False)
    loop_m = seamless_loop(lowpass(rev_mv[: int(round(dur_mv * SR))], 1600.0), 0.85)
    save_ogg("habilidades/loop_fantasma_mover.ogg", loop_m, peak=0.26)

    # Loop aura (cuerdas frotadas suaves en D3/A3/F#4)
    dur_au = 4.6
    pad_au = bowed_pad([NOTE["D3"], NOTE["A3"], NOTE["F#4"]], dur_au, lfo_rate=2.0 / dur_au, cutoff=1450.0)
    rev_au = lush_reverb(pad_au, mix=0.38, rt_scale=1.08, stereo=False)
    loop_au = seamless_loop(lowpass(rev_au[: int(round(dur_au * SR))], 1500.0), 0.75)
    save_ogg("habilidades/loop_aura.ogg", loop_au, peak=0.38)


# ─────────────────────────────────────────────────────────────────────────────
# 3. COLECCIONABLES (kalimba / arpa de nylon / felt piano — cero chillidos)
# ─────────────────────────────────────────────────────────────────────────────

def gen_coleccionables() -> None:
    # Moneda vivo: 1 sola gota/nota tierna y limpia de kalimba-arpa (C5) para cantar pentatónica en racha
    dur_mv = 0.28
    t_mv = time_axis(dur_mv)
    drop_mv = (
        0.92 * np.sin(2.0 * np.pi * NOTE["C5"] * t_mv) * np.exp(-t_mv / 0.125)
        + 0.14 * np.sin(2.0 * np.pi * NOTE["C5"] * 2.0 * t_mv) * np.exp(-t_mv / 0.055)
    ) * env_soft(dur_mv, 0.006, 0.16, 0.020)
    tap_mv = bandpass(pink_noise(len(t_mv)), 360.0, 1250.0) * env_soft(dur_mv, 0.003, 0.011, 0.006) * 0.08
    save_wav("coleccionables/moneda_vivo.wav", lowpass(drop_mv + tap_mv, 2050.0), peak=0.66)

    # Moneda fantasma: 1 sola gotita etérea de cristal suave (D5) con aura aterciopelada
    dur_mf = 0.34
    t_mf = time_axis(dur_mf)
    drop_mf = (
        0.82 * np.sin(2.0 * np.pi * NOTE["D5"] * t_mf)
        + 0.18 * np.sin(2.0 * np.pi * (NOTE["D5"] * 1.003) * t_mf)
        + 0.10 * np.sin(2.0 * np.pi * NOTE["D5"] * 2.0 * t_mf) * np.exp(-t_mf / 0.065)
    ) * env_soft(dur_mf, 0.008, 0.15, 0.026)
    save_wav("coleccionables/moneda_fantasma.wav", dark_reverb(lowpass(drop_mf, 1950.0), 0.22), peak=0.64)

    # Gema espiritual: arpa acústica real + flauta dulce (G4, B4, D5, G5)
    buf = np.zeros(int(1.25 * SR))
    for i, n_name in enumerate(["G4", "B4", "D5", "G5"]):
        buf = overlay(buf, ks_harp(NOTE[n_name], 0.85, 0.9955, 0.55), i * 0.06, 0.36)
        buf = overlay(buf, wood_flute(NOTE[n_name], 0.50, 5.0, 1950.0), i * 0.06, 0.20)
    save_wav("coleccionables/gema_espiritual.wav", lush_reverb(buf, 0.34, 1.05, stereo=False), peak=0.72)


# ─────────────────────────────────────────────────────────────────────────────
# 4. MECANISMOS (madera maciza y piedra lisa de río)
# ─────────────────────────────────────────────────────────────────────────────

def gen_mecanismos() -> None:
    # Botón presionar: click acolchado + aviso mecánico cálido -> motivo grave estilo Zelda con arpa+flauta reales
    buf = np.zeros(int(1.18 * SR))
    click = jelly_pop(200.0, 145.0, 0.085, cutoff=1350.0, snap_gain=0.22)
    buf = overlay(buf, click, 0.0, 0.62)
    buf = overlay(buf, wood_tap(NOTE["G3"], 0.11), 0.02, 0.44)
    buf = overlay(buf, ks_guitar(NOTE["C4"], 0.28), 0.08, 0.38)
    for i, n_name in enumerate(["G3", "B3", "D4", "G4"]):
        st = 0.24 + i * 0.095
        buf = overlay(buf, ks_harp(NOTE[n_name], 0.72, 0.995, 0.45), st, 0.42)
        buf = overlay(buf, wood_flute(NOTE[n_name], 0.38, 4.6, 1550.0), st, 0.22)
    save_wav("mecanismos/boton_presionar.wav", lush_reverb(buf, 0.28, 0.98, stereo=False), peak=0.76)

    # Botón soltar (pop elástico ascendente)
    save_wav("mecanismos/boton_soltar.wav", jelly_pop(170.0, 290.0, 0.11, wobble_hz=20.0, wobble_amt=10.0, cutoff=1600.0, snap_gain=0.16), peak=0.64)

    # Palanca activar
    buf = np.zeros(int(0.30 * SR))
    buf = overlay(buf, wood_tap(165.0, 0.14), 0.0, 0.55)
    buf = overlay(buf, kalimba_wood(NOTE["C4"], 0.22, 980.0), 0.08, 0.38)
    save_wav("mecanismos/palanca_activar.wav", lowpass(buf, 1050.0), peak=0.70)

    # Palanca desactivar
    buf = np.zeros(int(0.28 * SR))
    buf = overlay(buf, wood_tap(205.0, 0.14), 0.0, 0.48)
    buf = overlay(buf, kalimba_wood(NOTE["G3"], 0.20, 920.0), 0.08, 0.38)
    save_wav("mecanismos/palanca_desactivar.wav", lowpass(buf, 980.0), peak=0.66)

    # Loop puerta (piedra lisa deslizándose muy suavemente)
    dur = 2.8
    t = time_axis(dur)
    rumble = lowpass(brown_noise(len(t)), 210.0) * (0.80 + 0.20 * np.sin(2.0 * np.pi * 2.0 * t / dur))
    scrape = bandpass(brown_noise(len(t)), 190.0, 520.0) * 0.24
    loop = seamless_loop(rumble * 0.90 + scrape, 0.42)
    save_ogg("mecanismos/loop_puerta.ogg", loop, peak=0.54)

    # Puerta encaje
    dur = 0.32
    thud = soft_sweep(dur, 108, 44) * env_soft(dur, 0.012, 0.095, 0.025)
    rock = lowpass(brown_noise(len(thud)), 420.0) * env_soft(dur, 0.014, 0.08, 0.022) * 0.46
    save_wav("mecanismos/puerta_encaje.wav", dark_reverb(thud * 0.85 + rock, 0.16), peak=0.76)

    # Loop manivela (cadencia acogedora de madera)
    dur = 1.44
    buf = np.zeros(int(dur * SR))
    for k in range(6):
        tok = wood_tap(175.0 if k % 2 == 0 else 198.0, 0.12)
        buf = overlay(buf, tok, k * 0.24, 0.56)
    loop = seamless_loop(lowpass(buf, 960.0), 0.12)
    save_ogg("mecanismos/loop_manivela.ogg", loop, peak=0.60)

    # Estasis congelar / descongelar (cuenco grave, cero agudos)
    buf = np.zeros(int(0.75 * SR))
    buf = overlay(buf, singing_bowl(NOTE["E4"], 0.62, 1120.0), 0.0, 0.34)
    buf = overlay(buf, singing_bowl(NOTE["A3"], 0.65, 1020.0), 0.07, 0.32)
    save_wav("mecanismos/estasis_congelar.wav", dark_reverb(buf, 0.34), peak=0.66)

    buf = np.zeros(int(0.62 * SR))
    buf = overlay(buf, nylon_harp(NOTE["C4"], 0.44, 1050.0), 0.0, 0.32)
    buf = overlay(buf, nylon_harp(NOTE["G3"], 0.48, 980.0), 0.09, 0.30)
    save_wav("mecanismos/estasis_descongelar.wav", dark_reverb(buf, 0.28), peak=0.62)

    # Interruptor aura on/off
    buf = np.zeros(int(0.72 * SR))
    buf = overlay(buf, felt_piano(NOTE["C4"], 0.50, 1120.0), 0.0, 0.38)
    buf = overlay(buf, felt_piano(NOTE["G4"], 0.56, 1180.0), 0.085, 0.30)
    save_wav("mecanismos/interruptor_aura_on.wav", dark_reverb(buf, 0.32), peak=0.66)

    buf = np.zeros(int(0.52 * SR))
    buf = overlay(buf, felt_piano(NOTE["G3"], 0.38, 1020.0), 0.0, 0.34)
    buf = overlay(buf, felt_piano(NOTE["C3"], 0.42, 920.0), 0.08, 0.30)
    save_wav("mecanismos/interruptor_aura_off.wav", dark_reverb(buf, 0.24), peak=0.60)

    # Caja empujar
    dur = 0.24
    wood = soft_sweep(dur, 138, 72) * env_soft(dur, 0.012, 0.065, 0.020)
    scrape = bandpass(brown_noise(len(wood)), 200.0, 680.0) * env_soft(dur, 0.018, 0.095, 0.024) * 0.48
    save_wav("mecanismos/caja_empujar.wav", lowpass(wood * 0.68 + scrape, 880.0), peak=0.70)

    # Muro romper (piedras huecas rodando, cálido y sin estridencia)
    buf = np.zeros(int(0.68 * SR))
    main_thud = soft_sweep(0.32, 122, 40) * env_soft(0.32, 0.010, 0.10, 0.025)
    buf = overlay(buf, main_thud, 0.0, 0.85)
    for k in range(5):
        st = k * 0.065 + RNG.uniform(0.0, 0.025)
        f = RNG.uniform(115.0, 210.0)
        chunk = soft_sweep(0.14, f, f * 0.54) * env_soft(0.14, 0.008, 0.04, 0.012)
        grit = bandpass(brown_noise(len(chunk)), 220.0, 760.0) * env_soft(0.14, 0.008, 0.045, 0.012) * 0.40
        buf = overlay(buf, chunk * 0.62 + grit, st, 0.42)
    save_wav("mecanismos/muro_romper.wav", dark_reverb(lowpass(buf, 960.0), 0.18), peak=0.78)


# ─────────────────────────────────────────────────────────────────────────────
# 5. POSESIÓN (foley cálido + felt piano/cuenco)
# ─────────────────────────────────────────────────────────────────────────────

def gen_posesion() -> None:
    # Cañón cargar
    buf = np.zeros(int(0.28 * SR))
    buf = overlay(buf, soft_sweep(0.20, 125, 195) * env_soft(0.20, 0.014, 0.068, 0.020), 0.0, 0.68)
    buf = overlay(buf, wood_tap(165.0, 0.12), 0.0, 0.36)
    save_wav("posesion/canon_cargar.wav", lowpass(buf, 960.0), peak=0.70)

    # Cañón salir
    dur = 0.22
    pop = soft_sweep(dur, 195, 125) * env_soft(dur, 0.014, 0.068, 0.020)
    save_wav("posesion/canon_salir.wav", lowpass(pop, 920.0), peak=0.66)

    # Cañón disparo (pum grave acolchado + brisa cálida)
    buf = np.zeros(int(0.70 * SR))
    boom = soft_sweep(0.46, 132, 36) * env_soft(0.46, 0.010, 0.15, 0.03)
    puff = lowpass(brown_noise(int(0.40 * SR)), 640.0) * env_soft(0.40, 0.012, 0.12, 0.025) * 0.65
    whoosh = bandpass(pink_noise(int(0.48 * SR)), 240.0, 920.0) * env_soft(0.48, 0.028, 0.16, 0.04) * 0.36
    buf = overlay(buf, boom * 0.90, 0.0, 1.0)
    buf = overlay(buf, puff, 0.0, 1.0)
    buf = overlay(buf, whoosh, 0.02, 0.8)
    save_wav("posesion/canon_disparo.wav", dark_reverb(lowpass(buf, 980.0), 0.22), peak=0.82)

    # Engranaje límite
    buf = np.zeros(int(0.30 * SR))
    buf = overlay(buf, wood_tap(155.0, 0.18), 0.0, 0.56)
    buf = overlay(buf, kalimba_wood(NOTE["G3"], 0.22, 920.0), 0.02, 0.36)
    save_wav("posesion/engranaje_limite.wav", lowpass(buf, 940.0), peak=0.68)

    # Farol encender
    buf = np.zeros(int(0.72 * SR))
    buf = overlay(buf, felt_piano(NOTE["D4"], 0.52, 1150.0), 0.0, 0.34)
    buf = overlay(buf, felt_piano(NOTE["A4"], 0.56, 1200.0), 0.09, 0.28)
    save_wav("posesion/farol_encender.wav", dark_reverb(buf, 0.32), peak=0.64)

    # Farol revelar
    buf = np.zeros(int(0.88 * SR))
    for i, n_name in enumerate(["F3", "C4", "E4"]):
        buf = overlay(buf, nylon_harp(NOTE[n_name], 0.62, 1150.0), i * 0.095, 0.30)
    save_wav("posesion/farol_revelar.wav", dark_reverb(buf, 0.34), peak=0.62)

    # Plataforma temblar
    dur = 0.50
    t = time_axis(dur)
    rum = lowpass(brown_noise(len(t)), 220.0) * (0.64 + 0.36 * np.sin(2.0 * np.pi * 12.0 * t)) * env_adsr(dur, 0.04, 0.08, 0.65, 0.18)
    save_wav("posesion/plataforma_temblar.wav", rum, peak=0.64)

    # Plataforma colapso
    buf = np.zeros(int(0.62 * SR))
    drop = soft_sweep(0.44, 126, 46) * env_soft(0.44, 0.014, 0.15, 0.03)
    crumble = bandpass(brown_noise(int(0.50 * SR)), 160.0, 620.0) * env_soft(0.50, 0.018, 0.17, 0.035) * 0.55
    buf = overlay(buf, drop * 0.78, 0.0, 1.0)
    buf = overlay(buf, crumble, 0.02, 0.8)
    save_wav("posesion/plataforma_colapso.wav", dark_reverb(lowpass(buf, 860.0), 0.20), peak=0.74)


# ─────────────────────────────────────────────────────────────────────────────
# 6. METAS (ESTÉREO — acordes serenos de felt piano)
# ─────────────────────────────────────────────────────────────────────────────

def gen_metas() -> None:
    # Checkpoint activado (ensamble acústico real: arpa + guitarra de nylon + flauta + cuerdas frotadas)
    buf = np.zeros((int(1.85 * SR), 2))
    bg = bowed_pad([NOTE["F3"], NOTE["C4"]], 1.55, 0.35, 1380.0) * env_soft(1.55, 0.14, 0.85, 0.28)
    buf = overlay(buf, to_stereo(bg, 0.0), 0.0, 0.24)
    buf = overlay(buf, to_stereo(ks_guitar(NOTE["F3"], 1.15), -0.28), 0.0, 0.34)
    arpa_seq = [("F3", 0.0, -0.24), ("A3", 0.11, -0.08), ("C4", 0.22, 0.08), ("E4", 0.33, 0.20), ("G4", 0.44, 0.0)]
    for n_name, st, pan in arpa_seq:
        buf = overlay(buf, to_stereo(ks_harp(NOTE[n_name], 1.1, 0.9955, 0.50), pan), st, 0.34)
    buf = overlay(buf, to_stereo(wood_flute(NOTE["G4"], 0.95, 5.0, 1850.0), 0.05), 0.44, 0.30)
    save_wav("metas/checkpoint_activado.wav", lush_reverb(buf, 0.34, 1.08, stereo=True), peak=0.74, stereo=True)

    # Meta victoria (ensamble acústico completo: guitarra, arpa, cuerdas frotadas y flauta)
    buf = np.zeros((int(2.35 * SR), 2))
    bg_v = bowed_pad([NOTE["C3"], NOTE["G3"], NOTE["E4"]], 2.1, 0.30, 1480.0) * env_soft(2.1, 0.16, 1.15, 0.35)
    buf = overlay(buf, to_stereo(bg_v, 0.0), 0.0, 0.24)
    seq = [
        ("C3", 0.00, -0.28), ("G3", 0.14, 0.22), ("A3", 0.28, -0.14),
        ("C4", 0.44, 0.08), ("E4", 0.62, -0.06), ("G4", 0.80, 0.18),
    ]
    for n_name, st, pan in seq:
        buf = overlay(buf, to_stereo(ks_harp(NOTE[n_name], 1.25, 0.9955, 0.52), pan), st, 0.32)
    buf = overlay(buf, to_stereo(ks_guitar(NOTE["C3"], 1.4), -0.22), 0.02, 0.28)
    buf = overlay(buf, to_stereo(wood_flute(NOTE["G4"], 1.15, 5.1, 1950.0), 0.06), 0.78, 0.30)
    save_wav("metas/meta_victoria.wav", lush_reverb(buf, 0.36, 1.12, stereo=True), peak=0.74, stereo=True)


# ─────────────────────────────────────────────────────────────────────────────
# 7. PELIGROS (graves acolchados y viento cálido)
# ─────────────────────────────────────────────────────────────────────────────

def gen_peligros() -> None:
    # Loop torbellino (viento grave suave)
    dur = 3.6
    t = time_axis(dur)
    lfo = 0.68 + 0.32 * np.sin(2.0 * np.pi * 2.0 * t / dur)
    lfo2 = 0.76 + 0.24 * np.sin(2.0 * np.pi * 3.0 * t / dur + 1.1)
    low_w = lowpass(brown_noise(len(t)), 260.0) * lfo
    mid_w = bandpass(brown_noise(len(t)), 240.0, 680.0) * lfo2 * 0.58
    loop = seamless_loop(low_w + mid_w, 0.55)
    save_ogg("peligros/loop_torbellino.ogg", loop, peak=0.52)

    # Vórtice absorber
    dur = 0.56
    sw = soft_sweep(dur, 240, 96) * env_adsr(dur, 0.05, 0.14, 0.48, 0.24) * 0.48
    wind = bandpass(brown_noise(len(sw)), 200.0, 780.0) * env_adsr(dur, 0.05, 0.12, 0.45, 0.22) * 0.45
    save_wav("peligros/vortice_absorber.wav", dark_reverb(sw + wind, 0.24), peak=0.70)

    # Vórtice expulsar
    dur = 0.42
    sw = soft_sweep(dur, 118, 260) * env_soft(dur, 0.016, 0.14, 0.03) * 0.46
    wind = bandpass(brown_noise(len(sw)), 260.0, 920.0) * env_soft(dur, 0.018, 0.13, 0.03) * 0.40
    save_wav("peligros/vortice_expulsar.wav", dark_reverb(sw + wind, 0.22), peak=0.70)

    # Enemigo alerta (aviso suave y misterioso grave)
    buf = np.zeros(int(0.32 * SR))
    buf = overlay(buf, kalimba_wood(NOTE["E3"], 0.18, 860.0), 0.0, 0.48)
    buf = overlay(buf, kalimba_wood(NOTE["G3"], 0.20, 900.0), 0.11, 0.42)
    save_wav("peligros/enemigo_alerta.wav", dark_reverb(buf, 0.20), peak=0.64)

    # Enemigo derrota (pop mullido + nota cálida grave)
    buf = np.zeros(int(0.56 * SR))
    pop = soft_sweep(0.18, 130, 210) * env_soft(0.18, 0.012, 0.062, 0.018) * 0.52
    buf = overlay(buf, pop, 0.0, 1.0)
    buf = overlay(buf, felt_piano(NOTE["C4"], 0.40, 1120.0), 0.04, 0.36)
    buf = overlay(buf, felt_piano(NOTE["E4"], 0.44, 1120.0), 0.12, 0.28)
    save_wav("peligros/enemigo_derrota.wav", dark_reverb(buf, 0.26), peak=0.72)

    # Enemigo golpe
    dur = 0.26
    thud = soft_sweep(dur, 138, 54) * env_soft(dur, 0.012, 0.072, 0.020)
    puff = lowpass(brown_noise(len(thud)), 640.0) * env_soft(dur, 0.012, 0.065, 0.018) * 0.38
    save_wav("peligros/enemigo_golpe.wav", lowpass(thud * 0.80 + puff, 920.0), peak=0.72)

    # Boss tornado
    dur = 0.72
    wind = bandpass(brown_noise(int(dur * SR)), 160.0, 680.0) * env_adsr(dur, 0.06, 0.14, 0.55, 0.32)
    low = soft_sweep(dur, 128, 72) * env_soft(dur, 0.025, 0.24, 0.04) * 0.42
    save_wav("peligros/boss_tornado.wav", dark_reverb(wind * 0.74 + low, 0.22), peak=0.74)

    # Boss impacto
    dur = 0.62
    boom = soft_sweep(dur, 118, 34) * env_soft(dur, 0.010, 0.19, 0.035)
    rock = lowpass(brown_noise(len(boom)), 440.0) * env_soft(dur, 0.012, 0.15, 0.03) * 0.52
    save_wav("peligros/boss_impacto.wav", dark_reverb(boom * 0.90 + rock, 0.22), peak=0.82)

    # Boss daño
    buf = np.zeros(int(0.68 * SR))
    hit = soft_sweep(0.28, 155, 58) * env_soft(0.28, 0.012, 0.09, 0.025) * 0.76
    buf = overlay(buf, hit, 0.0, 1.0)
    buf = overlay(buf, felt_piano(NOTE["A3"], 0.48, 1080.0), 0.05, 0.34)
    buf = overlay(buf, felt_piano(NOTE["C4"], 0.52, 1080.0), 0.13, 0.30)
    save_wav("peligros/boss_dano.wav", dark_reverb(buf, 0.28), peak=0.76)

    # Boss derrota (resolución cálida y profunda)
    buf = np.zeros(int(2.2 * SR))
    boom = soft_sweep(0.60, 130, 38) * env_soft(0.60, 0.014, 0.22, 0.04) * 0.52
    buf = overlay(buf, boom, 0.0, 1.0)
    for i, n_name in enumerate(["F2", "C3", "F3", "A3", "C4", "E4"]):
        buf = overlay(buf, felt_piano(NOTE[n_name], 1.15, 1250.0), 0.12 + i * 0.12, 0.30)
    save_wav("peligros/boss_derrota.wav", dark_reverb(buf, 0.38, stereo=True), peak=0.78, stereo=True)


# ─────────────────────────────────────────────────────────────────────────────
# 8. ENTORNO (madera, hojas suaves, cuenco de cristal grave)
# ─────────────────────────────────────────────────────────────────────────────

def gen_entorno() -> None:
    # Árbol sacudida
    buf = np.zeros(int(0.56 * SR))
    thump = soft_sweep(0.18, 122, 64) * env_soft(0.18, 0.012, 0.055, 0.018) * 0.56
    leaves = bandpass(pink_noise(int(0.46 * SR)), 380.0, 1180.0) * env_adsr(0.46, 0.04, 0.09, 0.36, 0.24) * 0.40
    buf = overlay(buf, thump, 0.0, 1.0)
    buf = overlay(buf, leaves, 0.03, 0.9)
    save_wav("entorno/arbol_sacudida.wav", lowpass(buf, 1250.0), peak=0.66)

    # Loop hojas de árbol ambiental (susurro delicado sin resonancia áspera, seamless 6.4 s)
    dur_h = 6.4
    th = time_axis(dur_h)
    gust = 0.90 + 0.10 * np.sin(2.0 * np.pi * 1.0 * th / dur_h)
    leaves_loop = lowpass(highpass(pink_noise(len(th)), 650.0, order=1), 2200.0, order=1) * gust
    loop_h = seamless_loop(leaves_loop, 1.0)
    save_ogg("entorno/loop_hojas_arbol.ogg", loop_h, peak=0.22, quality="7")

    # Árbol caer (crujido claro y orgánico de tronco + ráfaga creciente de hojas)
    dur = 0.85
    t = time_axis(dur)
    creak = soft_sweep(dur, 260, 110) * (0.55 + 0.45 * np.sin(2.0 * np.pi * 10.0 * t)) * env_adsr(dur, 0.05, 0.16, 0.56, 0.22)
    wood_mid = bandpass(pink_noise(len(t)), 180.0, 680.0) * env_adsr(dur, 0.06, 0.18, 0.52, 0.22) * 0.55
    leaves_ramp = np.linspace(0.25, 1.0, len(t))
    leaves = bandpass(pink_noise(len(t)), 700.0, 2400.0) * leaves_ramp * env_adsr(dur, 0.06, 0.15, 0.60, 0.20) * 0.48
    save_wav("entorno/arbol_caer.wav", lowpass(creak * 0.55 + wood_mid + leaves, 2500.0), peak=0.82)

    # Árbol impacto (golpe sólido y cálido en tierra + lluvia abundante de hojas)
    buf = np.zeros(int(0.76 * SR))
    thud = soft_sweep(0.36, 125, 42) * env_soft(0.36, 0.006, 0.12, 0.025) * 0.90
    wood = bandpass(pink_noise(int(0.30 * SR)), 200.0, 1200.0) * env_soft(0.30, 0.006, 0.095, 0.02) * 0.62
    leaves = bandpass(pink_noise(int(0.68 * SR)), 700.0, 2600.0) * env_soft(0.68, 0.018, 0.24, 0.045) * 0.54
    buf = overlay(buf, thud, 0.0, 1.0)
    buf = overlay(buf, wood, 0.0, 1.0)
    buf = overlay(buf, leaves, 0.02, 1.0)
    save_wav("entorno/arbol_impacto.wav", dark_reverb(lowpass(buf, 2700.0), 0.20), peak=0.86)

    # Cristal resonancia (cuenco de cristal grave y sereno C4, E4, G4)
    buf = np.zeros(int(1.45 * SR))
    for i, n_name in enumerate(["C4", "E4", "G4"]):
        buf = overlay(buf, singing_bowl(NOTE[n_name], 1.15, 1300.0), i * 0.11, 0.28)
    save_wav("entorno/cristal_resonancia.wav", dark_reverb(buf, 0.38), peak=0.64)


# ─────────────────────────────────────────────────────────────────────────────
# 9. UI (ESTÉREO — madera/fieltro ultrasuave)
# ─────────────────────────────────────────────────────────────────────────────

def gen_ui() -> None:
    # Hover: burbujita mínima limpia (un solo toque, sin wobble ni reverb)
    save_wav("ui/ui_hover.wav", jelly_pop(440.0, 520.0, 0.026, cutoff=2400.0, snap_gain=0.10), peak=0.40, stereo=True)

    # Click: 1 pop de gelatina nítido y redondo (sin doble golpe ni reverb)
    save_wav("ui/ui_click.wav", jelly_pop(290.0, 510.0, 0.058, cutoff=2900.0, snap_gain=0.22), peak=0.68, stereo=True)

    # Confirmar: 1 pop de gelatina alegre y claro (sin doble golpe)
    save_wav("ui/ui_confirmar.wav", jelly_pop(340.0, 620.0, 0.068, cutoff=3100.0, snap_gain=0.22), peak=0.70, stereo=True)

    # Volver: 1 bloop suave descendente claro
    save_wav("ui/ui_volver.wav", jelly_pop(450.0, 265.0, 0.065, cutoff=2500.0, snap_gain=0.18), peak=0.64, stereo=True)

    # Toggle on / off: 1 pop claro ascendente / descendente
    save_wav("ui/ui_toggle_on.wav", jelly_pop(280.0, 540.0, 0.062, cutoff=2900.0, snap_gain=0.20), peak=0.66, stereo=True)
    save_wav("ui/ui_toggle_off.wav", jelly_pop(480.0, 250.0, 0.062, cutoff=2600.0, snap_gain=0.18), peak=0.62, stereo=True)

    # Slider tick: gotita limpia
    save_wav("ui/ui_slider.wav", jelly_pop(380.0, 470.0, 0.028, cutoff=2400.0, snap_gain=0.12), peak=0.44, stereo=True)

    # Transición suave
    dur = 0.56
    air = bandpass(brown_noise(int(dur * SR)), 200.0, 720.0) * env_adsr(dur, 0.12, 0.14, 0.34, 0.26)
    save_wav("ui/ui_transicion.wav", dark_reverb(air, 0.26, stereo=True), peak=0.50, stereo=True)

    # Notificación amigable (arpa real + flauta suave)
    buf = np.zeros((int(0.85 * SR), 2))
    buf = overlay(buf, to_stereo(ks_harp(NOTE["C4"], 0.58, 0.995, 0.48), -0.12), 0.0, 0.36)
    buf = overlay(buf, to_stereo(ks_harp(NOTE["G4"], 0.64, 0.995, 0.50), 0.12), 0.11, 0.32)
    save_wav("ui/ui_notificacion.wav", lush_reverb(buf, 0.30, 1.0, stereo=True), peak=0.62, stereo=True)

    # Intro de nivel (cuerdas frotadas profundas + guitarra + flauta)
    buf = np.zeros((int(2.25 * SR), 2))
    bg_i = bowed_pad([NOTE["F2"], NOTE["C3"], NOTE["A3"]], 2.0, 0.28, 1320.0) * env_soft(2.0, 0.28, 1.1, 0.42)
    buf = overlay(buf, to_stereo(bg_i, 0.0), 0.0, 0.30)
    for i, (n_name, pan) in enumerate([("F3", -0.25), ("C4", 0.05), ("E4", 0.25)]):
        buf = overlay(buf, to_stereo(ks_guitar(NOTE[n_name], 1.2), pan), 0.18 + i * 0.14, 0.26)
    save_wav("ui/nivel_intro.wav", lush_reverb(buf, 0.38, 1.12, stereo=True), peak=0.64, stereo=True)

    # Resultado rango S/A (ensamble cálido de arpa + cuerdas + flauta)
    buf = np.zeros((int(2.15 * SR), 2))
    bg_s = bowed_pad([NOTE["F3"], NOTE["C4"]], 1.9, 0.30, 1450.0) * env_soft(1.9, 0.18, 1.05, 0.35)
    buf = overlay(buf, to_stereo(bg_s, 0.0), 0.0, 0.24)
    for n_name, st, pan in [
        ("F3", 0.00, -0.24), ("A3", 0.12, -0.10), ("C4", 0.24, 0.08),
        ("E4", 0.38, 0.20), ("G4", 0.54, 0.00),
    ]:
        buf = overlay(buf, to_stereo(ks_harp(NOTE[n_name], 1.2, 0.9955, 0.52), pan), st, 0.32)
    buf = overlay(buf, to_stereo(wood_flute(NOTE["G4"], 1.0, 5.0, 1900.0), 0.06), 0.56, 0.28)
    save_wav("ui/resultado_rango_s.wav", lush_reverb(buf, 0.36, 1.1, stereo=True), peak=0.72, stereo=True)

    # Resultado rango B/C (guitarra de nylon + arpa)
    buf = np.zeros((int(1.55 * SR), 2))
    for n_name, st, pan in [("C3", 0.00, -0.18), ("G3", 0.14, 0.00), ("C4", 0.28, 0.18)]:
        buf = overlay(buf, to_stereo(ks_guitar(NOTE[n_name], 1.0), pan), st, 0.34)
    save_wav("ui/resultado_rango_ok.wav", lush_reverb(buf, 0.32, 1.02, stereo=True), peak=0.68, stereo=True)

    # Foto obturador (clic mecánico muy cálido)
    buf = np.zeros((int(0.22 * SR), 2))
    c1 = wood_tap(260.0, 0.06)
    c2 = wood_tap(185.0, 0.07)
    buf = overlay(buf, to_stereo(c1, -0.05), 0.0, 0.65)
    buf = overlay(buf, to_stereo(c2, 0.05), 0.065, 0.58)
    save_wav("ui/foto_obturador.wav", lowpass(buf, 1150.0), peak=0.66, stereo=True)


# ─────────────────────────────────────────────────────────────────────────────
# 10. AMBIENTES (ESTÉREO SEAMLESS OGG ~12s, muy suaves <= 550 Hz)
# ─────────────────────────────────────────────────────────────────────────────

def gen_ambiente() -> None:
    dur = 12.6
    t = time_axis(dur)

    # Brisa natural ultra limpia y sedosa (filtros de 1er orden, sin resonancia nasal ni artefactos)
    b_l = lowpass(highpass(pink_noise(len(t)), 45.0, order=1), 420.0, order=1) * (0.92 + 0.08 * np.sin(2.0 * np.pi * t / dur))
    b_r = lowpass(highpass(pink_noise(len(t)), 45.0, order=1), 440.0, order=1) * (0.92 + 0.08 * np.sin(2.0 * np.pi * t / dur + 1.3))
    amb_vivo = seamless_loop(np.stack([b_l, b_r], axis=-1), 1.8)
    save_ogg("ambiente/amb_vivo_brisa.ogg", amb_vivo, peak=0.22, stereo=True, quality="7")

    # Ambiente Fantasma: aire nocturno aún más suave y sereno
    a_l = lowpass(highpass(pink_noise(len(t)), 45.0, order=1), 360.0, order=1) * (0.92 + 0.08 * np.sin(2.0 * np.pi * t / dur + 0.6))
    a_r = lowpass(highpass(pink_noise(len(t)), 45.0, order=1), 380.0, order=1) * (0.92 + 0.08 * np.sin(2.0 * np.pi * t / dur + 2.1))
    amb_fant = seamless_loop(np.stack([a_l, a_r], axis=-1), 1.8)
    save_ogg("ambiente/amb_fantasma_etereo.ogg", amb_fant, peak=0.20, stereo=True, quality="7")

    # Ambiente Menú Cozy: brisa tibia muy tenue y calmada
    m_l = lowpass(highpass(pink_noise(len(t)), 45.0, order=1), 390.0, order=1) * (0.92 + 0.08 * np.sin(2.0 * np.pi * t / dur + 0.3))
    m_r = lowpass(highpass(pink_noise(len(t)), 45.0, order=1), 410.0, order=1) * (0.92 + 0.08 * np.sin(2.0 * np.pi * t / dur + 1.9))
    amb_menu = seamless_loop(np.stack([m_l, m_r], axis=-1), 1.8)
    save_ogg("ambiente/amb_menu_cozy.ogg", amb_menu, peak=0.20, stereo=True, quality="7")


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    gen_personajes()
    gen_habilidades()
    gen_coleccionables()
    gen_mecanismos()
    gen_posesion()
    gen_metas()
    gen_peligros()
    gen_entorno()
    gen_ui()
    gen_ambiente()

    files = sorted(OUT_DIR.rglob("*"))
    audio_files = [f for f in files if f.is_file() and f.suffix in {".wav", ".ogg"}]
    empty = [f for f in audio_files if f.stat().st_size == 0]
    total_kb = sum(f.stat().st_size for f in audio_files) / 1024.0
    print(f"Regenerados {len(audio_files)} archivos FELT & WOOD COZY ({total_kb:.1f} KB) en {OUT_DIR}")
    if empty:
        print(f"ERROR: archivos vacios: {empty}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
