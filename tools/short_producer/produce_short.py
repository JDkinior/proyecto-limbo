#!/usr/bin/env python3
"""Orquestador completo de producción de Shorts para Proyecto Limbo.

Une las 3 etapas en un solo flujo:
1. Voz en off neuronal + timestamps palabra por palabra (edge-tts).
2. Grabación automática en Godot 4 sincronizada a la duración de cada beat.
3. Montaje completo en Concat (`concat.exe --mcp`) (clips, transiciones, voz, SFX,
   música, top hook y subtítulos Kinior) + render de storyboard_qa.png y MP4 opcional.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO_ROOT / "tools" / "short_producer"))
sys.path.insert(0, str(REPO_ROOT / "tools" / "concat_mcp"))

import generate_voice as gv  # noqa: E402
from client import assemble_concat_project  # noqa: E402

RECORD_SCENE_PY = REPO_ROOT / "tools" / "scene_recorder" / "record_scene.py"


def build_recording_plan(brief: dict[str, Any], voice_timing: dict[str, Any]) -> dict[str, Any]:
    beats = brief.get("beats", [])
    beat_timings = {b["id"]: b for b in voice_timing.get("beats", [])}
    aspect = str(brief.get("aspect", "9:16"))
    fps = int(brief.get("fps", 60))
    pad_sec = float(brief.get("clip_pad_sec", 0.45))

    takes: list[dict[str, Any]] = []
    for idx, beat in enumerate(beats):
        if beat.get("external_clip"):
            continue
        beat_id = str(beat.get("id", f"beat_{idx + 1:02d}"))
        vt = beat_timings.get(beat_id, {})
        voice_dur = float(vt.get("duration_sec", 2.5))
        take_dur = round(max(voice_dur + pad_sec, float(beat.get("min_duration", 1.8))), 3)

        cam = dict(beat.get("camera", {}))
        if aspect == "9:16":
            cam.setdefault("v_offset", -0.22)
        cam.setdefault("auto_frame_vertical", True)
        cam.setdefault("safe_zone_guard", True)
        cam.setdefault("camera_collision", True)

        take: dict[str, Any] = {
            "id": beat_id,
            "description": str(beat.get("description", beat.get("voice_text", ""))),
            "character": str(beat.get("character", "vivo")),
            "realm_view": str(beat.get("realm_view", "auto")),
            "settle_seconds": float(beat.get("settle_seconds", 0.45)),
            "duration": take_dur,
            "move_reference_yaw_deg": float(beat.get("move_reference_yaw_deg", 0.0)),
            "camera": cam,
            "actions": list(beat.get("actions", [])),
        }
        if "reset_position" in beat and beat["reset_position"] is not None:
            take["reset_position"] = beat["reset_position"]
        takes.append(take)

    return {
        "name": str(brief.get("slug", "short_prod")),
        "description": str(brief.get("description", "")),
        "scene": str(brief.get("scene", "res://scenes/levels/Nivel 1 _ El Despertar Separado.tscn")),
        "aspect": aspect,
        "fps": fps,
        "hide_ui": bool(brief.get("hide_ui", True)),
        "skip_intro": bool(brief.get("skip_intro", True)),
        "render_scale": float(brief.get("render_scale", 2.0 if aspect == "9:16" else 1.5)),
        "warmup_frames": int(brief.get("warmup_frames", 24)),
        "takes": takes,
    }


def _prepare_external_clip(
    beat: dict[str, Any],
    beat_id: str,
    duration_sec: float,
    out_dir: Path,
    aspect: str,
    fps: int,
) -> dict[str, Any]:
    src = Path(str(beat["external_clip"]))
    if not src.is_absolute():
        src = (REPO_ROOT / src).resolve()
    if not src.is_file():
        raise FileNotFoundError(f"external_clip no encontrado para '{beat_id}': {src}")

    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise FileNotFoundError("No se encontró ffmpeg en el PATH.")

    start_sec = float(beat.get("source_start_sec", 0.0))
    crop_top = int(beat.get("external_crop_top_px", 0))
    crop_bottom = int(beat.get("external_crop_bottom_px", 0))
    out_path = out_dir / f"ext_{beat_id}.mp4"
    out_dir.mkdir(parents=True, exist_ok=True)

    filters: list[str] = []
    if crop_top > 0 or crop_bottom > 0:
        filters.append(f"crop=iw:ih-{crop_top + crop_bottom}:0:{crop_top}")
    if aspect == "9:16":
        filters.append("crop='min(iw,ih*9/16)':'min(ih,iw*16/9)'")
        filters.append("scale=1080:1920:flags=lanczos")
    else:
        filters.append("crop='min(iw,ih*16/9)':'min(ih,iw*9/16)'")
        filters.append("scale=1920:1080:flags=lanczos")

    cmd = [
        ffmpeg, "-y",
        "-ss", f"{start_sec:.3f}",
        "-i", str(src),
        "-t", f"{duration_sec:.3f}",
        "-vf", ",".join(filters),
        "-r", str(fps),
        "-c:v", "libx264",
        "-pix_fmt", "yuv420p",
        "-crf", "18",
        "-preset", "fast",
        "-movflags", "+faststart",
        "-an",
        str(out_path),
    ]
    proc = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
    if proc.returncode != 0:
        raise RuntimeError(f"ffmpeg falló preparando external_clip '{beat_id}': {proc.stderr[-400:]}")

    return {
        "id": beat_id,
        "description": str(beat.get("description", beat.get("voice_text", ""))),
        "clip": str(out_path),
        "duration": round(duration_sec, 3),
    }


def assemble_capcut_project(
    brief: dict[str, Any],
    voice_timing: dict[str, Any],
    manifest: dict[str, Any],
    prod_dir: Path,
) -> dict[str, Any]:
    project_name = str(brief.get("project_name", brief.get("slug", "Kinior_Auto_Short")))
    overwrite = bool(brief.get("overwrite_capcut", True))
    aspect = str(brief.get("aspect", "9:16"))
    width, height = (1080, 1920) if aspect == "9:16" else (1920, 1080)
    fps = float(brief.get("fps", 60))

    existing = capcut_srv.list_projects()
    if project_name in existing:
        if overwrite:
            capcut_srv.delete_project(project_name)
        else:
            raise FileExistsError(f"El proyecto CapCut '{project_name}' ya existe.")

    create_msg = capcut_srv.create_project(project_name, width=width, height=height, fps=fps)
    print(f"[produce_short] CapCut create_project -> {create_msg}", flush=True)

    clips_by_id = {c["id"]: c for c in manifest.get("clips", [])}
    voice_beats = voice_timing.get("beats", [])
    total_voice_dur = float(voice_timing.get("total_duration_sec", 10.0))
    brief_beats = brief.get("beats", [])

    operations: list[dict[str, Any]] = []
    sample_timestamps: list[float] = []

    # 1. Clips de video sincronizados a cada beat
    for idx, beat in enumerate(brief_beats):
        beat_id = str(beat.get("id", f"beat_{idx + 1:02d}"))
        vt = voice_beats[idx] if idx < len(voice_beats) else {}
        clip_info = clips_by_id.get(beat_id)
        if not clip_info:
            raise KeyError(f"No se encontró clip grabado para beat '{beat_id}' en manifest.json")

        beat_start = float(vt.get("start_sec", 0.0))
        if idx < len(voice_beats) - 1:
            next_start = float(voice_beats[idx + 1].get("start_sec", beat_start + float(vt.get("duration_sec", 2.0))))
            seg_dur = max(next_start - beat_start, 0.25)
        else:
            seg_dur = max(total_voice_dur - beat_start, 0.25)

        file_dur = float(clip_info.get("duration", seg_dur))
        use_dur = min(seg_dur, file_dur)

        operations.append({
            "op": "add_video_clip",
            "params": {
                "file_path": clip_info["clip"],
                "source_start_sec": 0.0,
                "duration_sec": round(use_dur, 4),
                "timeline_start_sec": round(beat_start, 4),
                "scale": 1.0,
                "width": width,
                "height": height,
                "volume": 0.0,
                "file_duration_sec": round(file_dur, 4),
            },
        })
        sample_timestamps.append(round(beat_start + min(0.35, use_dur * 0.25), 3))
        sample_timestamps.append(round(beat_start + use_dur * 0.55, 3))

    # 2. Transiciones entre clips (si el beat define 'transition')
    for idx, beat in enumerate(brief_beats[:-1]):
        tr_name = beat.get("transition")
        if tr_name and tr_name in capcut_srv.TRANSITION_TEMPLATES:
            operations.append({
                "op": "add_transition",
                "params": {
                    "segment_index": idx,
                    "transition_name": str(tr_name),
                    "duration_sec": float(beat.get("transition_duration", 0.15)),
                },
            })

    # 3. Voz en off maestra (Track 0)
    operations.append({
        "op": "add_audio_clip",
        "params": {
            "file_path": voice_timing["voiceover_path"],
            "source_start_sec": 0.0,
            "duration_sec": round(total_voice_dur, 4),
            "timeline_start_sec": 0.0,
            "volume": 1.0,
            "file_duration_sec": round(total_voice_dur, 4),
            "track_slot": 0,
        },
    })

    # 4. SFX por beat (Track 1)
    for idx, beat in enumerate(brief_beats):
        sfx_name = str(beat.get("sfx", "")).strip().lower()
        if not sfx_name:
            continue
        sfx_path = capcut_srv.LOCAL_SFX_LIBRARY.get(sfx_name)
        if sfx_path and Path(sfx_path).is_file():
            vt = voice_beats[idx] if idx < len(voice_beats) else {}
            sfx_t = float(vt.get("start_sec", 0.0)) + float(beat.get("sfx_offset_sec", 0.0))
            operations.append({
                "op": "add_sfx_from_library",
                "params": {
                    "sfx_name": sfx_name,
                    "timeline_start_sec": round(max(sfx_t, 0.0), 3),
                    "duration_sec": float(beat.get("sfx_duration_sec", 0.55)),
                    "volume": float(beat.get("sfx_volume", 0.55)),
                    "track_slot": 1,
                },
            })

    # 5. Música de fondo opcional (Track 2)
    music_path = str(brief.get("music_path", "")).strip()
    if music_path and Path(music_path).is_file():
        operations.append({
            "op": "add_background_music",
            "params": {
                "file_path": music_path,
                "timeline_start_sec": 0.0,
                "duration_sec": round(total_voice_dur, 4),
                "volume": float(brief.get("music_volume", 0.16)),
                "fade_in_sec": 0.4,
                "fade_out_sec": 1.0,
                "track_slot": 2,
            },
        })

    # 6. Top Hook Kinior (primeros ~3.5s)
    top_hook = brief.get("top_hook")
    if isinstance(top_hook, dict) and top_hook.get("line1"):
        hook_dur = min(float(top_hook.get("duration_sec", 3.5)), total_voice_dur)
        operations.append({
            "op": "add_kinior_top_hook",
            "params": {
                "line1": str(top_hook["line1"]),
                "line2": str(top_hook.get("line2", "")),
                "target_start_us": 0,
                "target_duration_us": int(round(hook_dur * 1_000_000)),
                "accent_color": str(top_hook.get("accent_color", "red")),
            },
        })

    # 7. Subtítulos Kinior sincronizados palabra por palabra
    for sub in voice_timing.get("subtitles", []):
        operations.append({
            "op": "add_kinior_subtitle",
            "params": {
                "text": sub["text"],
                "target_start_us": int(sub["start_us"]),
                "target_duration_us": int(sub["duration_us"]),
                "highlight_words": sub.get("highlight_words", []),
                "highlight_color": str(brief.get("subtitle_highlight_color", "yellow")),
                "transform_y": float(brief.get("subtitle_transform_y", -0.56)),
            },
        })

    res = capcut_srv.apply_edit_plan(project_name=project_name, operations=operations, dry_run=False)
    if not res.get("ok"):
        raise RuntimeError(f"apply_edit_plan falló: {res}")

    storyboard_path = prod_dir / "storyboard_qa.png"
    uniq_ts = sorted({t for t in sample_timestamps if 0.0 <= t < total_voice_dur})[:8]
    if not uniq_ts:
        uniq_ts = [0.2]
    capcut_srv.render_project_storyboard(
        project_name=project_name,
        timestamps_sec=uniq_ts,
        output_path=str(storyboard_path),
        cols=4,
    )

    return {
        "project_name": project_name,
        "applied_operations": res.get("applied", 0),
        "validation": res.get("validation", {}),
        "storyboard": str(storyboard_path),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Productor completo de Shorts Proyecto Limbo")
    parser.add_argument("--brief", required=True, help="Ruta al brief JSON de producción")
    parser.add_argument("--out", help="Directorio de salida personalizado")
    parser.add_argument("--skip-record", action="store_true", help="Reutilizar clips ya grabados en --out/clips")
    parser.add_argument("--export", action="store_true", help="Exportar también el MP4 final desde Concat")
    parser.add_argument("--voice", help="Sobrescribe voz edge-tts (ej. es-MX-JorgeNeural)")
    parser.add_argument("--rate", help="Sobrescribe velocidad de voz (ej. +8%%)")
    args = parser.parse_args()

    brief_path = Path(args.brief).resolve()
    brief = json.loads(brief_path.read_text(encoding="utf-8"))
    slug = str(brief.get("slug", brief_path.stem))

    timestamp = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    prod_dir = Path(args.out).resolve() if args.out else (REPO_ROOT / "productions" / f"{timestamp}_{slug}")
    clips_dir = prod_dir / "clips"
    prod_dir.mkdir(parents=True, exist_ok=True)

    voice = args.voice or str(brief.get("voice", gv.DEFAULT_VOICE))
    rate = args.rate or str(brief.get("rate", gv.DEFAULT_RATE))
    pitch = str(brief.get("pitch", gv.DEFAULT_PITCH))

    print(f"[produce_short] 1/3 Generando voz ({voice}, {rate})...", flush=True)
    voice_timing = gv.generate_voiceover_for_beats(
        brief.get("beats", []),
        prod_dir,
        voice=voice,
        rate=rate,
        pitch=pitch,
        pause_sec=float(brief.get("pause_between_beats_sec", 0.06)),
    )

    manifest_path = clips_dir / "manifest.json"
    rec_plan = build_recording_plan(brief, voice_timing)
    if rec_plan["takes"]:
        if not (args.skip_record and manifest_path.is_file()):
            print("[produce_short] 2/3 Grabando escenas en Godot Movie Maker...", flush=True)
            rec_plan_path = prod_dir / "recording_plan.json"
            rec_plan_path.write_text(json.dumps(rec_plan, indent=2, ensure_ascii=False), encoding="utf-8")

            rec_cmd = [
                sys.executable,
                str(RECORD_SCENE_PY),
                "--plan", str(rec_plan_path),
                "--out", str(clips_dir),
            ]
            proc = subprocess.run(rec_cmd, cwd=str(REPO_ROOT))
            if proc.returncode != 0:
                raise RuntimeError(f"record_scene.py falló con código {proc.returncode}")
        else:
            print("[produce_short] 2/3 Reutilizando clips existentes (--skip-record).", flush=True)
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    else:
        clips_dir.mkdir(parents=True, exist_ok=True)
        manifest = {"clips": []}

    # Preparar clips externos (ej. Google Drive) y fusionarlos en manifest['clips']
    aspect = str(brief.get("aspect", "9:16"))
    fps = int(brief.get("fps", 60))
    pad_sec = float(brief.get("clip_pad_sec", 0.45))
    beat_timings = {b["id"]: b for b in voice_timing.get("beats", [])}
    for idx, beat in enumerate(brief.get("beats", [])):
        if not beat.get("external_clip"):
            continue
        beat_id = str(beat.get("id", f"beat_{idx + 1:02d}"))
        vt = beat_timings.get(beat_id, {})
        ext_dur = max(float(vt.get("duration_sec", 2.5)) + pad_sec, float(beat.get("min_duration", 1.8)))
        ext_rec = _prepare_external_clip(beat, beat_id, ext_dur, clips_dir, aspect, fps)
        manifest["clips"] = [c for c in manifest.get("clips", []) if c.get("id") != beat_id]
        manifest["clips"].append(ext_rec)
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")

    print("[produce_short] 3/3 Ensamblando proyecto en Concat...", flush=True)
    concat_info = assemble_concat_project(brief, voice_timing, manifest, prod_dir, export_mp4=args.export)

    summary = {
        "brief": str(brief_path),
        "production_dir": str(prod_dir),
        "voiceover": voice_timing["voiceover_path"],
        "total_duration_sec": voice_timing["total_duration_sec"],
        "clips_manifest": str(manifest_path),
        "concat": concat_info,
    }
    summary_path = prod_dir / "production_summary.json"
    summary_path.write_text(json.dumps(summary, indent=2, ensure_ascii=False), encoding="utf-8")

    print("\n[produce_short] Producción completada:", flush=True)
    print(f"  Concat Project : {concat_info['project_path']}", flush=True)
    print(f"  Duración       : {voice_timing['total_duration_sec']}s", flush=True)
    print(f"  Storyboard QA  : {concat_info['storyboard']}", flush=True)
    if concat_info.get("exported_mp4"):
        print(f"  MP4 Exportado  : {concat_info['exported_mp4']}", flush=True)
    print(f"  Resumen        : {summary_path}", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
