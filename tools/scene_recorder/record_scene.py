#!/usr/bin/env python3
"""Orquestador CLI de grabación automática de escenas en Godot 4 + ffmpeg.

Ejecuta un plan JSON en Godot Movie Maker (--write-movie), corta cada toma
en clips individuales .mp4 listos para edición/Shorts, genera un preview_reel.mp4,
extrae miniaturas .png para verificación visual y escribe manifest.json.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
PRESETS_DIR = Path(__file__).resolve().parent / "presets"
RUNNER_SCENE = "res://tools/scene_recorder/recorder_runner.tscn"

ASPECT_CONFIG = {
    "9:16": {
        "win_w": 540,
        "win_h": 960,
        "out_w": 1080,
        "out_h": 1920,
        "default_render_scale": 2.0,
    },
    "16:9": {
        "win_w": 1280,
        "win_h": 720,
        "out_w": 1920,
        "out_h": 1080,
        "default_render_scale": 1.5,
    },
}


def find_godot(explicit: str | None) -> str:
    if explicit and Path(explicit).is_file():
        return str(Path(explicit))
    candidates = [
        shutil.which("godot"),
        shutil.which("godot4"),
        r"C:\Users\degkp\Desktop\Godot.exe",
        r"C:\Godot\Godot.exe",
    ]
    for cand in candidates:
        if cand and Path(cand).is_file():
            return str(Path(cand))
    raise FileNotFoundError(
        "No se encontró el ejecutable de Godot. Usa --godot <ruta_a_Godot.exe>."
    )


def find_ffmpeg() -> str:
    ff = shutil.which("ffmpeg")
    if not ff:
        raise FileNotFoundError("No se encontró ffmpeg en el PATH.")
    return ff


def resolve_plan(plan_arg: str | None, preset_arg: str | None) -> tuple[dict, str]:
    if plan_arg:
        plan_path = Path(plan_arg).resolve()
        if not plan_path.is_file():
            raise FileNotFoundError(f"Plan no encontrado: {plan_path}")
        return json.loads(plan_path.read_text(encoding="utf-8")), plan_path.stem

    if preset_arg:
        preset_name = preset_arg.removesuffix(".json")
        preset_path = PRESETS_DIR / f"{preset_name}.json"
        if not preset_path.is_file():
            avail = [p.stem for p in PRESETS_DIR.glob("*.json")]
            raise FileNotFoundError(
                f"Preset '{preset_name}' no encontrado. Disponibles: {avail}"
            )
        return json.loads(preset_path.read_text(encoding="utf-8")), preset_name

    raise ValueError("Debes indicar --plan <ruta.json> o --preset <nombre>.")


def run_cmd(cmd: list[str], cwd: Path | None = None, timeout: int = 240, log_path: Path | None = None) -> None:
    print(f"[record_scene] $ {' '.join(cmd)}", flush=True)
    proc = subprocess.run(cmd, cwd=str(cwd) if cwd else None, timeout=timeout)
    if proc.returncode != 0:
        if log_path and log_path.is_file():
            tail = log_path.read_text(encoding="utf-8", errors="replace").splitlines()[-40:]
            print("[record_scene] --- godot.log (últimas 40 líneas) ---", flush=True)
            print("\n".join(tail), flush=True)
        raise RuntimeError(f"Comando falló con código {proc.returncode}: {cmd[0]}")


def run_godot_with_eos_guard(
    cmd: list[str],
    cwd: Path,
    timeline_path: Path,
    raw_avi_path: Path,
    log_path: Path,
    timeout: int = 240,
) -> None:
    print(f"[record_scene] $ {' '.join(cmd)}", flush=True)
    proc = subprocess.Popen(cmd, cwd=str(cwd))
    start_t = time.monotonic()
    timeline_ready_at: float | None = None

    while True:
        rc = proc.poll()
        if rc is not None:
            if rc != 0:
                if log_path.is_file():
                    tail = log_path.read_text(encoding="utf-8", errors="replace").splitlines()[-40:]
                    print("[record_scene] --- godot.log (últimas 40 líneas) ---", flush=True)
                    print("\n".join(tail), flush=True)
                raise RuntimeError(f"Godot falló con código {rc}")
            return

        now = time.monotonic()
        if now - start_t > timeout:
            proc.kill()
            raise TimeoutError(f"Godot excedió timeout de {timeout}s")

        if timeline_path.is_file() and raw_avi_path.is_file() and raw_avi_path.stat().st_size > 0:
            if timeline_ready_at is None:
                timeline_ready_at = now
            elif now - timeline_ready_at >= 3.5:
                print(
                    "[record_scene] Timeline listo; cerrando proceso Godot (workaround EOS shutdown)...",
                    flush=True,
                )
                proc.terminate()
                try:
                    proc.wait(timeout=3.0)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait(timeout=3.0)
                return

        time.sleep(0.5)


def main() -> int:
    parser = argparse.ArgumentParser(description="Grabador automático de escenas Proyecto Limbo")
    parser.add_argument("--plan", help="Ruta a un archivo JSON de plan de grabación")
    parser.add_argument("--preset", help="Nombre de preset en tools/scene_recorder/presets/")
    parser.add_argument("--aspect", choices=["9:16", "16:9"], help="Sobrescribe relación de aspecto")
    parser.add_argument("--fps", type=int, help="Sobrescribe FPS del video")
    parser.add_argument("--out", help="Directorio de salida personalizado")
    parser.add_argument("--godot", help="Ruta explícita a Godot.exe")
    parser.add_argument("--keep-raw", action="store_true", help="Conservar raw.avi sin borrarlo")
    args = parser.parse_args()

    godot_bin = find_godot(args.godot)
    ffmpeg_bin = find_ffmpeg()
    plan, plan_slug = resolve_plan(args.plan, args.preset)

    aspect = args.aspect or plan.get("aspect", "9:16")
    if aspect not in ASPECT_CONFIG:
        raise ValueError(f"Aspecto no soportado: {aspect}")
    cfg = ASPECT_CONFIG[aspect]

    fps = int(args.fps or plan.get("fps", 60))
    plan["fps"] = fps
    plan["aspect"] = aspect
    plan.setdefault("render_scale", cfg["default_render_scale"])

    timestamp = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    out_dir = Path(args.out).resolve() if args.out else (REPO_ROOT / "recordings" / f"{timestamp}_{plan_slug}")
    thumbs_dir = out_dir / "thumbs"
    out_dir.mkdir(parents=True, exist_ok=True)
    thumbs_dir.mkdir(parents=True, exist_ok=True)

    resolved_plan_path = out_dir / "resolved_plan.json"
    timeline_path = out_dir / "timeline.json"
    raw_avi_path = out_dir / "raw.avi"
    godot_log_path = out_dir / "godot.log"
    resolved_plan_path.write_text(json.dumps(plan, indent=2, ensure_ascii=False), encoding="utf-8")

    warmup_frames = int(plan.get("warmup_frames", 20))
    takes_cfg = plan.get("takes", [])
    max_frames = warmup_frames + sum(
        int((float(t.get("settle_seconds", 0.45)) + float(t.get("duration", 3.0))) * fps)
        for t in takes_cfg
    ) + 120

    # Ejecutar Godot Movie Maker
    godot_cmd = [
        godot_bin,
        "--path", str(REPO_ROOT),
        "--windowed",
        "--resolution", f"{cfg['win_w']}x{cfg['win_h']}",
        "--fixed-fps", str(fps),
        "--quit-after", str(max_frames),
        "--log-file", str(godot_log_path),
        "--disable-vsync",
        "--write-movie", str(raw_avi_path),
        RUNNER_SCENE,
        "--",
        "--plan", str(resolved_plan_path),
        "--timeline", str(timeline_path),
    ]
    run_godot_with_eos_guard(
        godot_cmd,
        cwd=REPO_ROOT,
        timeline_path=timeline_path,
        raw_avi_path=raw_avi_path,
        log_path=godot_log_path,
        timeout=240,
    )

    if not raw_avi_path.is_file() or raw_avi_path.stat().st_size == 0:
        raise RuntimeError(f"Godot no generó el archivo de captura: {raw_avi_path}")
    if not timeline_path.is_file():
        if godot_log_path.is_file():
            tail = godot_log_path.read_text(encoding="utf-8", errors="replace").splitlines()[-40:]
            print("[record_scene] --- godot.log (últimas 40 líneas) ---", flush=True)
            print("\n".join(tail), flush=True)
        raise RuntimeError(f"Godot no generó timeline.json: {timeline_path}")

    timeline = json.loads(timeline_path.read_text(encoding="utf-8"))
    takes = timeline.get("takes", [])
    if not takes:
        raise RuntimeError("timeline.json no contiene tomas grabadas.")

    if aspect == "9:16":
        crop_expr = "crop='min(iw,ih*9/16)':'min(ih,iw*16/9)'"
    else:
        crop_expr = "crop='min(iw,ih*16/9)':'min(ih,iw*9/16)'"
    scale_vf = f"{crop_expr},scale={cfg['out_w']}:{cfg['out_h']}:flags=lanczos"
    clip_records = []
    concat_lines = []

    for idx, take in enumerate(takes, start=1):
        take_id = take["id"]
        start_f = int(take["start_frame"])
        end_f = int(take["end_frame"])
        clip_name = f"clip_{idx:02d}_{take_id}.mp4"
        clip_path = out_dir / clip_name
        thumb_path = thumbs_dir / f"clip_{idx:02d}_{take_id}.png"

        vf = f"trim=start_frame={start_f}:end_frame={end_f},setpts=PTS-STARTPTS,{scale_vf}"
        ffmpeg_clip_cmd = [
            ffmpeg_bin, "-y",
            "-i", str(raw_avi_path),
            "-vf", vf,
            "-r", str(fps),
            "-c:v", "libx264",
            "-pix_fmt", "yuv420p",
            "-crf", "18",
            "-preset", "fast",
            "-movflags", "+faststart",
            "-an",
            str(clip_path),
        ]
        run_cmd(ffmpeg_clip_cmd)

        # Extraer miniatura del punto medio del clip para verificación visual
        dur = max(float(take.get("duration", 1.0)), 0.2)
        mid_t = dur * 0.45
        ffmpeg_thumb_cmd = [
            ffmpeg_bin, "-y",
            "-ss", f"{mid_t:.3f}",
            "-i", str(clip_path),
            "-frames:v", "1",
            str(thumb_path),
        ]
        run_cmd(ffmpeg_thumb_cmd)

        concat_lines.append(f"file '{clip_path.as_posix()}'")
        clip_records.append({
            "index": idx,
            "id": take_id,
            "description": take.get("description", ""),
            "clip": str(clip_path),
            "thumbnail": str(thumb_path),
            "start_frame": start_f,
            "end_frame": end_f,
            "duration": round(dur, 3),
        })

    concat_list_path = out_dir / "concat.txt"
    concat_list_path.write_text("\n".join(concat_lines) + "\n", encoding="utf-8")
    reel_path = out_dir / "preview_reel.mp4"
    ffmpeg_reel_cmd = [
        ffmpeg_bin, "-y",
        "-f", "concat",
        "-safe", "0",
        "-i", str(concat_list_path),
        "-c", "copy",
        "-movflags", "+faststart",
        str(reel_path),
    ]
    run_cmd(ffmpeg_reel_cmd)
    concat_list_path.unlink(missing_ok=True)

    manifest = {
        "plan": plan.get("name", plan_slug),
        "description": plan.get("description", ""),
        "scene": plan.get("scene", ""),
        "aspect": aspect,
        "resolution": f"{cfg['out_w']}x{cfg['out_h']}",
        "fps": fps,
        "hide_ui": bool(plan.get("hide_ui", True)),
        "preview_reel": str(reel_path),
        "clips": clip_records,
    }
    manifest_path = out_dir / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")

    if not args.keep_raw and raw_avi_path.is_file():
        raw_avi_path.unlink()

    print("\n[record_scene] Grabación completada:")
    print(f"  Directorio : {out_dir}")
    print(f"  Reel       : {reel_path}")
    print(f"  Manifest   : {manifest_path}")
    for c in clip_records:
        print(f"  - {Path(c['clip']).name} ({c['duration']}s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
