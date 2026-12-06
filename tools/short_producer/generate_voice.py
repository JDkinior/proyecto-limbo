#!/usr/bin/env python3
"""Generador de voz en off neuronal (edge-tts) + timestamps palabra por palabra.

Sintetiza cada beat de un guion en .mp3, captura eventos WordBoundary,
concatena la pista maestra voiceover.mp3 con pausas naturales usando ffmpeg
y genera segmentos de subtítulos estilo Kinior (2-4 palabras) en voice_timing.json.
"""

from __future__ import annotations

import argparse
import asyncio
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

import edge_tts

DEFAULT_VOICE = "es-MX-JorgeNeural"
DEFAULT_RATE = "+8%"
DEFAULT_PITCH = "+0Hz"


def _find_bin(name: str) -> str:
    b = shutil.which(name)
    if not b:
        raise FileNotFoundError(f"No se encontró '{name}' en el PATH.")
    return b


def probe_audio_duration(path: Path) -> float:
    ffprobe = _find_bin("ffprobe")
    cmd = [
        ffprobe, "-v", "error",
        "-show_entries", "format=duration",
        "-of", "default=noprint_wrappers=1:nokey=1",
        str(path),
    ]
    out = subprocess.check_output(cmd, text=True).strip()
    return float(out)


async def _synth_beat_async(
    text: str,
    out_mp3: Path,
    voice: str,
    rate: str,
    pitch: str,
) -> list[dict[str, Any]]:
    comm = edge_tts.Communicate(text, voice, rate=rate, pitch=pitch, boundary="WordBoundary")
    words: list[dict[str, Any]] = []
    with out_mp3.open("wb") as f:
        async for chunk in comm.stream():
            ctype = chunk.get("type")
            if ctype == "audio":
                f.write(chunk["data"])
            elif ctype == "WordBoundary":
                offset_ticks = int(chunk.get("offset", 0))
                dur_ticks = int(chunk.get("duration", 0))
                wtext = str(chunk.get("text", "")).strip()
                if wtext:
                    words.append({
                        "text": wtext,
                        "offset_sec": offset_ticks / 10_000_000.0,
                        "duration_sec": max(dur_ticks / 10_000_000.0, 0.08),
                    })
    return words


def _clean_word(w: str) -> str:
    return re.sub(r"[^\wáéíóúüñÁÉÍÓÚÜÑ]", "", w).lower()


def _chunk_words_into_subtitles(
    words: list[dict[str, Any]],
    beat_start_sec: float,
    beat_duration_sec: float,
    beat_highlights: list[str],
    max_words_per_chunk: int = 4,
) -> list[dict[str, Any]]:
    if not words:
        return []
    hl_set = {_clean_word(h) for h in beat_highlights if h.strip()}
    chunks: list[dict[str, Any]] = []
    i = 0
    while i < len(words):
        group = words[i : i + max_words_per_chunk]
        start_rel = float(group[0]["offset_sec"])
        if i + max_words_per_chunk < len(words):
            next_start = float(words[i + max_words_per_chunk]["offset_sec"])
            end_rel = max(next_start, start_rel + float(group[-1]["duration_sec"]))
        else:
            last = group[-1]
            end_rel = max(beat_duration_sec, float(last["offset_sec"]) + float(last["duration_sec"]))

        dur_sec = max(end_rel - start_rel, 0.12)
        chunk_words = [str(w["text"]) for w in group]
        matched_hl = [w for w in chunk_words if _clean_word(w) in hl_set]
        if not matched_hl and len(chunk_words) > 0:
            # Destacar la palabra más larga si no hubo coincidencia explícita
            longest = max(chunk_words, key=lambda x: len(_clean_word(x)))
            if len(_clean_word(longest)) >= 5:
                matched_hl = [longest]

        word_timings = []
        for j, w in enumerate(group):
            w_start = beat_start_sec + float(w["offset_sec"])
            if j + 1 < len(group):
                w_end = beat_start_sec + float(group[j + 1]["offset_sec"])
            else:
                w_end = beat_start_sec + end_rel
            word_timings.append({
                "text": str(w["text"]),
                "start_sec": round(w_start, 4),
                "end_sec": round(max(w_end, w_start + 0.06), 4),
            })

        chunks.append({
            "text": " ".join(chunk_words),
            "start_us": int(round((beat_start_sec + start_rel) * 1_000_000)),
            "duration_us": int(round(dur_sec * 1_000_000)),
            "highlight_words": matched_hl,
            "words": word_timings,
        })
        i += max_words_per_chunk
    return chunks


def generate_voiceover_for_beats(
    beats: list[dict[str, Any]],
    out_dir: Path,
    voice: str = DEFAULT_VOICE,
    rate: str = DEFAULT_RATE,
    pitch: str = DEFAULT_PITCH,
    pause_sec: float = 0.06,
) -> dict[str, Any]:
    out_dir = Path(out_dir).resolve()
    beats_audio_dir = out_dir / "voice_beats"
    beats_audio_dir.mkdir(parents=True, exist_ok=True)
    ffmpeg = _find_bin("ffmpeg")

    silence_path = beats_audio_dir / "_silence.mp3"
    if pause_sec > 0.0:
        subprocess.run(
            [
                ffmpeg, "-y",
                "-f", "lavfi",
                "-i", "anullsrc=r=24000:cl=mono",
                "-t", f"{pause_sec:.3f}",
                "-c:a", "libmp3lame",
                "-b:a", "128k",
                str(silence_path),
            ],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )

    concat_entries: list[str] = []
    beat_timings: list[dict[str, Any]] = []
    all_subtitles: list[dict[str, Any]] = []
    cursor_sec = 0.0

    for idx, beat in enumerate(beats):
        beat_id = str(beat.get("id", f"beat_{idx + 1:02d}"))
        text = str(beat.get("voice_text", "")).strip()
        if not text:
            raise ValueError(f"Beat '{beat_id}' no tiene 'voice_text'.")

        beat_mp3 = beats_audio_dir / f"{idx + 1:02d}_{beat_id}.mp3"
        words = asyncio.run(_synth_beat_async(text, beat_mp3, voice, rate, pitch))
        dur_sec = probe_audio_duration(beat_mp3)

        beat_start = cursor_sec
        beat_end = beat_start + dur_sec
        hl = list(beat.get("highlight_words", []))
        subs = _chunk_words_into_subtitles(words, beat_start, dur_sec, hl)
        all_subtitles.extend(subs)

        beat_timings.append({
            "id": beat_id,
            "voice_text": text,
            "audio_file": str(beat_mp3),
            "start_sec": round(beat_start, 4),
            "end_sec": round(beat_end, 4),
            "duration_sec": round(dur_sec, 4),
            "words": words,
        })

        concat_entries.append(f"file '{beat_mp3.as_posix()}'")
        cursor_sec = beat_end
        if pause_sec > 0.0 and idx < len(beats) - 1:
            concat_entries.append(f"file '{silence_path.as_posix()}'")
            cursor_sec += probe_audio_duration(silence_path)

    concat_txt = beats_audio_dir / "concat_voice.txt"
    concat_txt.write_text("\n".join(concat_entries) + "\n", encoding="utf-8")
    master_mp3 = out_dir / "voiceover.mp3"
    subprocess.run(
        [
            ffmpeg, "-y",
            "-f", "concat",
            "-safe", "0",
            "-i", str(concat_txt),
            "-c:a", "libmp3lame",
            "-b:a", "192k",
            str(master_mp3),
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    total_dur = probe_audio_duration(master_mp3)

    timing_data = {
        "voice": voice,
        "rate": rate,
        "pitch": pitch,
        "voiceover_path": str(master_mp3),
        "total_duration_sec": round(total_dur, 4),
        "beats": beat_timings,
        "subtitles": all_subtitles,
    }
    timing_path = out_dir / "voice_timing.json"
    timing_path.write_text(json.dumps(timing_data, indent=2, ensure_ascii=False), encoding="utf-8")
    return timing_data


def main() -> int:
    parser = argparse.ArgumentParser(description="Generador de voz neuronal + timestamps para Shorts")
    parser.add_argument("--brief", required=True, help="Ruta a brief JSON con lista 'beats'")
    parser.add_argument("--out", required=True, help="Directorio de salida")
    parser.add_argument("--voice", default=DEFAULT_VOICE)
    parser.add_argument("--rate", default=DEFAULT_RATE)
    parser.add_argument("--pitch", default=DEFAULT_PITCH)
    args = parser.parse_args()

    brief = json.loads(Path(args.brief).read_text(encoding="utf-8"))
    res = generate_voiceover_for_beats(
        brief.get("beats", []),
        Path(args.out),
        voice=args.voice,
        rate=args.rate,
        pitch=args.pitch,
    )
    print(f"[generate_voice] OK -> {res['voiceover_path']} ({res['total_duration_sec']}s, {len(res['subtitles'])} subtítulos)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
