"""Cliente MCP y ensamblador de proyectos Kinior Labs para Concat v0.2.13+."""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import time
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

import kinior_gfx as kg

CONCAT_EXE = Path(r"C:\Program Files\Concat\concat.exe")

WINDOWS_USER_FONTS_DIR = Path(os.path.expandvars(r"%LOCALAPPDATA%\Microsoft\Windows\Fonts"))

KINIOR_FONTS: dict[str, str] = {
    "Burbank Big Condensed": str((WINDOWS_USER_FONTS_DIR / "Burbank Big Condensed Black.otf")).replace("\\", "/"),
    "Edo SZ": str((WINDOWS_USER_FONTS_DIR / "edosz.ttf")).replace("\\", "/"),
    "Nunito": str((WINDOWS_USER_FONTS_DIR / "Nunito-Black.ttf")).replace("\\", "/"),
    "Titan One": str((WINDOWS_USER_FONTS_DIR / "TitanOne-Regular.ttf")).replace("\\", "/"),
    "Luckiest Guy": str((WINDOWS_USER_FONTS_DIR / "LuckiestGuy.ttf")).replace("\\", "/"),
    "Montserrat": str(kg.FONT_MONTSERRAT_BLACK).replace("\\", "/"),
}

KINIOR_COLORS: dict[str, str] = {
    "red": "#FF4646",
    "orange_red": "#FF5A26",
    "cyan": "#36BBFF",
    "yellow": "#FFD946",
    "green": "#88FF59",
    "purple": "#C559FF",
    "orange": "#FF6E46",
    "white": "#FFFFFF",
}

LOCAL_SFX_LIBRARY: dict[str, str] = {
    "woosh": "C:/Users/degkp/Downloads/woosh-sfx.mp3",
    "swish": "C:/Users/degkp/Downloads/swish-woosh.mp3",
    "pop": "C:/Users/degkp/Downloads/pop-1-angry-birds.mp3",
    "alarm": "C:/Users/degkp/Downloads/danger-alarm-sound-effect-meme.mp3",
    "tada": "C:/Users/degkp/Downloads/tada_1.mp3",
    "bone_crack": "C:/Users/degkp/Downloads/bone-crack-meme.mp3",
    "mario_die": "C:/Users/degkp/Downloads/mario-die-sound_ETBOqrX.mp3",
    "cartoon_run": "C:/Users/degkp/Downloads/cartoon-running-sound-effect-online-audio-converter.mp3",
    "ufo": "C:/Users/degkp/Downloads/ufoflying.mp3",
    "rizz": "C:/Users/degkp/Downloads/romance-rizz.mp3",
    "eh_eh": "C:/Users/degkp/Downloads/Audio/Efectos de Sonido/eh-eh-eh.mp3",
}

TRANSITION_MAP: dict[str, tuple[str, float]] = {
    "Zoom recto": ("concat.zoom-transition", 0.16),
    "Cambio con zoom": ("concat.zoom-blur-transition", 0.18),
    "Sacudida y cambio": ("concat.whip-pan", 0.16),
    "Deslizamiento con zoom": ("concat.slide", 0.18),
    "Alejamiento con velocidad": ("concat.zoom-blur-transition", 0.18),
    "Woosh": ("concat.whip-pan", 0.15),
    "Flash": ("concat.flash-transition", 0.14),
    "Glitch": ("concat.glitch-transition", 0.16),
    "Derecha": ("concat.push", 0.16),
    "Izquierda": ("concat.push", 0.16),
}


def _norm_path(p: str | Path) -> str:
    return str(Path(p).resolve()).replace("\\", "/")


class ConcatMCPClient:
    """Context manager que habla MCP (NDJSON stdio) con `concat.exe --mcp`."""

    def __init__(self, exe_path: Path = CONCAT_EXE, mode: str = "headless") -> None:
        self.exe_path = exe_path
        self.mode = mode
        self._proc: subprocess.Popen[str] | None = None
        self._req_id = 0

    def __enter__(self) -> "ConcatMCPClient":
        if not self.exe_path.is_file():
            raise FileNotFoundError(f"No se encontró Concat en: {self.exe_path}")
        self._proc = subprocess.Popen(
            [str(self.exe_path), "--mcp", self.mode],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
        )
        self._request(
            "initialize",
            {
                "protocolVersion": "2024-11-05",
                "capabilities": {},
                "clientInfo": {"name": "proyecto-limbo-producer", "version": "1.0"},
            },
        )
        self._notify("notifications/initialized", {})
        return self

    def __exit__(self, exc_type: Any, exc: Any, tb: Any) -> None:
        if self._proc is not None:
            try:
                if self._proc.stdin:
                    self._proc.stdin.close()
                self._proc.terminate()
                self._proc.wait(timeout=3)
            except Exception:
                self._proc.kill()
            finally:
                self._proc = None

    def _send(self, payload: dict[str, Any]) -> None:
        assert self._proc is not None and self._proc.stdin is not None
        self._proc.stdin.write(json.dumps(payload, ensure_ascii=False) + "\n")
        self._proc.stdin.flush()

    def _recv_for_id(self, expected_id: int) -> dict[str, Any]:
        assert self._proc is not None and self._proc.stdout is not None
        while True:
            line = self._proc.stdout.readline()
            if not line:
                stderr_tail = ""
                if self._proc.stderr:
                    stderr_tail = self._proc.stderr.read()[-800:]
                raise RuntimeError(f"Concat MCP cerró stdout inesperadamente. stderr={stderr_tail}")
            line = line.strip()
            if not line:
                continue
            msg = json.loads(line)
            if msg.get("id") == expected_id:
                return msg

    def _notify(self, method: str, params: dict[str, Any]) -> None:
        self._send({"jsonrpc": "2.0", "method": method, "params": params})

    def _request(self, method: str, params: dict[str, Any]) -> dict[str, Any]:
        self._req_id += 1
        rid = self._req_id
        self._send({"jsonrpc": "2.0", "id": rid, "method": method, "params": params})
        resp = self._recv_for_id(rid)
        if "error" in resp:
            raise RuntimeError(f"Error JSON-RPC en '{method}': {resp['error']}")
        return resp.get("result", {})

    def call(self, tool_name: str, arguments: dict[str, Any] | None = None) -> Any:
        result = self._request(
            "tools/call",
            {"name": tool_name, "arguments": arguments or {}},
        )
        if result.get("isError"):
            content = result.get("content", [])
            err_text = content[0].get("text", str(result)) if content else str(result)
            raise RuntimeError(f"Concat tool '{tool_name}' falló: {err_text}")
        if "structuredContent" in result and result["structuredContent"] is not None:
            return result["structuredContent"]
        content = result.get("content", [])
        if content and content[0].get("type") == "text":
            txt = content[0]["text"]
            try:
                return json.loads(txt)
            except json.JSONDecodeError:
                return txt
        return result


def _find_word_ranges(text: str, highlight_words: list[str]) -> list[tuple[int, int]]:
    ranges: list[tuple[int, int]] = []
    if not text or not highlight_words:
        return ranges
    for word in highlight_words:
        w = word.strip()
        if not w:
            continue
        pattern = re.compile(rf"(?i)\b{re.escape(w)}\b")
        matched = False
        for m in pattern.finditer(text):
            ranges.append((m.start(), m.end()))
            matched = True
        if not matched:
            idx = text.lower().find(w.lower())
            if idx != -1:
                ranges.append((idx, idx + len(w)))
    return ranges


def _build_storyboard_grid(frame_paths: list[tuple[float, Path]], output_path: Path, cols: int = 4) -> None:
    if not frame_paths:
        return
    imgs: list[tuple[float, Image.Image]] = []
    for ts, p in frame_paths:
        if p.is_file():
            imgs.append((ts, Image.open(p).convert("RGB")))
    if not imgs:
        return

    cell_w = 360
    sample_w, sample_h = imgs[0][1].size
    cell_h = max(1, int(round(cell_w * (sample_h / max(1, sample_w)))))
    rows = (len(imgs) + cols - 1) // cols
    canvas = Image.new("RGB", (cols * cell_w, rows * cell_h), (18, 18, 22))
    draw = ImageDraw.Draw(canvas)

    for idx, (ts, im) in enumerate(imgs):
        r, c = divmod(idx, cols)
        resized = im.resize((cell_w, cell_h), Image.Resampling.LANCZOS)
        x0, y0 = c * cell_w, r * cell_h
        canvas.paste(resized, (x0, y0))
        label = f"{ts:.2f}s"
        draw.rectangle([x0 + 8, y0 + 8, x0 + 84, y0 + 32], fill=(0, 0, 0))
        draw.text((x0 + 14, y0 + 13), label, fill=(255, 217, 70))

    output_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(output_path)


def assemble_concat_project(
    brief: dict[str, Any],
    voice_timing: dict[str, Any],
    manifest: dict[str, Any],
    prod_dir: Path,
    export_mp4: bool = False,
) -> dict[str, Any]:
    """Ensambla el Short completo en Concat vía MCP, genera storyboard_qa.png y exporta opcionalmente."""
    slug = str(brief.get("slug", "kinior_short"))
    aspect = str(brief.get("aspect", "9:16"))
    width, height = (1080, 1920) if aspect == "9:16" else (1920, 1080)
    fps = int(brief.get("fps", 60))

    proj_dir = prod_dir / "concat_project"
    if proj_dir.exists():
        shutil.rmtree(proj_dir)

    clips_by_id = {c["id"]: c for c in manifest.get("clips", [])}
    voice_beats = voice_timing.get("beats", [])
    total_voice_dur = float(voice_timing.get("total_duration_sec", 10.0))
    brief_beats = brief.get("beats", [])

    sample_timestamps: list[float] = []
    exported_path: str | None = None

    with ConcatMCPClient(mode="headless") as cc:
        cc.call(
            "project_create",
            {
                "location": _norm_path(prod_dir),
                "name": "concat_project",
                "video": {
                    "width": width,
                    "height": height,
                    "rateNum": fps,
                    "rateDen": 1,
                    "colorSpace": "sdr",
                },
            },
        )
        proj_path = _norm_path(proj_dir)

        # 1. Registrar fuentes Kinior
        font_cmds = [
            {"op": "addFont", "family": fam, "path": fpath}
            for fam, fpath in KINIOR_FONTS.items()
            if Path(fpath).is_file()
        ]
        if font_cmds:
            cc.call("edit_apply", {"path": proj_path, "command": {"op": "batch", "commands": font_cmds}})

        # 2. Importar media necesaria
        media_cache: dict[str, str] = {}

        def _import_media(file_path: str | Path) -> str:
            norm = _norm_path(file_path)
            if norm not in media_cache:
                res = cc.call("media_import", {"path": proj_path, "file": norm})
                media_cache[norm] = str(res["createdId"])
            return media_cache[norm]

        tl = cc.call("timeline_read", {"path": proj_path})
        tracks = tl.get("timeline", tl).get("tracks", [])
        if not tracks:
            video_track_id = str(cc.call("track_add", {"path": proj_path, "bottom": False})["createdId"])
        else:
            video_track_id = str(tracks[min(1, len(tracks) - 1)]["id"])

        # 3. Clips de video sincronizados a cada beat
        placed_video_clips: list[dict[str, Any]] = []
        for idx, beat in enumerate(brief_beats):
            beat_id = str(beat.get("id", f"beat_{idx + 1:02d}"))
            vt = voice_beats[idx] if idx < len(voice_beats) else {}
            clip_info = clips_by_id.get(beat_id)
            if not clip_info:
                raise KeyError(f"No se encontró clip para beat '{beat_id}' en manifest.json")

            beat_start = float(vt.get("start_sec", 0.0))
            if idx < len(voice_beats) - 1:
                next_start = float(voice_beats[idx + 1].get("start_sec", beat_start + float(vt.get("duration_sec", 2.0))))
                seg_dur = max(next_start - beat_start, 0.25)
            else:
                seg_dur = max(total_voice_dur - beat_start, 0.25)

            file_dur = float(clip_info.get("duration", seg_dur))
            use_dur = min(seg_dur, file_dur)

            media_id = _import_media(clip_info["clip"])
            add_res = cc.call(
                "clip_add",
                {
                    "path": proj_path,
                    "mediaId": media_id,
                    "trackId": video_track_id,
                    "start": round(beat_start, 4),
                    "ripple": False,
                },
            )
            clip_id = str(add_res["createdId"])

            # Ajustar duración exacta del beat
            if file_dur - use_dur > 0.02:
                cc.call(
                    "clip_trim",
                    {
                        "path": proj_path,
                        "clipId": clip_id,
                        "edge": "end",
                        "delta": round(use_dur - file_dur, 4),
                        "ripple": False,
                    },
                )

            cc.call("clip_frame", {"path": proj_path, "clipId": clip_id, "framing": "fill"})

            patch: dict[str, Any] = {"muted": True}
            if idx > 0:
                prev_tr = brief_beats[idx - 1].get("transition")
                if prev_tr:
                    tr_id, tr_dur = TRANSITION_MAP.get(str(prev_tr), ("concat.zoom-transition", 0.16))
                    tr_dur = float(brief_beats[idx - 1].get("transition_duration", tr_dur))
                    patch["transitionIn"] = {"id": tr_id, "duration": min(tr_dur, use_dur * 0.45)}
            cc.call("clip_update", {"path": proj_path, "clipId": clip_id, "patch": patch})

            # Punch-in sutil al inicio de beats clave para dinamismo Kinior
            if beat.get("punch_in", idx % 2 == 0):
                cc.call("keyframe_set", {"path": proj_path, "clipId": clip_id, "property": "scale", "at": 0.0, "value": 1.05})
                cc.call("keyframe_set", {"path": proj_path, "clipId": clip_id, "property": "scale", "at": 0.25, "value": 1.0})

            placed_video_clips.append({"id": clip_id, "start": beat_start, "dur": use_dur})
            sample_timestamps.append(round(beat_start + min(0.35, use_dur * 0.25), 3))
            sample_timestamps.append(round(beat_start + use_dur * 0.55, 3))

        # 4. Pista de Voz en Off (Track de audio 1)
        voice_track_id = str(cc.call("track_add", {"path": proj_path, "bottom": True})["createdId"])
        voice_media_id = _import_media(voice_timing["voiceover_path"])
        voice_clip_id = str(
            cc.call(
                "clip_add",
                {"path": proj_path, "mediaId": voice_media_id, "trackId": voice_track_id, "start": 0.0},
            )["createdId"]
        )
        cc.call("clip_update", {"path": proj_path, "clipId": voice_clip_id, "patch": {"volume": 1.0}})

        # 5. Pista de SFX por beat (Track de audio 2)
        sfx_track_id = str(cc.call("track_add", {"path": proj_path, "bottom": True})["createdId"])
        for idx, beat in enumerate(brief_beats):
            sfx_name = str(beat.get("sfx", "")).strip().lower()
            if not sfx_name:
                continue
            sfx_path = LOCAL_SFX_LIBRARY.get(sfx_name)
            if sfx_path and Path(sfx_path).is_file():
                vt = voice_beats[idx] if idx < len(voice_beats) else {}
                sfx_t = max(float(vt.get("start_sec", 0.0)) + float(beat.get("sfx_offset_sec", 0.0)), 0.0)
                sfx_media_id = _import_media(sfx_path)
                sfx_clip_id = str(
                    cc.call(
                        "clip_add",
                        {"path": proj_path, "mediaId": sfx_media_id, "trackId": sfx_track_id, "start": round(sfx_t, 3)},
                    )["createdId"]
                )
                cc.call(
                    "clip_update",
                    {
                        "path": proj_path,
                        "clipId": sfx_clip_id,
                        "patch": {"volume": float(beat.get("sfx_volume", 0.55))},
                    },
                )

        # 6. Música de fondo opcional (Track de audio 3)
        music_path = str(brief.get("music_path", "")).strip()
        if music_path and Path(music_path).is_file():
            music_track_id = str(cc.call("track_add", {"path": proj_path, "bottom": True})["createdId"])
            music_media_id = _import_media(music_path)
            music_clip_id = str(
                cc.call(
                    "clip_add",
                    {"path": proj_path, "mediaId": music_media_id, "trackId": music_track_id, "start": 0.0},
                )["createdId"]
            )
            cc.call(
                "clip_update",
                {
                    "path": proj_path,
                    "clipId": music_clip_id,
                    "patch": {
                        "volume": float(brief.get("music_volume", 0.16)),
                        "fadeIn": 0.4,
                        "fadeOut": 1.0,
                    },
                },
            )

        # 7. Top Hook Kinior (PNG RGBA 2x: Burbank + Edo SZ más grande + brocha negra irregular)
        overlays_dir = prod_dir / "overlays"
        overlays_dir.mkdir(parents=True, exist_ok=True)
        top_hook = brief.get("top_hook")
        if isinstance(top_hook, dict) and top_hook.get("line1"):
            hook_dur = min(float(top_hook.get("duration_sec", 3.5)), total_voice_dur, 4.95)
            accent_key = str(top_hook.get("accent_color", "orange_red"))
            accent_hex = KINIOR_COLORS.get(accent_key, KINIOR_COLORS["orange_red"])

            hook_png = kg.render_top_hook_png(
                line1=str(top_hook["line1"]),
                line2=str(top_hook.get("line2", "")),
                accent_hex=accent_hex,
                out_path=overlays_dir / "top_hook.png",
                width=width,
                height=height,
            )
            hook_track_id = str(cc.call("track_add", {"path": proj_path, "bottom": False})["createdId"])
            hook_media_id = _import_media(hook_png)
            hook_clip_id = str(
                cc.call(
                    "clip_add",
                    {"path": proj_path, "mediaId": hook_media_id, "trackId": hook_track_id, "start": 0.0, "ripple": False},
                )["createdId"]
            )
            if abs(hook_dur - 5.0) > 0.02:
                cc.call(
                    "clip_trim",
                    {"path": proj_path, "clipId": hook_clip_id, "edge": "end", "delta": round(hook_dur - 5.0, 4), "ripple": False},
                )
            cc.call("keyframe_set", {"path": proj_path, "clipId": hook_clip_id, "property": "scale", "at": 0.0, "value": 0.92})
            cc.call("keyframe_set", {"path": proj_path, "clipId": hook_clip_id, "property": "scale", "at": 0.06, "value": 1.0})

        # 8. Subtítulos Karaoke Kinior (PNG RGBA 2x: Montserrat Black, tamaño variable, caja amarilla en palabra activa)
        hl_color_key = str(brief.get("subtitle_highlight_color", "yellow"))
        hl_hex = KINIOR_COLORS.get(hl_color_key, "#FFD835")
        if hl_color_key == "yellow":
            hl_hex = "#FFD835"

        sub_track_id = str(cc.call("track_add", {"path": proj_path, "bottom": False})["createdId"])
        sub_steps: list[dict[str, Any]] = []
        for c_idx, sub in enumerate(voice_timing.get("subtitles", [])):
            words_meta = sub.get("words")
            hl_words = sub.get("highlight_words", [])
            if words_meta:
                chunk_words = [str(w["text"]) for w in words_meta]
                for w_idx, w in enumerate(words_meta):
                    sub_steps.append({
                        "key": f"sub_{c_idx:03d}_{w_idx:02d}",
                        "words": chunk_words,
                        "active_idx": w_idx,
                        "highlight_words": hl_words,
                        "start": float(w["start_sec"]),
                        "end": float(w["end_sec"]),
                    })
            else:
                raw_text = str(sub.get("text", "")).strip()
                if not raw_text:
                    continue
                s0 = int(sub["start_us"]) / 1_000_000.0
                d0 = max(int(sub["duration_us"]) / 1_000_000.0, 0.12)
                sub_steps.append({
                    "key": f"sub_{c_idx:03d}_00",
                    "words": raw_text.split(),
                    "active_idx": 0,
                    "highlight_words": hl_words,
                    "start": s0,
                    "end": s0 + d0,
                })

        for s_idx, step in enumerate(sub_steps):
            st_sec = round(step["start"], 4)
            next_st = float(sub_steps[s_idx + 1]["start"]) if s_idx + 1 < len(sub_steps) else step["end"]
            end_sec = min(float(step["end"]), next_st - 0.002) if s_idx + 1 < len(sub_steps) else float(step["end"])
            dur_sec = round(max(end_sec - st_sec, 0.05), 4)
            dur_sec = min(dur_sec, 4.95)

            sub_png = kg.render_subtitle_step_png(
                words=step["words"],
                active_idx=step["active_idx"],
                highlight_words=step["highlight_words"],
                out_path=overlays_dir / f"{step['key']}.png",
                highlight_hex=hl_hex,
                width=width,
                height=height,
            )
            sub_media_id = _import_media(sub_png)
            sub_clip_id = str(
                cc.call(
                    "clip_add",
                    {"path": proj_path, "mediaId": sub_media_id, "trackId": sub_track_id, "start": st_sec, "ripple": False},
                )["createdId"]
            )
            if abs(dur_sec - 5.0) > 0.01:
                cc.call(
                    "clip_trim",
                    {"path": proj_path, "clipId": sub_clip_id, "edge": "end", "delta": round(dur_sec - 5.0, 4), "ripple": False},
                )

        # 9. Guardar proyecto editable
        cc.call("project_save", {"path": proj_path, "name": str(brief.get("project_name", slug))})

        # 10. Renderizar frames de QA con preview_frame y armar storyboard_qa.png
        uniq_ts = sorted({t for t in sample_timestamps if 0.0 <= t < total_voice_dur})[:8]
        if not uniq_ts:
            uniq_ts = [0.2]

        qa_frames_dir = prod_dir / "_qa_frames"
        qa_frames_dir.mkdir(parents=True, exist_ok=True)
        frame_pairs: list[tuple[float, Path]] = []
        for idx, ts in enumerate(uniq_ts):
            frame_png = qa_frames_dir / f"frame_{idx:02d}.png"
            cc.call(
                "preview_frame",
                {
                    "path": proj_path,
                    "time": ts,
                    "width": 540,
                    "height": 960,
                    "output": _norm_path(frame_png),
                },
            )
            frame_pairs.append((ts, frame_png))

        # Frame full-res 1080x1920 del momento inicial con Hook + Subtítulo para QA fino
        cc.call(
            "preview_frame",
            {
                "path": proj_path,
                "time": uniq_ts[0],
                "width": width,
                "height": height,
                "output": _norm_path(prod_dir / "qa_hero_frame.png"),
            },
        )

        storyboard_path = prod_dir / "storyboard_qa.png"
        _build_storyboard_grid(frame_pairs, storyboard_path, cols=4)
        shutil.rmtree(qa_frames_dir, ignore_errors=True)

        # 11. Exportar MP4 final si se solicitó (polling limpio con export_status)
        if export_mp4:
            out_mp4 = prod_dir / f"{slug}_final.mp4"
            job = cc.call(
                "export_start",
                {
                    "path": proj_path,
                    "output": _norm_path(out_mp4),
                    "crf": 18,
                    "preset": "medium",
                    "colorRange": "limited",
                },
            )
            job_id = str(job["job"])
            deadline = time.monotonic() + 300.0
            while time.monotonic() < deadline:
                st = cc.call("export_status", {"job": job_id})
                state = st.get("state")
                if state == "done":
                    break
                if state in {"failed", "cancelled"}:
                    raise RuntimeError(f"Exportación en Concat terminó con estado '{state}': {st}")
                time.sleep(1.0)
            else:
                raise TimeoutError(f"Exportación en Concat superó 300s para job '{job_id}'")
            exported_path = str(out_mp4)
        cc.call("project_close", {"path": proj_path})

    return {
        "project_path": str(proj_dir),
        "project_name": str(brief.get("project_name", slug)),
        "video_clips": len(placed_video_clips),
        "storyboard": str(storyboard_path),
        "exported_mp4": exported_path,
    }
