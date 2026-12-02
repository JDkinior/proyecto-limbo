"""Custom MCP server for creating and editing CapCut Desktop (v191) projects."""

import copy
from fractions import Fraction
import glob
import hashlib
import json
import math
import os
import shutil
import subprocess
import tempfile
import time
import uuid
from pathlib import Path
from typing import Any

from mcp.server.mcpserver import MCPServer
from PIL import Image, ImageDraw, ImageFont

mcp = MCPServer("capcut")

CAPCUT_DRAFTS_DIR = Path(
    os.path.expandvars(r"%LOCALAPPDATA%\CapCut\User Data\Projects\com.lveditor.draft")
)
CAPCUT_CACHE_EFFECT_DIR = Path(
    os.path.expandvars(r"%LOCALAPPDATA%\CapCut\User Data\Cache\effect")
)
PRESET_COMBINATION_DIR = Path(
    os.path.expandvars(r"%LOCALAPPDATA%\CapCut\User Data\Presets\Combination\Resources")
)
US = 1_000_000  # CapCut uses microseconds for all timestamps and durations

TRANSITION_TEMPLATES: dict[str, dict[str, Any]] = {
    "Derecha": {
        "effect_id": "6724227599616184836",
        "third_resource_id": "6724227599616184836",
        "is_overlap": False,
        "category_id": "123456",
        "category_name": "Transiciones",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/6724227599616184836/94ddc5b44c66c523dbf70622efb612d3",
    },
    "Izquierda": {
        "effect_id": "6724227717195108867",
        "third_resource_id": "6724227717195108867",
        "is_overlap": False,
        "category_id": "123456",
        "category_name": "Transiciones",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/6724227717195108867/d623e56c3ec69ac4920fac8740b456ae",
    },
    "Arriba": {
        "effect_id": "6724227090872275463",
        "third_resource_id": "6724227090872275463",
        "is_overlap": False,
        "category_id": "123456",
        "category_name": "Transiciones",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/6724227090872275463/349746a951e130fe896415f51c9eb36a",
    },
    "Abajo": {
        "effect_id": "6724227330190873100",
        "third_resource_id": "6724227330190873100",
        "is_overlap": False,
        "category_id": "123456",
        "category_name": "heycan_search_transition",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/6724227330190873100/a61ca47476e8bdcde0a2cfc229b264cd",
    },
    "Zoom recto": {
        "effect_id": "7622889481779055889",
        "third_resource_id": "0",
        "is_overlap": True,
        "category_id": "123456",
        "category_name": "Transiciones",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7622889481779055889/469e21038849067abb6978e2fec926f6",
    },
    "Cambio con zoom": {
        "effect_id": "7602308758944976135",
        "third_resource_id": "0",
        "is_overlap": True,
        "category_id": "123456",
        "category_name": "heycan_search_transition",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7602308758944976135/353ac2812603b55dc97738f99e13b7ed",
    },
    "Deslizamiento con zoom": {
        "effect_id": "7488157742956350737",
        "third_resource_id": "0",
        "is_overlap": True,
        "category_id": "100000",
        "category_name": "",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7488157742956350737/b9c75e5e406051bcfda6a1048fbb2677",
    },
    "Alejamiento con velocidad": {
        "effect_id": "7488094700159782145",
        "third_resource_id": "0",
        "is_overlap": True,
        "category_id": "100000",
        "category_name": "",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7488094700159782145/8f3ae25af421f026ede897c2e469449c",
    },
    "Sacudida y cambio": {
        "effect_id": "7612877559063186695",
        "third_resource_id": "0",
        "is_overlap": True,
        "category_id": "123456",
        "category_name": "heycan_search_transition",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7612877559063186695/19daf73ddc35c8a05d57c36d972e764e",
    },
    "Movimiento": {
        "effect_id": "7198424967803834881",
        "third_resource_id": "7198424967803834881",
        "is_overlap": False,
        "category_id": "123456",
        "category_name": "Transiciones",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7198424967803834881/3a0fd76188f0955a96b967a9cce139b3",
    },
    "Woosh": {
        "effect_id": "6724239584663704071",
        "third_resource_id": "6724239584663704071",
        "is_overlap": False,
        "category_id": "100000",
        "category_name": "",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/6724239584663704071/06cc8d49c558d57e21207f68a6a7dbc0",
    },
    "Acercar": {
        "effect_id": "6724226861666144779",
        "third_resource_id": "6724226861666144779",
        "is_overlap": False,
        "category_id": "100000",
        "category_name": "",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/6724226861666144779/4d5a316f2eae582e7d0604b47feb8c32",
    },
    "Cambio con eco": {
        "effect_id": "7622004647137512757",
        "third_resource_id": "0",
        "is_overlap": True,
        "category_id": "123456",
        "category_name": "Transiciones",
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7622004647137512757",
    },
}

VIDEO_EFFECT_TEMPLATES: dict[str, dict[str, Any]] = {
    "Movimiento impactante": {
        "effect_id": "7628875788993056017",
        "category_id": "1111",
        "category_name": "Efectos de video",
        "apply_target_type": 0,
        "render_index": 11000,
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7628875788993056017",
        "adjust_params": [
            {"name": "effects_adjust_speed", "value": 0.33333333333333, "default_value": 0.33333333333333},
        ],
    },
    "Movimiento tembloroso": {
        "effect_id": "7630797650480188679",
        "category_id": "1111",
        "category_name": "Efectos de video",
        "apply_target_type": 0,
        "render_index": 11000,
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7630797650480188679/2b74f8efdcb042378d24062929263f8d",
        "adjust_params": [
            {"name": "effects_adjust_size", "value": 0.0, "default_value": 0.5},
            {"name": "effects_adjust_rotate", "value": 0.0, "default_value": 0.5},
            {"name": "effects_adjust_speed", "value": 1.0, "default_value": 0.2},
        ],
    },
    "Cámara en movimiento": {
        "effect_id": "7399466773713833222",
        "category_id": "1111",
        "category_name": "Efectos de video",
        "apply_target_type": 0,
        "render_index": 11000,
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7399466773713833222/7cb6c1646c43d86a394245e194e3f451",
        "adjust_params": [
            {"name": "effects_adjust_range", "value": 1.0, "default_value": 0.15},
            {"name": "effects_adjust_speed", "value": 0.71, "default_value": 0.33},
        ],
    },
    "Movimiento": {
        "effect_id": "7399470393884527877",
        "category_id": "1111",
        "category_name": "heycan_search_special_effect",
        "apply_target_type": 0,
        "render_index": 11000,
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7399470393884527877/d11532bfbfbd6f9af59026c2c42f2570",
        "adjust_params": [
            {"name": "effects_adjust_speed", "value": 0.33, "default_value": 0.33},
            {"name": "effects_adjust_intensity", "value": 0.5, "default_value": 0.5},
        ],
    },
    "Cuerpo tembloroso": {
        "effect_id": "7576470600101727493",
        "category_id": "1111",
        "category_name": "Efectos de video",
        "apply_target_type": 0,
        "render_index": 11000,
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7576470600101727493/2c5fba5527cdd92af5c9c9438620457b",
        "adjust_params": [],
    },
    "Brillo 2": {
        "effect_id": "7409873342792043781",
        "category_id": "1111",
        "category_name": "heycan_search_special_effect",
        "apply_target_type": 2,
        "render_index": 0,
        "path": "C:/Users/degkp/AppData/Local/CapCut/User Data/Cache/effect/7409873342792043781/7ea9db818289cf323dc4eff20e79a23f",
        "adjust_params": [
            {"name": "effects_adjust_size", "value": 0.0, "default_value": 0.5},
            {"name": "effects_adjust_luminance", "value": 1.0, "default_value": 0.5},
        ],
    },
}

WINDOWS_USER_FONTS_DIR = Path(os.path.expandvars(r"%LOCALAPPDATA%\Microsoft\Windows\Fonts"))
FONT_BURBANK = str((WINDOWS_USER_FONTS_DIR / "Burbank Big Condensed Black.otf")).replace("\\", "/")
FONT_EDOSZ = str((WINDOWS_USER_FONTS_DIR / "edosz.ttf")).replace("\\", "/")
FONT_NUNITO = str((WINDOWS_USER_FONTS_DIR / "Nunito-Black.ttf")).replace("\\", "/")
FONT_TITAN = str((WINDOWS_USER_FONTS_DIR / "TitanOne-Regular.ttf")).replace("\\", "/")
FONT_LUCKIEST = str((WINDOWS_USER_FONTS_DIR / "LuckiestGuy.ttf")).replace("\\", "/")

KINIOR_COLORS: dict[str, list[float]] = {
    "red": [1.0, 0.27450981736183167, 0.27450981736183167],
    "cyan": [0.21176470816135406, 0.7333333492279053, 1.0],
    "yellow": [1.0, 0.8509804010391235, 0.27450981736183167],
    "green": [0.5333333611488342, 1.0, 0.3490196168422699],
    "purple": [0.772549033164978, 0.3490196168422699, 1.0],
    "orange": [1.0, 0.4313725531101227, 0.27450981736183167],
    "white": [1.0, 1.0, 1.0],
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


def _new_id() -> str:
    return str(uuid.uuid4()).upper()


def _md5_hex(text: str) -> str:
    return hashlib.md5(text.encode("utf-8")).hexdigest()


def _norm_path(path: str | Path) -> str:
    return str(Path(path).resolve()).replace("\\", "/")


def _get_main_timeline_id(proj_dir: Path, dc: dict[str, Any]) -> str:
    proj_json = proj_dir / "Timelines" / "project.json"
    if proj_json.exists():
        with open(proj_json, "r", encoding="utf-8") as f:
            pdata = json.load(f)
        tl_id = pdata.get("main_timeline_id")
        if tl_id:
            return tl_id
    return dc.get("id") or _new_id()


def _remove_lock_if_possible(proj_dir: Path) -> None:
    lock_file = proj_dir / ".locked"
    if lock_file.exists():
        try:
            lock_file.unlink()
        except PermissionError:
            pass


def _update_root_meta_info(proj_dir: Path, dm: dict[str, Any]) -> None:
    root_meta_path = CAPCUT_DRAFTS_DIR / "root_meta_info.json"
    if not root_meta_path.exists():
        return
    with open(root_meta_path, "r", encoding="utf-8") as f:
        rm = json.load(f)

    fold_path = str(proj_dir).replace("\\", "/")
    draft_name = dm.get("draft_name", proj_dir.name)
    entry = {
        "cloud_draft_cover": dm.get("cloud_draft_cover", False),
        "cloud_draft_sync": dm.get("cloud_draft_sync", False),
        "draft_cloud_last_action_download": dm.get("draft_cloud_last_action_download", False),
        "draft_cloud_purchase_info": dm.get("draft_cloud_purchase_info", ""),
        "draft_cloud_template_id": dm.get("draft_cloud_template_id", ""),
        "draft_cloud_tutorial_info": dm.get("draft_cloud_tutorial_info", ""),
        "draft_cloud_videocut_purchase_info": dm.get("draft_cloud_videocut_purchase_info", ""),
        "draft_cover": dm.get("draft_cover", "draft_cover.jpg"),
        "draft_fold_path": fold_path,
        "draft_id": dm.get("draft_id", _new_id()),
        "draft_is_ai_shorts": dm.get("draft_is_ai_shorts", False),
        "draft_is_cloud_temp_draft": dm.get("draft_is_cloud_temp_draft", False),
        "draft_is_invisible": dm.get("draft_is_invisible", False),
        "draft_is_web_article_video": dm.get("draft_is_web_article_video", False),
        "draft_json_file": f"{fold_path}/draft_content.json",
        "draft_name": draft_name,
        "draft_new_version": dm.get("draft_new_version", ""),
        "draft_root_path": str(CAPCUT_DRAFTS_DIR).replace("\\", "/"),
        "draft_timeline_materials_size": dm.get("draft_timeline_materials_size_", 0),
        "draft_type": dm.get("draft_type", ""),
        "tm_draft_cloud_completed": dm.get("tm_draft_cloud_completed", ""),
        "tm_draft_cloud_entry_id": dm.get("tm_draft_cloud_entry_id", -1),
        "tm_draft_cloud_modified": dm.get("tm_draft_cloud_modified", 0),
        "tm_draft_cloud_parent_entry_id": dm.get("tm_draft_cloud_parent_entry_id", -1),
        "tm_draft_cloud_space_id": dm.get("tm_draft_cloud_space_id", -1),
        "tm_draft_cloud_user_id": dm.get("tm_draft_cloud_user_id", -1),
        "tm_draft_create": dm.get("tm_draft_create", int(time.time() * US)),
        "tm_draft_modified": dm.get("tm_draft_modified", int(time.time() * US)),
        "tm_draft_removed": dm.get("tm_draft_removed", 0),
        "tm_duration": dm.get("tm_duration", 0),
    }

    store = rm.setdefault("all_draft_store", [])
    replaced = False
    for idx, item in enumerate(store):
        if item.get("draft_fold_path") == fold_path or item.get("draft_name") == draft_name:
            # Preserve existing fields if present, updating key metadata
            updated = dict(item)
            updated.update({
                "draft_fold_path": fold_path,
                "draft_id": entry["draft_id"],
                "draft_json_file": entry["draft_json_file"],
                "draft_name": draft_name,
                "tm_draft_modified": entry["tm_draft_modified"],
                "tm_duration": entry["tm_duration"],
            })
            store[idx] = updated
            replaced = True
            break
    if not replaced:
        store.insert(0, entry)
        rm["draft_ids"] = rm.get("draft_ids", len(store)) + 1

    with open(root_meta_path, "w", encoding="utf-8") as f:
        json.dump(rm, f, ensure_ascii=False)


def _load_draft(project_name: str) -> tuple[Path, dict[str, Any]]:
    proj_dir = CAPCUT_DRAFTS_DIR / project_name
    dc_path = proj_dir / "draft_content.json"
    if not dc_path.exists():
        raise FileNotFoundError(f"CapCut project '{project_name}' not found at {proj_dir}")
    with open(dc_path, "r", encoding="utf-8") as f:
        dc = json.load(f)
    tl_id = _get_main_timeline_id(proj_dir, dc)
    dc["id"] = tl_id
    return proj_dir, dc


def _validate_draft_dict(dc: dict[str, Any]) -> dict[str, list[str]]:
    """Validate draft structure in memory: unique IDs, material refs, positive durations, layer overlaps."""
    errors: list[str] = []
    warnings: list[str] = []
    layer_conflicts: list[str] = []
    duplicate_ids: list[str] = []

    all_mat_ids: set[str] = set()
    for mtype, mlist in dc.get("materials", {}).items():
        if isinstance(mlist, list):
            for item in mlist:
                if isinstance(item, dict) and "id" in item:
                    mid = item["id"]
                    if mid in all_mat_ids:
                        duplicate_ids.append(f"material:{mtype}:{mid}")
                    all_mat_ids.add(mid)

    if duplicate_ids:
        errors.append(f"Duplicate material IDs: {duplicate_ids[:5]}")

    seg_ids: set[str] = set()
    vid_mats = {v["id"]: v for v in dc.get("materials", {}).get("videos", [])}

    for ti, tr in enumerate(dc.get("tracks", [])):
        ttype = tr.get("type", "")
        segs = tr.get("segments", [])
        sorted_segs = sorted(segs, key=lambda s: s.get("target_timerange", {}).get("start", 0))
        prev_end = -1
        for si, seg in enumerate(segs):
            sid = seg.get("id")
            if sid in seg_ids:
                duplicate_ids.append(f"segment:{sid}")
                errors.append(f"Duplicate segment ID: {sid}")
            if sid:
                seg_ids.add(sid)

            tt = seg.get("target_timerange", {})
            dur = tt.get("duration", 0)
            if dur <= 0:
                errors.append(f"track[{ti}] ({ttype}) seg[{si}] non-positive duration={dur}")

            if seg.get("material_id") not in all_mat_ids:
                errors.append(f"track[{ti}] seg[{si}] dangling material_id {seg.get('material_id')}")
            for ref in seg.get("extra_material_refs", []):
                if ref not in all_mat_ids:
                    errors.append(f"track[{ti}] seg[{si}] dangling extra_material_ref {ref}")

            if ttype == "video" and ti == 0:
                vmat = vid_mats.get(seg.get("material_id"))
                if vmat and seg.get("source_timerange"):
                    src = seg["source_timerange"]
                    if src.get("start", 0) + src.get("duration", 0) > vmat.get("duration", 0) + 50_000:
                        errors.append(f"video seg[{si}] source range exceeds material duration")

        for si, seg in enumerate(sorted_segs):
            tt = seg.get("target_timerange", {})
            st = tt.get("start", 0)
            en = st + tt.get("duration", 0)
            if si > 0 and st < prev_end:
                layer_conflicts.append(
                    f"track[{ti}] ({ttype}) overlap at {st} < prev_end {prev_end}"
                )
            prev_end = max(prev_end, en)

        if ttype == "video" and ti == 0 and sorted_segs:
            cursor = 0
            for si, seg in enumerate(sorted_segs):
                tr_seg = seg.get("target_timerange", {})
                if tr_seg.get("start") != cursor:
                    warnings.append(f"video seg[{si}] start={tr_seg.get('start')} != expected {cursor}")
                cursor = tr_seg.get("start", 0) + tr_seg.get("duration", 0)

    if layer_conflicts:
        warnings.extend(layer_conflicts)

    return {
        "errors": errors,
        "warnings": warnings,
        "layer_conflicts": layer_conflicts,
        "duplicate_ids": duplicate_ids,
    }


def _save_draft(proj_dir: Path, dc: dict[str, Any], validate: bool = True) -> None:
    if validate:
        res = _validate_draft_dict(dc)
        if res["errors"]:
            raise ValueError(f"Draft validation failed before save: {'; '.join(res['errors'])}")
    _remove_lock_if_possible(proj_dir)
    main_tl_id = _get_main_timeline_id(proj_dir, dc)
    dc["id"] = main_tl_id

    payload = json.dumps(dc, ensure_ascii=False)

    # Write root files
    for fname in ("draft_content.json", "draft_content.json.bak", "template-2.tmp"):
        (proj_dir / fname).write_text(payload, encoding="utf-8")

    # Write matching main timeline files and clear stale patch cache
    tl_dir = proj_dir / "Timelines" / main_tl_id
    if tl_dir.exists():
        for fname in ("draft_content.json", "draft_content.json.bak", "template-2.tmp"):
            (tl_dir / fname).write_text(payload, encoding="utf-8")
        patch_dir = tl_dir / "attachment" / "patch"
        if patch_dir.exists():
            shutil.rmtree(patch_dir)

    # Update draft_meta_info.json and root_meta_info.json
    dm_path = proj_dir / "draft_meta_info.json"
    if dm_path.exists():
        with open(dm_path, "r", encoding="utf-8") as f:
            dm = json.load(f)
        dm["tm_draft_modified"] = int(time.time() * US)
        dm["tm_duration"] = dc.get("duration", 0)
        with open(dm_path, "w", encoding="utf-8") as f:
            json.dump(dm, f, ensure_ascii=False)
        _update_root_meta_info(proj_dir, dm)


def _sync_timeline_ids(proj_dir: Path, tl_id: str) -> None:
    proj_json = proj_dir / "Timelines" / "project.json"
    if proj_json.exists():
        with open(proj_json, "r", encoding="utf-8") as f:
            pdata = json.load(f)
        old_tl_id = pdata.get("main_timeline_id")
        if old_tl_id and old_tl_id != tl_id:
            old_dir = proj_dir / "Timelines" / old_tl_id
            new_dir = proj_dir / "Timelines" / tl_id
            if old_dir.exists() and not new_dir.exists():
                old_dir.rename(new_dir)
        pdata["main_timeline_id"] = tl_id
        for tl in pdata.get("timelines", []):
            if not tl.get("is_marked_delete"):
                tl["id"] = tl_id
                break
        with open(proj_json, "w", encoding="utf-8") as f:
            json.dump(pdata, f, ensure_ascii=False)
        bak = proj_dir / "Timelines" / "project.json.bak"
        if bak.exists():
            shutil.copy2(proj_json, bak)

    layout_json = proj_dir / "timeline_layout.json"
    if layout_json.exists():
        with open(layout_json, "r", encoding="utf-8") as f:
            ldata = json.load(f)
        for dock in ldata.get("dockItems", []):
            if dock.get("timelineIds"):
                dock["timelineIds"][0] = tl_id
        with open(layout_json, "w", encoding="utf-8") as f:
            json.dump(ldata, f, ensure_ascii=False)


def _ensure_meta_material(
    proj_dir: Path,
    abs_path: str,
    metetype: str,
    duration_us: int,
    width: int = 0,
    height: int = 0,
    extra_info: str = "",
) -> str:
    dm_path = proj_dir / "draft_meta_info.json"
    if not dm_path.exists():
        return str(uuid.uuid4())
    with open(dm_path, "r", encoding="utf-8") as f:
        dm = json.load(f)

    buckets = dm.setdefault("draft_materials", [])
    bucket0 = None
    for b in buckets:
        if b.get("type") == 0:
            bucket0 = b
            break
    if bucket0 is None:
        bucket0 = {"type": 0, "value": []}
        buckets.insert(0, bucket0)

    for item in bucket0.get("value", []):
        if item.get("file_Path") == abs_path:
            return item.get("id", str(uuid.uuid4()))

    local_mat_id = str(uuid.uuid4())
    now_s = int(time.time())
    bucket0.setdefault("value", []).append({
        "ai_group_type": "",
        "create_time": now_s,
        "duration": duration_us,
        "enter_from": 0,
        "extra_info": extra_info or Path(abs_path).name,
        "file_Path": abs_path,
        "height": height,
        "id": local_mat_id,
        "import_time": now_s,
        "import_time_ms": 0,
        "item_source": 1,
        "material_color_tag": "",
        "md5": "",
        "metetype": metetype,
        "roughcut_time_range": {"duration": duration_us, "start": 0},
        "sub_time_range": {"duration": -1, "start": -1},
        "type": 0,
        "width": width,
    })
    with open(dm_path, "w", encoding="utf-8") as f:
        json.dump(dm, f, ensure_ascii=False)
    return local_mat_id


def _get_or_create_track(dc: dict[str, Any], track_type: str, slot: int = 0) -> dict[str, Any]:
    tracks = dc.setdefault("tracks", [])
    matching = [t for t in tracks if t.get("type") == track_type]
    while len(matching) <= slot:
        new_track = {
            "attribute": 0,
            "flag": 1 if track_type == "text" else 0,
            "id": _new_id(),
            "is_default_name": True,
            "name": "",
            "segments": [],
            "type": track_type,
        }
        tracks.append(new_track)
        matching.append(new_track)
    return matching[slot]


def _get_free_track_for_range(
    dc: dict[str, Any],
    track_type: str,
    start_us: int,
    dur_us: int,
    min_slot: int = 0,
    excluded_slots: set[int] | None = None,
) -> tuple[dict[str, Any], int]:
    """Find the lowest track slot >= min_slot with no time overlap in [start_us, start_us + dur_us)."""
    end_us = start_us + dur_us
    excluded = excluded_slots or set()
    matching = [t for t in dc.get("tracks", []) if t.get("type") == track_type]
    for slot_idx in range(min_slot, len(matching)):
        if slot_idx in excluded:
            continue
        tr = matching[slot_idx]
        overlaps = any(
            not (
                s["target_timerange"]["start"] + s["target_timerange"]["duration"] <= start_us
                or s["target_timerange"]["start"] >= end_us
            )
            for s in tr.get("segments", [])
        )
        if not overlaps:
            return tr, slot_idx

    new_slot = max(min_slot, len(matching))
    while new_slot in excluded:
        new_slot += 1
    return _get_or_create_track(dc, track_type, slot=new_slot), new_slot


def _build_words_timing(text: str, duration_us: int) -> dict[str, list[Any]]:
    """Generate CapCut word-by-word timing dictionary (ms) matching v191 schema."""
    dur_ms = max(1, int(round(duration_us / 1000)))
    clean = text.replace("\n", " ")
    tokens: list[str] = []
    cur = ""
    for ch in clean:
        if ch == " ":
            if cur:
                tokens.append(cur)
                cur = ""
            tokens.append(" ")
        else:
            cur += ch
    if cur:
        tokens.append(cur)

    total_chars = sum(len(t) for t in tokens if t != " ")
    if total_chars == 0:
        return {"start_time": [], "end_time": [], "text": []}

    starts: list[int] = []
    ends: list[int] = []
    cursor_ms = 0
    non_space_seen = 0
    for tok in tokens:
        if tok == " ":
            starts.append(cursor_ms)
            ends.append(cursor_ms)
        else:
            non_space_seen += len(tok)
            end_ms = int(round(dur_ms * non_space_seen / total_chars))
            end_ms = max(cursor_ms + 1, min(dur_ms, end_ms))
            starts.append(cursor_ms)
            ends.append(end_ms)
            cursor_ms = end_ms

    return {"start_time": starts, "end_time": ends, "text": tokens}


def _resolve_effect_path(default_path: str, resource_id: str) -> str:
    rid_dir = CAPCUT_CACHE_EFFECT_DIR / resource_id
    if rid_dir.is_dir():
        subdirs = [p for p in rid_dir.iterdir() if p.is_dir()]
        if subdirs:
            return str(subdirs[0]).replace("\\", "/")
    return default_path


def _set_keyframe_prop(
    common_keyframes: list[dict[str, Any]],
    prop_type: str,
    t0: int,
    v0: float,
    t1: int,
    v1: float,
) -> None:
    common_keyframes[:] = [kf for kf in common_keyframes if kf.get("property_type") != prop_type]
    common_keyframes.append({
        "id": _new_id(),
        "material_id": "",
        "property_type": prop_type,
        "keyframe_list": [
            {
                "id": _new_id(),
                "curveType": "Line",
                "time_offset": t0,
                "left_control": {"x": 0.0, "y": 0.0},
                "right_control": {"x": 0.0, "y": 0.0},
                "values": [float(v0)],
                "string_value": "",
                "graphID": "",
            },
            {
                "id": _new_id(),
                "curveType": "Line",
                "time_offset": t1,
                "left_control": {"x": 0.0, "y": 0.0},
                "right_control": {"x": 0.0, "y": 0.0},
                "values": [float(v1)],
                "string_value": "",
                "graphID": "",
            },
        ],
    })


def _update_duration(dc: dict[str, Any]) -> None:
    max_end = 0
    for track in dc.get("tracks", []):
        for seg in track.get("segments", []):
            tr = seg.get("target_timerange", {})
            end = tr.get("start", 0) + tr.get("duration", 0)
            if end > max_end:
                max_end = end
    dc["duration"] = max_end


def _pick_template_dir() -> Path | None:
    preferred = CAPCUT_DRAFTS_DIR / "1111"
    if preferred.is_dir() and (preferred / "draft_content.json").exists():
        return preferred
    for p in CAPCUT_DRAFTS_DIR.iterdir():
        if p.is_dir() and (p / "draft_content.json").exists():
            return p
    return None


@mcp.tool()
def list_projects() -> list[str]:
    """List all CapCut Desktop projects in the local drafts folder."""
    if not CAPCUT_DRAFTS_DIR.exists():
        return []
    return sorted(
        p.name for p in CAPCUT_DRAFTS_DIR.iterdir() if p.is_dir() and (p / "draft_content.json").exists()
    )


@mcp.tool()
def clone_project(source_name: str, target_name: str, overwrite: bool = False) -> str:
    """Clone an existing CapCut Desktop project cleanly with synchronized timeline and root metadata."""
    src = CAPCUT_DRAFTS_DIR / source_name
    dst = CAPCUT_DRAFTS_DIR / target_name
    if not src.exists():
        return f"Source project '{source_name}' not found at {src}"
    if dst.exists():
        if not overwrite:
            return f"Target project '{target_name}' already exists at {dst}"
        shutil.rmtree(dst, ignore_errors=True)

    def _copy_tolerant(src_file: str, dst_file: str) -> str:
        try:
            return shutil.copy2(src_file, dst_file)
        except PermissionError:
            if os.path.exists(dst_file):
                return dst_file
            raise

    shutil.copytree(src, dst, dirs_exist_ok=True, copy_function=_copy_tolerant)
    _remove_lock_if_possible(dst)

    new_draft_id = _new_id()
    now_us = int(time.time() * US)

    with open(dst / "draft_content.json", "r", encoding="utf-8") as f:
        dc = json.load(f)
    main_tl_id = _get_main_timeline_id(dst, dc)
    dc["id"] = main_tl_id
    _sync_timeline_ids(dst, main_tl_id)

    dm_path = dst / "draft_meta_info.json"
    if dm_path.exists():
        with open(dm_path, "r", encoding="utf-8") as f:
            dm = json.load(f)
        dm["draft_id"] = new_draft_id
        dm["draft_name"] = target_name
        dm["draft_fold_path"] = str(dst).replace("\\", "/")
        dm["tm_draft_create"] = now_us
        dm["tm_draft_modified"] = now_us
        dm["tm_duration"] = dc.get("duration", 0)
        with open(dm_path, "w", encoding="utf-8") as f:
            json.dump(dm, f, ensure_ascii=False)
        _update_root_meta_info(dst, dm)

    _save_draft(dst, dc)
    return f"Cloned '{source_name}' -> '{target_name}' at {dst}"


@mcp.tool()
def create_project(
    name: str,
    width: int = 1080,
    height: int = 1920,
    fps: float = 60.0,
) -> str:
    """Create a new empty CapCut Desktop project with valid v191 schema and timeline sync."""
    dst = CAPCUT_DRAFTS_DIR / name
    if dst.exists():
        return f"Project '{name}' already exists at {dst}"

    template_dir = _pick_template_dir()
    if template_dir is None:
        return "No existing CapCut project found to use as template."

    shutil.copytree(template_dir, dst)
    _remove_lock_if_possible(dst)

    new_draft_id = _new_id()
    new_tl_id = _new_id()
    now_us = int(time.time() * US)

    dc_path = dst / "draft_content.json"
    with open(dc_path, "r", encoding="utf-8") as f:
        dc = json.load(f)

    dc["id"] = new_tl_id
    dc["fps"] = fps
    dc["duration"] = 0
    dc["tracks"] = []
    if "canvas_config" in dc:
        dc["canvas_config"]["width"] = width
        dc["canvas_config"]["height"] = height
        gcd_val = 9 if width == 1080 and height == 1920 else None
        dc["canvas_config"]["ratio"] = "9:16" if gcd_val else f"{width}:{height}"
    for key, val in dc.get("materials", {}).items():
        if isinstance(val, list):
            dc["materials"][key] = []

    _sync_timeline_ids(dst, new_tl_id)

    dm_path = dst / "draft_meta_info.json"
    if dm_path.exists():
        with open(dm_path, "r", encoding="utf-8") as f:
            dm = json.load(f)
        dm["draft_id"] = new_draft_id
        dm["draft_name"] = name
        dm["draft_fold_path"] = str(dst).replace("\\", "/")
        dm["tm_draft_create"] = now_us
        dm["tm_draft_modified"] = now_us
        dm["tm_duration"] = 0
        dm["draft_timeline_materials_size_"] = 0
        dm["draft_materials"] = [{"type": t, "value": []} for t in (0, 1, 2, 3, 6, 7, 8)]
        with open(dm_path, "w", encoding="utf-8") as f:
            json.dump(dm, f, ensure_ascii=False)

    _save_draft(dst, dc)
    return f"Created CapCut project '{name}' ({width}x{height} @ {fps}fps) at {dst}"


def _build_video_material(
    abs_path: str,
    file_duration_us: int,
    width: int,
    height: int,
    local_mat_id: str,
) -> dict[str, Any]:
    return {
        "id": _new_id(),
        "unique_id": _md5_hex(abs_path),
        "type": "video",
        "duration": file_duration_us,
        "path": abs_path,
        "media_path": "",
        "local_id": "",
        "has_audio": True,
        "reverse_path": "",
        "intensifies_path": "",
        "reverse_intensifies_path": "",
        "intensifies_audio_path": "",
        "cartoon_path": "",
        "width": width,
        "height": height,
        "category_id": "",
        "category_name": "local",
        "material_id": "",
        "material_name": Path(abs_path).name,
        "material_url": "",
        "crop": {
            "upper_left_x": 0.0,
            "upper_left_y": 0.0,
            "upper_right_x": 1.0,
            "upper_right_y": 0.0,
            "lower_left_x": 0.0,
            "lower_left_y": 1.0,
            "lower_right_x": 1.0,
            "lower_right_y": 1.0,
        },
        "crop_ratio": "free",
        "audio_fade": None,
        "crop_scale": 1.0,
        "extra_type_option": 0,
        "stable": {"stable_level": 0, "matrix_path": "", "time_range": {"start": 0, "duration": 0}},
        "matting": {
            "flag": 0,
            "path": "",
            "interactiveTime": [],
            "has_use_quick_brush": False,
            "strokes": [],
            "has_use_quick_eraser": False,
            "expansion": 0,
            "feather": 0,
            "reverse": False,
            "custom_matting_id": "",
            "enable_matting_stroke": False,
            "is_clould": False,
            "mask_video_path": "",
            "cloud_product_fps": 0.0,
        },
        "source": 0,
        "source_platform": 0,
        "formula_id": "",
        "check_flag": 62978047,
        "video_algorithm": {
            "algorithms": [],
            "time_range": None,
            "path": "",
            "gameplay_configs": [],
            "ai_in_painting_config": [],
            "complement_frame_config": None,
            "motion_blur_config": None,
            "deflicker": None,
            "noise_reduction": None,
            "quality_enhance": None,
            "super_resolution": None,
            "ai_background_configs": [],
            "smart_complement_frame": None,
            "aigc_generate": None,
            "aigc_generate_list": [],
            "mouth_shape_driver": None,
            "ai_expression_driven": None,
            "ai_motion_driven": None,
            "image_interpretation": None,
            "story_video_modify_video_config": {
                "task_id": "",
                "is_overwrite_last_video": False,
                "tracker_task_id": "",
                "generate_id": "",
                "generate_card_id": "",
            },
            "skip_algorithm_index": [],
        },
        "is_unified_beauty_mode": False,
        "is_set_beauty_mode": False,
        "object_locked": None,
        "smart_motion": None,
        "multi_camera_info": None,
        "freeze": None,
        "picture_from": "none",
        "picture_set_category_id": "",
        "picture_set_category_name": "",
        "team_id": "",
        "local_material_id": local_mat_id,
        "origin_material_id": "",
        "request_id": "",
        "has_sound_separated": False,
        "is_text_edit_overdub": False,
        "is_ai_generate_content": False,
        "is_video_copilot_aigc_content": False,
        "aigc_type": "none",
        "is_copyright": False,
        "aigc_history_id": "",
        "aigc_item_id": "",
        "local_material_from": "",
        "smart_match_info": None,
        "beauty_face_preset_infos": [],
        "beauty_body_preset_id": "",
        "beauty_face_auto_preset": {"preset_id": "", "name": "", "rate_map": "", "scene": ""},
        "beauty_face_auto_preset_infos": [],
        "beauty_body_auto_preset": None,
        "live_photo_timestamp": -1,
        "live_photo_cover_path": "",
        "content_feature_info": None,
        "corner_pin": None,
        "surface_trackings": [],
        "video_mask_stroke": {
            "resource_id": "",
            "path": "",
            "type": "",
            "color": "",
            "size": 0.0,
            "alpha": 0.0,
            "distance": 0.0,
            "texture": 0.0,
            "horizontal_shift": 0.0,
            "vertical_shift": 0.0,
        },
        "video_mask_shadow": {
            "resource_id": "",
            "path": "",
            "color": "",
            "alpha": 0.0,
            "blur": 0.0,
            "distance": 0.0,
            "angle": 0.0,
        },
        "pre_applied_vip_materials": [],
        "workflow_node_id": "",
    }


def _attach_common_segment_refs(dc: dict[str, Any], speed: float) -> list[str]:
    mats = dc.setdefault("materials", {})
    spd_id = _new_id()
    ph_id = _new_id()
    cv_id = _new_id()
    ma_id = _new_id()
    scm_id = _new_id()
    mc_id = _new_id()
    vs_id = _new_id()

    mats.setdefault("speeds", []).append({
        "id": spd_id,
        "type": "speed",
        "mode": 0,
        "speed": speed,
        "curve_speed": None,
    })
    mats.setdefault("placeholder_infos", []).append({
        "id": ph_id,
        "type": "placeholder_info",
        "meta_type": "none",
        "res_path": "",
        "res_text": "",
        "error_path": "",
        "error_text": "",
    })
    mats.setdefault("canvases", []).append({
        "id": cv_id,
        "type": "canvas_color",
        "color": "",
        "blur": 0.0,
        "image": "",
        "album_image": "",
        "image_id": "",
        "image_name": "",
        "source_platform": 0,
        "team_id": "",
    })
    mats.setdefault("material_animations", []).append({
        "id": ma_id,
        "type": "sticker_animation",
        "animations": [],
        "multi_language_current": "none",
    })
    mats.setdefault("sound_channel_mappings", []).append({
        "id": scm_id,
        "type": "none",
        "audio_channel_mapping": 0,
        "is_config_open": False,
    })
    mats.setdefault("material_colors", []).append({
        "id": mc_id,
        "is_color_clip": False,
        "is_gradient": False,
        "solid_color": "",
        "gradient_colors": [],
        "gradient_percents": [],
        "gradient_angle": 90.0,
        "width": 0.0,
        "height": 0.0,
    })
    mats.setdefault("vocal_separations", []).append({
        "id": vs_id,
        "type": "vocal_separation",
        "choice": 0,
        "removed_sounds": [],
        "time_range": None,
        "production_path": "",
        "final_algorithm": "",
        "enter_from": "",
    })
    return [spd_id, ph_id, cv_id, ma_id, scm_id, mc_id, vs_id]


def _build_segment(
    material_id: str,
    source_timerange: dict[str, int] | None,
    target_start_us: int,
    target_duration_us: int,
    extra_material_refs: list[str],
    speed: float = 1.0,
    volume: float = 1.0,
    clip: dict[str, Any] | None = None,
    uniform_scale: dict[str, Any] | None = None,
    render_index: int = 0,
    track_render_index: int = 0,
    enable_lut: bool = True,
    enable_adjust: bool = True,
    enable_hsl: bool = False,
    enable_adjust_mask: bool = False,
    hdr_settings: dict[str, Any] | None = None,
) -> dict[str, Any]:
    return {
        "id": _new_id(),
        "source_timerange": source_timerange,
        "target_timerange": {
            "start": target_start_us,
            "duration": target_duration_us,
        },
        "render_timerange": {"start": 0, "duration": 0},
        "desc": "",
        "state": 0,
        "speed": speed,
        "is_loop": False,
        "is_tone_modify": False,
        "reverse": False,
        "intensifies_audio": False,
        "cartoon": False,
        "volume": volume,
        "last_nonzero_volume": 1.0 if volume == 0.0 else volume,
        "clip": clip,
        "uniform_scale": uniform_scale,
        "material_id": material_id,
        "extra_material_refs": extra_material_refs,
        "render_index": render_index,
        "keyframe_refs": [],
        "enable_lut": enable_lut,
        "enable_adjust": enable_adjust,
        "enable_hsl": enable_hsl,
        "visible": True,
        "group_id": "",
        "enable_color_curves": True,
        "enable_hsl_curves": True,
        "track_render_index": track_render_index,
        "hdr_settings": hdr_settings,
        "hdr_vivid_settings": None,
        "enable_color_wheels": True,
        "track_attribute": 0,
        "is_placeholder": False,
        "template_id": "",
        "enable_smart_color_adjust": False,
        "template_scene": "default",
        "common_keyframes": [],
        "caption_info": None,
        "responsive_layout": {
            "enable": False,
            "target_follow": "",
            "size_layout": 0,
            "horizontal_pos_layout": 0,
            "vertical_pos_layout": 0,
        },
        "enable_color_match_adjust": False,
        "enable_color_correct_adjust": False,
        "enable_adjust_mask": enable_adjust_mask,
        "raw_segment_id": "",
        "lyric_keyframes": None,
        "enable_video_mask": True,
        "digital_human_template_group_id": "",
        "color_correct_alg_result": "",
        "source": "segmentsourcenormal",
        "enable_mask_stroke": False,
        "enable_mask_shadow": False,
        "enable_color_adjust_pro": False,
        "segment_color_tag": "",
    }


@mcp.tool()
def add_video_clip(
    project_name: str,
    file_path: str,
    source_start_sec: float = 0.0,
    duration_sec: float = 5.0,
    timeline_start_sec: float = 0.0,
    speed: float = 1.0,
    scale: float = 3.2,
    transform_x: float = 0.0,
    transform_y: float = 0.0,
    volume: float = 1.0,
    width: int = 1920,
    height: int = 1080,
    file_duration_sec: float = 60.0,
    target_start_us: int | None = None,
    target_duration_us: int | None = None,
) -> str:
    """Add a video clip with complete CapCut v191 metadata and linked refs to Track 0."""
    proj_dir, dc = _load_draft(project_name)
    abs_path = _norm_path(file_path)
    file_dur_us = max(int(round(file_duration_sec * US)), int(round((source_start_sec + duration_sec * speed) * US)))

    local_mat_id = _ensure_meta_material(
        proj_dir, abs_path, metetype="video", duration_us=file_dur_us, width=width, height=height
    )

    videos = dc.setdefault("materials", {}).setdefault("videos", [])
    existing_mat = next((v for v in videos if v.get("path") == abs_path), None)
    if existing_mat is not None:
        mat_id = existing_mat["id"]
    else:
        mat_doc = _build_video_material(abs_path, file_dur_us, width, height, local_mat_id)
        videos.append(mat_doc)
        mat_id = mat_doc["id"]

    t_start_us = target_start_us if target_start_us is not None else int(round(timeline_start_sec * US))
    t_dur_us = target_duration_us if target_duration_us is not None else int(round(duration_sec * US))
    s_start_us = int(round(source_start_sec * US))
    s_dur_us = int(round(t_dur_us * speed))

    extra_refs = _attach_common_segment_refs(dc, speed)
    seg = _build_segment(
        material_id=mat_id,
        source_timerange={"start": s_start_us, "duration": s_dur_us},
        target_start_us=t_start_us,
        target_duration_us=t_dur_us,
        extra_material_refs=extra_refs,
        speed=speed,
        volume=volume,
        clip={
            "scale": {"x": scale, "y": scale},
            "rotation": 0.0,
            "rotation3d": [],
            "transform": {"x": transform_x, "y": transform_y},
            "flip": {"vertical": False, "horizontal": False},
            "alpha": 1.0,
        },
        uniform_scale={"on": True, "value": 1.0},
        render_index=0,
        track_render_index=0,
        enable_lut=True,
        enable_adjust=True,
        enable_hsl=False,
        enable_adjust_mask=False,
        hdr_settings={"mode": 1, "intensity": 1.0, "nits": 1000},
    )

    track = _get_or_create_track(dc, "video")
    track["segments"].append(seg)
    track["segments"].sort(key=lambda s: s["target_timerange"]["start"])

    _update_duration(dc)
    _save_draft(proj_dir, dc)
    return (
        f"Added video '{Path(file_path).name}' to '{project_name}' "
        f"at {t_start_us / US:.3f}s ({t_dur_us / US:.3f}s, {speed}x)"
    )


@mcp.tool()
def add_audio_clip(
    project_name: str,
    file_path: str,
    source_start_sec: float = 0.0,
    duration_sec: float = 5.0,
    timeline_start_sec: float = 0.0,
    speed: float = 1.0,
    volume: float = 1.0,
    file_duration_sec: float = 60.0,
    track_slot: int = 0,
    auto_free_track: bool = False,
) -> str:
    """Add an audio clip with complete CapCut v191 metadata and linked refs to an audio track."""
    proj_dir, dc = _load_draft(project_name)
    abs_path = _norm_path(file_path)
    file_dur_us = max(int(round(file_duration_sec * US)), int(round((source_start_sec + duration_sec * speed) * US)))

    local_mat_id = _ensure_meta_material(
        proj_dir, abs_path, metetype="music", duration_us=file_dur_us
    )

    audios = dc.setdefault("materials", {}).setdefault("audios", [])
    existing_mat = next((a for a in audios if a.get("path") == abs_path), None)
    if existing_mat is not None:
        mat_id = existing_mat["id"]
    else:
        mat_id = _new_id()
        audios.append({
            "id": mat_id,
            "unique_id": _md5_hex(abs_path),
            "type": "extract_music",
            "name": Path(file_path).name,
            "duration": file_dur_us,
            "path": abs_path,
            "category_name": "local",
            "wave_points": [],
            "music_id": "",
            "app_id": 0,
            "text_id": "",
            "tone_type": "",
            "source_platform": 0,
            "video_id": "",
            "effect_id": "",
            "resource_id": "",
            "third_resource_id": "",
            "category_id": "",
            "intensifies_path": "",
            "formula_id": "",
            "check_flag": 1,
            "team_id": "",
            "local_material_id": local_mat_id,
            "tone_speaker": "",
            "mock_tone_speaker": "",
            "tone_effect_id": "",
            "tone_effect_name": "",
            "tone_platform": "",
            "cloned_model_type": "",
            "tone_category_id": "",
            "tone_category_name": "",
            "tone_second_category_id": "",
            "tone_second_category_name": "",
            "tone_emotion_name_key": "",
            "tone_emotion_style": "",
            "tone_emotion_role": "",
            "tone_emotion_selection": "",
            "tone_emotion_scale": 0.0,
            "moyin_emotion": "",
            "request_id": "",
            "query": "",
            "search_id": "",
            "sound_separate_type": "",
            "is_text_edit_overdub": False,
            "is_ugc": False,
            "is_ai_clone_tone": False,
            "is_ai_clone_tone_post": False,
            "source_from": "",
            "copyright_limit_type": "none",
            "aigc_history_id": "",
            "aigc_item_id": "",
            "music_source": "",
            "pgc_id": "",
            "pgc_name": "",
            "similiar_music_info": {"original_song_id": "", "original_song_name": ""},
            "ai_music_type": 0,
            "ai_music_enter_from": "",
            "lyric_type": 0,
            "tts_task_id": "",
            "tts_generate_scene": "",
            "ai_music_generate_scene": 0,
            "tts_benefit_info": {
                "benefit_type": "none",
                "benefit_log_id": "",
                "benefit_log_extra": "",
                "benefit_amount": -1,
            },
            "tts_language_info": None,
            "is_ai_generate_content": False,
            "aigc_audio_type": "none",
            "aigc_audio_generate_info": None,
        })

    mats = dc.setdefault("materials", {})
    spd_id = _new_id()
    ph_id = _new_id()
    beats_id = _new_id()
    scm_id = _new_id()
    vs_id = _new_id()

    mats.setdefault("speeds", []).append({
        "id": spd_id,
        "type": "speed",
        "mode": 0,
        "speed": speed,
        "curve_speed": None,
    })
    mats.setdefault("placeholder_infos", []).append({
        "id": ph_id,
        "type": "placeholder_info",
        "meta_type": "none",
        "res_path": "",
        "res_text": "",
        "error_path": "",
        "error_text": "",
    })
    mats.setdefault("beats", []).append({
        "id": beats_id,
        "type": "beats",
        "enable_ai_beats": False,
        "gear": 404,
        "gear_count": 0,
        "mode": 404,
        "user_beats": [],
        "user_delete_ai_beats": None,
        "ai_beats": {
            "melody_url": "",
            "melody_path": "",
            "beats_url": "",
            "beats_path": "",
            "melody_percents": [0.0],
            "beat_speed_infos": [],
        },
    })
    mats.setdefault("sound_channel_mappings", []).append({
        "id": scm_id,
        "type": "none",
        "audio_channel_mapping": 0,
        "is_config_open": False,
    })
    mats.setdefault("vocal_separations", []).append({
        "id": vs_id,
        "type": "vocal_separation",
        "choice": 0,
        "removed_sounds": [],
        "time_range": None,
        "production_path": "",
        "final_algorithm": "",
        "enter_from": "",
    })

    t_start_us = int(round(timeline_start_sec * US))
    t_dur_us = int(round(duration_sec * US))
    s_start_us = int(round(source_start_sec * US))
    s_dur_us = int(round(t_dur_us * speed))

    seg = _build_segment(
        material_id=mat_id,
        source_timerange={"start": s_start_us, "duration": s_dur_us},
        target_start_us=t_start_us,
        target_duration_us=t_dur_us,
        extra_material_refs=[spd_id, ph_id, beats_id, scm_id, vs_id],
        speed=speed,
        volume=volume,
        clip=None,
        uniform_scale=None,
        render_index=0,
        track_render_index=1,
        enable_lut=False,
        enable_adjust=False,
        enable_hsl=False,
        enable_adjust_mask=False,
        hdr_settings=None,
    )

    if auto_free_track:
        track, _ = _get_free_track_for_range(dc, "audio", t_start_us, t_dur_us, min_slot=track_slot)
    else:
        track = _get_or_create_track(dc, "audio", slot=track_slot)
    track["segments"].append(seg)
    track["segments"].sort(key=lambda s: s["target_timerange"]["start"])

    _update_duration(dc)
    _save_draft(proj_dir, dc)
    return f"Added audio '{Path(file_path).name}' to '{project_name}' at {timeline_start_sec}s ({duration_sec}s)"


def _make_text_style_entry(
    start: int,
    end: int,
    color_rgb: list[float],
    font_size: float,
    stroke_width: float = 0.08,
    font_path: str | None = None,
    shadow: bool = True,
) -> dict[str, Any]:
    entry: dict[str, Any] = {
        "fill": {"content": {"render_type": "solid", "solid": {"color": color_rgb}}},
        "strokes": [{
            "content": {"render_type": "solid", "solid": {"color": [0.0, 0.0, 0.0]}},
            "width": stroke_width,
            "mode": 0,
        }],
        "size": font_size,
        "bold_width": 0.008,
        "useLetterColor": True,
        "range": [start, end],
    }
    if font_path and os.path.exists(font_path):
        entry["font"] = {"path": font_path, "id": ""}
    if shadow:
        entry["shadows"] = [{
            "thickness_projection_angle": -45,
            "thickness_projection_enable": False,
            "diffuse": 0.0668739601969719,
            "alpha": 0.36567163467407227,
            "distance": 8.955224990844727,
            "content": {"render_type": "solid", "solid": {"color": [0.0, 0.0, 0.0]}},
            "angle": -45,
            "thickness_projection_distance": 0,
        }]
    return entry


def _build_text_styles(
    text: str,
    font_size: float,
    highlight_words: list[str] | None,
    highlight_rgb: list[float],
    stroke_width: float = 0.08,
    font_path: str | None = None,
    shadow: bool = True,
) -> list[dict[str, Any]]:
    def _style_entry(start: int, end: int, color_rgb: list[float]) -> dict[str, Any]:
        return _make_text_style_entry(
            start, end, color_rgb, font_size, stroke_width, font_path=font_path, shadow=shadow
        )

    white = KINIOR_COLORS["white"]
    n = len(text)
    if not highlight_words or n == 0:
        return [_style_entry(0, n, white)]

    lower_text = text.lower()
    raw_spans: list[tuple[int, int]] = []
    for phrase in highlight_words:
        token = (phrase or "").strip().lower()
        if not token:
            continue
        pos = 0
        while True:
            idx = lower_text.find(token, pos)
            if idx == -1:
                break
            raw_spans.append((idx, idx + len(token)))
            pos = idx + len(token)

    if not raw_spans:
        return [_style_entry(0, n, white)]

    raw_spans.sort()
    merged: list[tuple[int, int]] = []
    for s, e in raw_spans:
        if not merged or s > merged[-1][1]:
            merged.append((s, e))
        else:
            merged[-1] = (merged[-1][0], max(merged[-1][1], e))

    styles: list[dict[str, Any]] = []
    cursor = 0
    for s, e in merged:
        if cursor < s:
            styles.append(_style_entry(cursor, s, white))
        styles.append(_style_entry(s, e, highlight_rgb))
        cursor = e
    if cursor < n:
        styles.append(_style_entry(cursor, n, white))
    return styles


def _add_styled_text_segment(
    project_name: str,
    text: str,
    target_start_us: int,
    target_duration_us: int,
    font_size: float,
    transform_y: float,
    highlight_words: list[str] | None = None,
    highlight_color: str = "yellow",
    is_top_hook: bool = False,
    stroke_width: float = 0.08,
    font_path: str | None = None,
    shadow: bool = True,
    custom_styles: list[dict[str, Any]] | None = None,
) -> tuple[Path, dict[str, Any]]:
    proj_dir, dc = _load_draft(project_name)
    mat_id = _new_id()
    anim_id = _new_id()

    highlight_rgb = KINIOR_COLORS.get(highlight_color.lower(), KINIOR_COLORS["yellow"])
    styles = custom_styles if custom_styles is not None else _build_text_styles(
        text, font_size, highlight_words, highlight_rgb, stroke_width, font_path=font_path, shadow=shadow
    )
    content_json = json.dumps({"text": text, "styles": styles}, ensure_ascii=False)

    texts = dc.setdefault("materials", {}).setdefault("texts", [])
    texts.append({
        "recognize_task_id": "",
        "id": mat_id,
        "name": "",
        "recognize_text": "",
        "recognize_model": "",
        "punc_model": "",
        "type": "text",
        "content": content_json,
        "base_content": "",
        "words": _build_words_timing(text, target_duration_us),
        "current_words": {"start_time": [], "end_time": [], "text": []},
        "global_alpha": 1.0,
        "combo_info": {"text_templates": []},
        "caption_template_info": {
            "resource_id": "",
            "third_resource_id": "",
            "resource_name": "",
            "category_id": "",
            "category_name": "",
            "effect_id": "",
            "request_id": "",
            "path": "",
            "is_new": False,
            "source_platform": 0,
        },
        "layer_weight": 1,
        "letter_spacing": 0.0,
        "text_curve": None,
        "text_loop_on_path": False,
        "offset_on_path": 0.0,
        "enable_path_typesetting": False,
        "text_exceeds_path_process_type": 0,
        "text_typesetting_paths": None,
        "text_typesetting_paths_file": "",
        "text_typesetting_path_index": 0,
        "line_spacing": 0.02,
        "has_shadow": False,
        "shadow_color": "",
        "shadow_alpha": 0.9,
        "shadow_smoothing": 0.45,
        "shadow_distance": 5.0,
        "shadow_point": {"x": 0.6363961030678928, "y": -0.6363961030678928},
        "shadow_angle": -45.0,
        "shadow_thickness_projection_enable": False,
        "shadow_thickness_projection_angle": 0.0,
        "shadow_thickness_projection_distance": 0.0,
        "border_alpha": 1.0,
        "border_color": "#000000",
        "border_width": stroke_width,
        "border_mode": 0,
        "style_name": "",
        "text_color": "#ffffff",
        "text_alpha": 1.0,
        "font_name": "",
        "font_title": "none",
        "font_size": font_size,
        "font_path": "",
        "font_id": "",
        "font_resource_id": "",
        "initial_scale": 1.0,
        "font_url": "",
        "typesetting": 0,
        "alignment": 1,
        "line_feed": 1,
        "use_effect_default_color": False,
        "is_rich_text": False,
        "shape_clip_x": False,
        "shape_clip_y": False,
        "ktv_color": "",
        "text_to_audio_ids": [],
        "bold_width": 0.008,
        "italic_degree": 0,
        "underline": False,
        "underline_width": 0.05,
        "underline_offset": 0.22,
        "sub_type": 0,
        "check_flag": 47,
        "text_size": 30,
        "font_category_name": "",
        "font_source_platform": 0,
        "font_third_resource_id": "",
        "font_category_id": "",
        "add_type": 0,
        "operation_type": 0,
        "recognize_type": 0,
        "fonts": [],
        "background_color": "",
        "background_alpha": 1.0,
        "background_style": 0,
        "background_round_radius": 0.0,
        "background_width": 0.14,
        "background_height": 0.14,
        "background_vertical_offset": 0.0,
        "background_horizontal_offset": 0.0,
        "background_fill": "",
        "single_char_bg_enable": False,
        "single_char_bg_color": "",
        "single_char_bg_alpha": 1.0,
        "single_char_bg_round_radius": 0.3,
        "single_char_bg_width": 0.0,
        "single_char_bg_height": 0.0,
        "single_char_bg_vertical_offset": 0.0,
        "single_char_bg_horizontal_offset": 0.0,
        "font_team_id": "",
        "tts_auto_update": False,
        "text_preset_resource_id": "",
        "group_id": "",
        "preset_id": "",
        "preset_name": "",
        "preset_category": "",
        "preset_category_id": "",
        "preset_index": 0,
        "preset_has_set_alignment": False,
        "force_apply_line_max_width": True,
        "language": "es-MX",
        "relevance_segment": [],
        "original_size": [],
        "fixed_width": -1.0,
        "fixed_height": -1.0,
        "autoAdaptCanvasEnabled": False,
        "line_max_width": 0.82,
        "oneline_cutoff": False,
        "cutoff_postfix": "",
        "subtitle_template_original_fontsize": 0.0,
        "subtitle_keywords": None,
        "inner_padding": -1.0,
        "multi_language_current": "none",
        "source_from": "",
        "is_lyric_effect": False,
        "lyric_group_id": "",
        "lyrics_template": {
            "resource_id": "",
            "resource_name": "",
            "panel": "",
            "effect_id": "",
            "path": "",
            "category_id": "",
            "category_name": "",
            "request_id": "",
        },
        "is_batch_replace": False,
        "is_words_linear": False,
        "ssml_content": "",
        "subtitle_keywords_config": None,
        "sub_template_id": -1,
        "translate_original_text": "",
        "adjust_params": [],
    })

    dc.setdefault("materials", {}).setdefault("material_animations", []).append({
        "id": anim_id,
        "type": "sticker_animation",
        "animations": [],
        "multi_language_current": "none",
    })

    if is_top_hook:
        track, chosen_slot = _get_free_track_for_range(
            dc, "text", target_start_us, target_duration_us, min_slot=1
        )
    else:
        track, chosen_slot = _get_free_track_for_range(
            dc, "text", target_start_us, target_duration_us, min_slot=0, excluded_slots={1}
        )
    seg = _build_segment(
        material_id=mat_id,
        source_timerange=None,
        target_start_us=target_start_us,
        target_duration_us=target_duration_us,
        extra_material_refs=[anim_id],
        speed=1.0,
        volume=1.0,
        clip={
            "scale": {"x": 1.0, "y": 1.0},
            "rotation": 0.0,
            "rotation3d": [],
            "transform": {"x": 0.0, "y": transform_y},
            "flip": {"vertical": False, "horizontal": False},
            "alpha": 1.0,
        },
        uniform_scale={"on": True, "value": 1.0},
        render_index=(14026 if is_top_hook else 14000) + len(track["segments"]),
        track_render_index=(2 + chosen_slot) if is_top_hook else (1 + chosen_slot),
        enable_lut=False,
        enable_adjust=False,
        enable_hsl=False,
        enable_adjust_mask=False,
        hdr_settings=None,
    )

    track["segments"].append(seg)
    track["segments"].sort(key=lambda s: s["target_timerange"]["start"])

    _update_duration(dc)
    _save_draft(proj_dir, dc)
    return proj_dir, dc


@mcp.tool()
def add_text(
    project_name: str,
    text: str,
    timeline_start_sec: float = 0.0,
    duration_sec: float = 3.0,
    font_size: float = 12.0,
    transform_y: float = 0.0,
) -> str:
    """Add a text/subtitle segment with complete CapCut v191 schema to the text track."""
    _add_styled_text_segment(
        project_name=project_name,
        text=text,
        target_start_us=int(round(timeline_start_sec * US)),
        target_duration_us=int(round(duration_sec * US)),
        font_size=font_size,
        transform_y=transform_y,
        stroke_width=0.06,
    )
    return f"Added text '{text}' to '{project_name}' at {timeline_start_sec}s ({duration_sec}s)"


@mcp.tool()
def add_kinior_subtitle(
    project_name: str,
    text: str,
    target_start_us: int,
    target_duration_us: int,
    highlight_words: list[str] | None = None,
    highlight_color: str = "yellow",
    transform_y: float = -0.56,
    font_size: float = 13.5,
    is_top_hook: bool = False,
    font_path: str = FONT_NUNITO,
    uppercase: bool = True,
    shadow: bool = True,
) -> str:
    """Add a styled Kinior Labs subtitle or top hook title synced to exact microsecond timing."""
    rendered_text = text.upper() if uppercase else text
    _add_styled_text_segment(
        project_name=project_name,
        text=rendered_text,
        target_start_us=target_start_us,
        target_duration_us=target_duration_us,
        font_size=font_size,
        transform_y=transform_y,
        highlight_words=highlight_words,
        highlight_color=highlight_color,
        is_top_hook=is_top_hook,
        stroke_width=0.08,
        font_path=font_path,
        shadow=shadow,
    )
    kind = "top hook" if is_top_hook else "subtitle"
    return (
        f"Added Kinior {kind} '{rendered_text}' to '{project_name}' "
        f"at {target_start_us / US:.3f}s ({target_duration_us / US:.3f}s)"
    )


@mcp.tool()
def add_kinior_top_hook(
    project_name: str,
    line1: str,
    line2: str,
    target_start_us: int,
    target_duration_us: int,
    accent_color: str = "red",
    transform_y: float = 0.5729,
    font_size: float = 27.0,
) -> str:
    """Add the signature 2-line Kinior top hook (Burbank white + edosz accented) matching 1111(3).mp4."""
    l1 = line1.strip().upper()
    l2 = line2.strip().upper()
    full_text = f"{l1}\n{l2}"
    split_pos = len(l1)
    accent_rgb = KINIOR_COLORS.get(accent_color.lower(), KINIOR_COLORS["red"])
    styles = [
        _make_text_style_entry(0, split_pos, KINIOR_COLORS["white"], font_size, 0.08, FONT_BURBANK, True),
        _make_text_style_entry(split_pos, split_pos + 1, KINIOR_COLORS["white"], font_size * 0.9, 0.08, FONT_LUCKIEST, True),
        _make_text_style_entry(split_pos + 1, len(full_text), accent_rgb, font_size, 0.08, FONT_EDOSZ, True),
    ]
    _add_styled_text_segment(
        project_name=project_name,
        text=full_text,
        target_start_us=target_start_us,
        target_duration_us=target_duration_us,
        font_size=font_size,
        transform_y=transform_y,
        is_top_hook=True,
        stroke_width=0.08,
        custom_styles=styles,
    )
    return (
        f"Added Kinior top hook '{l1} / {l2}' ({accent_color}) to '{project_name}' "
        f"at {target_start_us / US:.3f}s ({target_duration_us / US:.3f}s)"
    )


@mcp.tool()
def add_transition(
    project_name: str,
    segment_index: int,
    transition_name: str = "Zoom recto",
    duration_sec: float = 0.15,
) -> str:
    """Attach a real CapCut v191 template transition to a video segment in Track 0."""
    tpl = TRANSITION_TEMPLATES.get(transition_name)
    if tpl is None:
        available = ", ".join(sorted(TRANSITION_TEMPLATES.keys()))
        raise ValueError(f"Unknown transition '{transition_name}'. Available: {available}")

    proj_dir, dc = _load_draft(project_name)
    video_track = _get_or_create_track(dc, "video", slot=0)
    segs = video_track.get("segments", [])
    if segment_index < 0 or segment_index >= len(segs):
        raise IndexError(f"segment_index {segment_index} out of range (0..{len(segs) - 1})")

    seg = segs[segment_index]
    trans_list = dc.setdefault("materials", {}).setdefault("transitions", [])
    existing_trans_ids = {t["id"] for t in trans_list if "id" in t}
    seg["extra_material_refs"] = [r for r in seg.get("extra_material_refs", []) if r not in existing_trans_ids]

    trans_id = _new_id()
    trans_list.append({
        "id": trans_id,
        "type": "transition",
        "name": transition_name,
        "effect_id": tpl["effect_id"],
        "resource_id": tpl["effect_id"],
        "third_resource_id": tpl["third_resource_id"],
        "source_platform": 1,
        "sub_type": 0,
        "adjust_params": [],
        "path": _resolve_effect_path(tpl["path"], tpl["effect_id"]),
        "duration": int(round(duration_sec * US)),
        "is_overlap": tpl["is_overlap"],
        "platform": "all",
        "category_id": tpl["category_id"],
        "category_name": tpl["category_name"],
        "request_id": "",
        "is_ai_transition": False,
        "video_path": "",
        "task_id": "",
    })
    seg["extra_material_refs"].append(trans_id)

    _save_draft(proj_dir, dc)
    return f"Added transition '{transition_name}' ({duration_sec}s) to seg[{segment_index}] in '{project_name}'"


@mcp.tool()
def add_zoom_keyframe(
    project_name: str,
    segment_index: int,
    start_scale: float,
    end_scale: float,
    start_x: float | None = None,
    end_x: float | None = None,
    start_y: float | None = None,
    end_y: float | None = None,
) -> str:
    """Add smooth source-timed dynamic scale and position keyframes (common_keyframes) to a video segment."""
    proj_dir, dc = _load_draft(project_name)
    video_track = _get_or_create_track(dc, "video", slot=0)
    segs = video_track.get("segments", [])
    if segment_index < 0 or segment_index >= len(segs):
        raise IndexError(f"segment_index {segment_index} out of range (0..{len(segs) - 1})")

    seg = segs[segment_index]
    src = seg.get("source_timerange") or {"start": 0, "duration": seg["target_timerange"]["duration"]}
    t0 = int(src["start"])
    t1 = t0 + int(src["duration"])

    clip = seg.setdefault("clip", {
        "scale": {"x": start_scale, "y": start_scale},
        "rotation": 0.0,
        "rotation3d": [],
        "transform": {"x": 0.0, "y": 0.0},
        "flip": {"vertical": False, "horizontal": False},
        "alpha": 1.0,
    })
    clip["scale"] = {"x": float(start_scale), "y": float(start_scale)}
    common_kfs = seg.setdefault("common_keyframes", [])
    _set_keyframe_prop(common_kfs, "KFTypeScaleX", t0, start_scale, t1, end_scale)

    if start_x is not None and end_x is not None:
        clip.setdefault("transform", {})["x"] = float(start_x)
        _set_keyframe_prop(common_kfs, "KFTypePositionX", t0, start_x, t1, end_x)
    if start_y is not None and end_y is not None:
        clip.setdefault("transform", {})["y"] = float(start_y)
        _set_keyframe_prop(common_kfs, "KFTypePositionY", t0, start_y, t1, end_y)

    _save_draft(proj_dir, dc)
    return (
        f"Added zoom keyframe {start_scale}->{end_scale} "
        f"(t={t0}..{t1}) to seg[{segment_index}] in '{project_name}'"
    )


@mcp.tool()
def add_video_effect(
    project_name: str,
    effect_name: str,
    timeline_start_sec: float,
    duration_sec: float = 0.5,
) -> str:
    """Add a template CapCut v191 video effect segment to an effect track."""
    tpl = VIDEO_EFFECT_TEMPLATES.get(effect_name)
    if tpl is None:
        available = ", ".join(sorted(VIDEO_EFFECT_TEMPLATES.keys()))
        raise ValueError(f"Unknown video effect '{effect_name}'. Available: {available}")

    proj_dir, dc = _load_draft(project_name)
    fx_id = _new_id()
    dc.setdefault("materials", {}).setdefault("video_effects", []).append({
        "id": fx_id,
        "effect_id": tpl["effect_id"],
        "resource_id": tpl["effect_id"],
        "name": effect_name,
        "type": "video_effect",
        "sub_type": 0,
        "bind_segment_id": "",
        "transparent_params": "",
        "path": _resolve_effect_path(tpl["path"], tpl["effect_id"]),
        "value": 1.0,
        "category_id": tpl["category_id"],
        "category_name": tpl["category_name"],
        "platform": "all",
        "apply_target_type": tpl["apply_target_type"],
        "source_platform": 1,
        "version": "",
        "item_effect_type": 0,
        "adjust_params": tpl["adjust_params"],
        "time_range": None,
        "formula_id": "",
        "apply_time_range": None,
        "render_index": tpl["render_index"],
        "track_render_index": 0,
        "common_keyframes": [],
        "request_id": "",
        "algorithm_artifact_path": "",
        "disable_effect_faces": [],
        "covering_relation_change": 0,
        "enable_mask": True,
        "effect_mask": [],
        "enable_video_mask_stroke": True,
        "enable_video_mask_shadow": True,
        "aigc_current_artifact_path": "",
        "aigc_current_artifact_cnt": 0,
        "aigc_current_artifact_freeze_time": -1,
        "aigc_current_artifact_freeze_progress": 0.0,
        "sdk_extra": "",
    })

    t_start_us = int(round(timeline_start_sec * US))
    t_dur_us = int(round(duration_sec * US))
    seg = _build_segment(
        material_id=fx_id,
        source_timerange=None,
        target_start_us=t_start_us,
        target_duration_us=t_dur_us,
        extra_material_refs=[],
        speed=1.0,
        volume=1.0,
        clip=None,
        uniform_scale=None,
        render_index=11000,
        track_render_index=2,
        enable_lut=False,
        enable_adjust=False,
        enable_hsl=False,
        enable_adjust_mask=False,
        hdr_settings=None,
    )

    track, _ = _get_free_track_for_range(dc, "effect", t_start_us, t_dur_us, min_slot=0)
    track["segments"].append(seg)
    track["segments"].sort(key=lambda s: s["target_timerange"]["start"])

    _update_duration(dc)
    _save_draft(proj_dir, dc)
    return f"Added video effect '{effect_name}' at {timeline_start_sec}s ({duration_sec}s) to '{project_name}'"


@mcp.tool()
def add_preset_sfx(
    project_name: str,
    timeline_start_sec: float,
    duration_sec: float = 0.6,
    volume: float = 0.6,
    sfx_index: int = 0,
) -> str:
    """Insert an existing .aac preset/combination SFX onto a secondary audio track."""
    candidates: list[str] = []
    if PRESET_COMBINATION_DIR.is_dir():
        candidates.extend(sorted(glob.glob(str(PRESET_COMBINATION_DIR / "*.aac"))))
    tornados_comb = CAPCUT_DRAFTS_DIR / "Tornados Fantasma Shorts" / "Resources" / "combination"
    if tornados_comb.is_dir():
        candidates.extend(sorted(glob.glob(str(tornados_comb / "*.aac"))))

    if not candidates:
        return "No preset .aac SFX files found on disk."

    sfx_path = candidates[sfx_index % len(candidates)]
    return add_audio_clip(
        project_name=project_name,
        file_path=sfx_path,
        source_start_sec=0.0,
        duration_sec=duration_sec,
        timeline_start_sec=timeline_start_sec,
        speed=1.0,
        volume=volume,
        file_duration_sec=max(duration_sec, 1.0),
        track_slot=1,
        auto_free_track=True,
    )


def _set_keyframe_points(
    common_keyframes: list[dict[str, Any]],
    prop_type: str,
    points: list[tuple[int, float, str, float]],
) -> None:
    """Replace property_type in common_keyframes with timed points (time_offset_us, value, curve, ease)."""
    common_keyframes[:] = [kf for kf in common_keyframes if kf.get("property_type") != prop_type]
    kf_list: list[dict[str, Any]] = []
    n = len(points)
    for i, (t_us, val, curve, ease) in enumerate(points):
        left_x = 0.0
        right_x = 0.0
        if curve == "FreeCurveInOut":
            if i > 0:
                left_x = -float(round((t_us - points[i - 1][0]) * ease))
            if i < n - 1:
                right_x = float(round((points[i + 1][0] - t_us) * ease))
        kf_list.append({
            "id": _new_id(),
            "curveType": curve,
            "time_offset": int(t_us),
            "left_control": {"x": left_x, "y": 0.0},
            "right_control": {"x": right_x, "y": 0.0},
            "values": [float(val)],
            "string_value": "",
            "graphID": "",
        })
    common_keyframes.append({
        "id": _new_id(),
        "material_id": "",
        "property_type": prop_type,
        "keyframe_list": kf_list,
    })


def _ensure_clip_dict(seg: dict[str, Any], default_scale: float = 3.2) -> dict[str, Any]:
    return seg.setdefault("clip", {
        "scale": {"x": default_scale, "y": default_scale},
        "rotation": 0.0,
        "rotation3d": [],
        "transform": {"x": 0.0, "y": 0.0},
        "flip": {"vertical": False, "horizontal": False},
        "alpha": 1.0,
    })


@mcp.tool()
def set_custom_keyframes(
    project_name: str,
    segment_index: int,
    property_type: str,
    points: list[dict[str, Any]],
) -> str:
    """Set arbitrary source-timed keyframes on a Track 0 video segment.

    Each point dict accepts {"progress": 0.0..1.0, "value": float, "curve": "Line"|"FreeCurveInOut", "ease": 0.42}
    or explicit "time_offset_us".
    """
    if not points:
        raise ValueError("points list cannot be empty")
    proj_dir, dc = _load_draft(project_name)
    segs = _get_or_create_track(dc, "video", slot=0).get("segments", [])
    if segment_index < 0 or segment_index >= len(segs):
        raise IndexError(f"segment_index {segment_index} out of range (0..{len(segs) - 1})")

    seg = segs[segment_index]
    src = seg.get("source_timerange") or {"start": 0, "duration": seg["target_timerange"]["duration"]}
    t0 = int(src["start"])
    src_dur = int(src["duration"])

    resolved: list[tuple[int, float, str, float]] = []
    for p in points:
        if "time_offset_us" in p:
            t_us = int(p["time_offset_us"])
        else:
            prog = max(0.0, min(1.0, float(p.get("progress", 0.0))))
            t_us = t0 + int(round(prog * src_dur))
        resolved.append((
            t_us,
            float(p["value"]),
            str(p.get("curve", "FreeCurveInOut")),
            float(p.get("ease", 0.42)),
        ))
    resolved.sort(key=lambda item: item[0])

    clip = _ensure_clip_dict(seg)
    v0 = resolved[0][1]
    if property_type == "KFTypeScaleX":
        clip["scale"] = {"x": v0, "y": v0}
    elif property_type == "KFTypePositionX":
        clip.setdefault("transform", {})["x"] = v0
    elif property_type == "KFTypePositionY":
        clip.setdefault("transform", {})["y"] = v0
    elif property_type == "KFTypeRotation":
        clip["rotation"] = v0

    _set_keyframe_points(seg.setdefault("common_keyframes", []), property_type, resolved)
    _save_draft(proj_dir, dc)
    return f"Set {len(resolved)} keyframes for {property_type} on seg[{segment_index}] in '{project_name}'"


@mcp.tool()
def add_keyframe_animation(
    project_name: str,
    segment_index: int,
    preset: str = "punch_zoom_drift",
    start_scale: float = 3.2,
    end_scale: float = 3.65,
    start_x: float | None = None,
    end_x: float | None = None,
    start_y: float | None = None,
    end_y: float | None = None,
    bounce_overshoot: float = 0.25,
    punch_ratio: float = 0.14,
    pulse_count: int = 3,
) -> str:
    """Apply expressive pro keyframe curves (slow, fast, punch_zoom_drift, bounce, beat_pulse, pan, shake)."""
    proj_dir, dc = _load_draft(project_name)
    segs = _get_or_create_track(dc, "video", slot=0).get("segments", [])
    if segment_index < 0 or segment_index >= len(segs):
        raise IndexError(f"segment_index {segment_index} out of range (0..{len(segs) - 1})")

    seg = segs[segment_index]
    src = seg.get("source_timerange") or {"start": 0, "duration": seg["target_timerange"]["duration"]}
    t0 = int(src["start"])
    src_dur = int(src["duration"])
    t1 = t0 + src_dur
    pr = max(0.05, min(0.6, punch_ratio))
    t_punch = t0 + int(round(src_dur * pr))

    clip = _ensure_clip_dict(seg, start_scale)
    common_kfs = seg.setdefault("common_keyframes", [])
    base_x = float(start_x if start_x is not None else clip.get("transform", {}).get("x", 0.0))
    base_y = float(start_y if start_y is not None else clip.get("transform", {}).get("y", 0.0))

    if preset in ("slow_zoom_in", "slow_zoom_out"):
        clip["scale"] = {"x": start_scale, "y": start_scale}
        _set_keyframe_points(common_kfs, "KFTypeScaleX", [
            (t0, start_scale, "FreeCurveInOut", 0.42),
            (t1, end_scale, "FreeCurveInOut", 0.42),
        ])
    elif preset in ("fast_zoom_in", "fast_zoom_out"):
        clip["scale"] = {"x": start_scale, "y": start_scale}
        _set_keyframe_points(common_kfs, "KFTypeScaleX", [
            (t0, start_scale, "FreeCurveInOut", 0.48),
            (t_punch, end_scale, "FreeCurveInOut", 0.48),
            (t1, end_scale, "Line", 0.0),
        ])
    elif preset == "punch_zoom_drift":
        mid_scale = start_scale + (end_scale - start_scale) * 0.80
        clip["scale"] = {"x": start_scale, "y": start_scale}
        _set_keyframe_points(common_kfs, "KFTypeScaleX", [
            (t0, start_scale, "FreeCurveInOut", 0.42),
            (t_punch, mid_scale, "FreeCurveInOut", 0.42),
            (t1, end_scale, "FreeCurveInOut", 0.42),
        ])
    elif preset in ("bounce_zoom_in", "bounce_zoom_out"):
        direction = 1.0 if end_scale >= start_scale else -1.0
        over = end_scale + direction * abs(bounce_overshoot)
        under = end_scale - direction * abs(bounce_overshoot) * 0.25
        t_a = t0 + int(round(src_dur * 0.16))
        t_b = t0 + int(round(src_dur * 0.30))
        t_c = t0 + int(round(src_dur * 0.45))
        clip["scale"] = {"x": start_scale, "y": start_scale}
        _set_keyframe_points(common_kfs, "KFTypeScaleX", [
            (t0, start_scale, "FreeCurveInOut", 0.45),
            (t_a, over, "FreeCurveInOut", 0.45),
            (t_b, under, "FreeCurveInOut", 0.45),
            (t_c, end_scale, "FreeCurveInOut", 0.42),
            (t1, end_scale, "Line", 0.0),
        ])
    elif preset == "beat_pulse":
        pulses = max(2, min(8, pulse_count))
        pts: list[tuple[int, float, str, float]] = []
        step_span = src_dur / pulses
        for i in range(pulses):
            ts = t0 + int(round(i * step_span))
            tp = min(t1 - 1, ts + int(round(step_span * 0.22)))
            frac0 = i / pulses
            frac1 = (i + 1) / pulses
            v0 = start_scale + (end_scale - start_scale) * frac0
            v1 = start_scale + (end_scale - start_scale) * frac1
            pts.append((ts, v0, "FreeCurveInOut", 0.45))
            pts.append((tp, v1, "FreeCurveInOut", 0.45))
        pts.append((t1, end_scale, "Line", 0.0))
        clip["scale"] = {"x": start_scale, "y": start_scale}
        _set_keyframe_points(common_kfs, "KFTypeScaleX", pts)
    elif preset == "pan_smooth":
        clip["scale"] = {"x": start_scale, "y": start_scale}
        if abs(end_scale - start_scale) > 1e-4:
            _set_keyframe_points(common_kfs, "KFTypeScaleX", [
                (t0, start_scale, "FreeCurveInOut", 0.42),
                (t1, end_scale, "FreeCurveInOut", 0.42),
            ])
    elif preset == "shake_impact":
        clip["scale"] = {"x": start_scale, "y": start_scale}
        shake_us = min(src_dur, int(round(0.28 * seg.get("speed", 1.0) * US)))
        offsets = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
        xs = [base_x, base_x + 0.05, base_x - 0.05, base_x + 0.03, base_x - 0.02, base_x]
        ys = [base_y, base_y - 0.04, base_y + 0.04, base_y - 0.02, base_y + 0.02, base_y]
        rots = [0.0, 2.2, -2.0, 1.4, -0.8, 0.0]
        _set_keyframe_points(common_kfs, "KFTypePositionX", [
            (t0 + int(round(o * shake_us)), val, "FreeCurveInOut", 0.35) for o, val in zip(offsets, xs)
        ] + ([(t1, base_x, "Line", 0.0)] if shake_us < src_dur else []))
        _set_keyframe_points(common_kfs, "KFTypePositionY", [
            (t0 + int(round(o * shake_us)), val, "FreeCurveInOut", 0.35) for o, val in zip(offsets, ys)
        ] + ([(t1, base_y, "Line", 0.0)] if shake_us < src_dur else []))
        _set_keyframe_points(common_kfs, "KFTypeRotation", [
            (t0 + int(round(o * shake_us)), val, "FreeCurveInOut", 0.35) for o, val in zip(offsets, rots)
        ] + ([(t1, 0.0, "Line", 0.0)] if shake_us < src_dur else []))
        if abs(end_scale - start_scale) > 1e-4:
            _set_keyframe_points(common_kfs, "KFTypeScaleX", [
                (t0, start_scale, "FreeCurveInOut", 0.42),
                (t_punch, end_scale, "FreeCurveInOut", 0.42),
                (t1, end_scale, "Line", 0.0),
            ])
    else:
        available = "slow_zoom_in, slow_zoom_out, fast_zoom_in, fast_zoom_out, punch_zoom_drift, bounce_zoom_in, bounce_zoom_out, beat_pulse, pan_smooth, shake_impact"
        raise ValueError(f"Unknown preset '{preset}'. Available: {available}")

    if start_x is not None and end_x is not None and preset != "shake_impact":
        clip.setdefault("transform", {})["x"] = float(start_x)
        _set_keyframe_points(common_kfs, "KFTypePositionX", [
            (t0, start_x, "FreeCurveInOut", 0.42),
            (t1, end_x, "FreeCurveInOut", 0.42),
        ])
    if start_y is not None and end_y is not None and preset != "shake_impact":
        clip.setdefault("transform", {})["y"] = float(start_y)
        _set_keyframe_points(common_kfs, "KFTypePositionY", [
            (t0, start_y, "FreeCurveInOut", 0.42),
            (t1, end_y, "FreeCurveInOut", 0.42),
        ])

    _save_draft(proj_dir, dc)
    return f"Applied keyframe preset '{preset}' ({start_scale}->{end_scale}) to seg[{segment_index}] in '{project_name}'"


@mcp.tool()
def add_sfx_from_library(
    project_name: str,
    sfx_name: str,
    timeline_start_sec: float,
    duration_sec: float = 0.6,
    volume: float = 0.55,
    track_slot: int = 1,
) -> str:
    """Insert a named local SFX from LOCAL_SFX_LIBRARY (woosh, swish, pop, alarm, tada, bone_crack, etc.)."""
    sfx_path = LOCAL_SFX_LIBRARY.get(sfx_name.lower())
    if sfx_path and os.path.exists(sfx_path):
        info = probe_media(sfx_path)
        file_dur = max(0.5, float(info.get("duration_sec", duration_sec)))
        use_dur = min(duration_sec, file_dur)
        return add_audio_clip(
            project_name=project_name,
            file_path=sfx_path,
            source_start_sec=0.0,
            duration_sec=use_dur,
            timeline_start_sec=timeline_start_sec,
            speed=1.0,
            volume=volume,
            file_duration_sec=file_dur,
            track_slot=track_slot,
            auto_free_track=True,
        )
    return add_preset_sfx(project_name, timeline_start_sec, duration_sec=duration_sec, volume=volume)


@mcp.tool()
def add_background_music(
    project_name: str,
    file_path: str,
    timeline_start_sec: float = 0.0,
    duration_sec: float = 30.0,
    volume: float = 0.18,
    fade_in_sec: float = 0.5,
    fade_out_sec: float = 1.2,
    track_slot: int = 2,
) -> str:
    """Add a background music track with CapCut audio_fades material linked to extra_material_refs."""
    info = probe_media(file_path)
    file_dur = max(duration_sec, float(info.get("duration_sec", duration_sec)))
    add_audio_clip(
        project_name=project_name,
        file_path=file_path,
        source_start_sec=0.0,
        duration_sec=duration_sec,
        timeline_start_sec=timeline_start_sec,
        speed=1.0,
        volume=volume,
        file_duration_sec=file_dur,
        track_slot=track_slot,
    )
    proj_dir, dc = _load_draft(project_name)
    track = _get_or_create_track(dc, "audio", slot=track_slot)
    t_start_us = int(round(timeline_start_sec * US))
    seg = next((s for s in track["segments"] if s["target_timerange"]["start"] == t_start_us), None)
    if seg is not None:
        fade_id = _new_id()
        dc.setdefault("materials", {}).setdefault("audio_fades", []).append({
            "id": fade_id,
            "type": "audio_fade",
            "fade_type": 0,
            "fade_in_duration": int(round(fade_in_sec * US)),
            "fade_out_duration": int(round(fade_out_sec * US)),
        })
        seg.setdefault("extra_material_refs", []).append(fade_id)
        _save_draft(proj_dir, dc)
    return (
        f"Added background music '{Path(file_path).name}' at {timeline_start_sec}s "
        f"({duration_sec}s, vol={volume}, fade={fade_in_sec}s/{fade_out_sec}s)"
    )


@mcp.tool()
def clear_track(project_name: str, track_type: str, slot: int = 0) -> str:
    """Remove all segments from a given track type and slot."""
    proj_dir, dc = _load_draft(project_name)
    matching = [t for t in dc.get("tracks", []) if t.get("type") == track_type]
    if slot < 0 or slot >= len(matching):
        return f"Track {track_type}[{slot}] does not exist in '{project_name}'"
    removed = len(matching[slot].get("segments", []))
    matching[slot]["segments"] = []
    _update_duration(dc)
    _save_draft(proj_dir, dc)
    return f"Cleared {removed} segments from {track_type}[{slot}] in '{project_name}'"


@mcp.tool()
def delete_segment(project_name: str, track_type: str, segment_index: int, slot: int = 0) -> str:
    """Delete a single segment by index from a given track type and slot."""
    proj_dir, dc = _load_draft(project_name)
    matching = [t for t in dc.get("tracks", []) if t.get("type") == track_type]
    if slot < 0 or slot >= len(matching):
        raise IndexError(f"Track {track_type}[{slot}] does not exist in '{project_name}'")
    segs = matching[slot].get("segments", [])
    if segment_index < 0 or segment_index >= len(segs):
        raise IndexError(f"segment_index {segment_index} out of range (0..{len(segs) - 1})")
    segs.pop(segment_index)
    _update_duration(dc)
    _save_draft(proj_dir, dc)
    return f"Deleted segment[{segment_index}] from {track_type}[{slot}] in '{project_name}'"


@mcp.tool()
def update_segment_transform(
    project_name: str,
    segment_index: int,
    scale: float | None = None,
    transform_x: float | None = None,
    transform_y: float | None = None,
    rotation: float | None = None,
    speed: float | None = None,
    volume: float | None = None,
) -> str:
    """Update transform, scale, rotation, speed, or volume on an existing Track 0 video segment."""
    proj_dir, dc = _load_draft(project_name)
    segs = _get_or_create_track(dc, "video", slot=0).get("segments", [])
    if segment_index < 0 or segment_index >= len(segs):
        raise IndexError(f"segment_index {segment_index} out of range (0..{len(segs) - 1})")
    seg = segs[segment_index]
    clip = _ensure_clip_dict(seg)

    if scale is not None:
        clip["scale"] = {"x": float(scale), "y": float(scale)}
    if transform_x is not None:
        clip.setdefault("transform", {})["x"] = float(transform_x)
    if transform_y is not None:
        clip.setdefault("transform", {})["y"] = float(transform_y)
    if rotation is not None:
        clip["rotation"] = float(rotation)
    if volume is not None:
        seg["volume"] = float(volume)
        if volume > 0:
            seg["last_nonzero_volume"] = float(volume)
    if speed is not None and speed > 0:
        old_speed = float(seg.get("speed", 1.0))
        seg["speed"] = float(speed)
        if seg.get("source_timerange"):
            seg["source_timerange"]["duration"] = int(round(seg["target_timerange"]["duration"] * speed))
        spd_ids = {s["id"]: s for s in dc.get("materials", {}).get("speeds", [])}
        for ref in seg.get("extra_material_refs", []):
            if ref in spd_ids:
                spd_ids[ref]["speed"] = float(speed)
                break
        if old_speed != speed and seg.get("common_keyframes"):
            src_start = seg["source_timerange"]["start"] if seg.get("source_timerange") else 0
            new_end = src_start + (seg["source_timerange"]["duration"] if seg.get("source_timerange") else seg["target_timerange"]["duration"])
            for kf in seg["common_keyframes"]:
                if kf.get("keyframe_list"):
                    kf["keyframe_list"][-1]["time_offset"] = new_end

    _save_draft(proj_dir, dc)
    return f"Updated transform/params on video seg[{segment_index}] in '{project_name}'"


@mcp.tool()
def delete_project(project_name: str) -> str:
    """Delete a CapCut Desktop project folder and remove its entry from root_meta_info.json."""
    proj_dir = CAPCUT_DRAFTS_DIR / project_name
    fold_path = str(proj_dir).replace("\\", "/")
    if proj_dir.exists():
        shutil.rmtree(proj_dir, ignore_errors=True)
    root_meta_path = CAPCUT_DRAFTS_DIR / "root_meta_info.json"
    if root_meta_path.exists():
        with open(root_meta_path, "r", encoding="utf-8") as f:
            rm = json.load(f)
        rm["all_draft_store"] = [
            item for item in rm.get("all_draft_store", [])
            if item.get("draft_name") != project_name and item.get("draft_fold_path") != fold_path
        ]
        with open(root_meta_path, "w", encoding="utf-8") as f:
            json.dump(rm, f, ensure_ascii=False)
    return f"Deleted CapCut project '{project_name}'"


@mcp.tool()
def validate_project(project_name: str) -> dict[str, Any]:
    """Validate CapCut v191 timeline sync, video continuity, source ranges, IDs, and layer conflicts."""
    proj_dir, dc = _load_draft(project_name)
    mem = _validate_draft_dict(dc)
    errors = list(mem["errors"])
    warnings = list(mem["warnings"])

    locked = (proj_dir / ".locked").exists()
    if locked:
        warnings.append(".locked file exists (CapCut may have the project open)")

    root_dc_path = proj_dir / "draft_content.json"
    main_tl_id = _get_main_timeline_id(proj_dir, dc)
    tl_dc_path = proj_dir / "Timelines" / main_tl_id / "draft_content.json"
    if not tl_dc_path.is_file():
        errors.append(f"Missing timeline file: {tl_dc_path}")
    elif root_dc_path.read_bytes() != tl_dc_path.read_bytes():
        errors.append("Root draft_content.json differs from Timelines/<main_timeline_id>/draft_content.json")

    return {
        "project": project_name,
        "valid": len(errors) == 0,
        "locked": locked,
        "main_timeline_id": main_tl_id,
        "duration_sec": round(dc.get("duration", 0) / US, 3),
        "errors": errors,
        "warnings": warnings,
        "layer_conflicts": mem["layer_conflicts"],
        "duplicate_ids": mem["duplicate_ids"],
    }


@mcp.tool()
def inspect_project(project_name: str) -> dict[str, Any]:
    """Return a structured summary of tracks, video cuts, keyframes, transitions, and texts in a project."""
    proj_dir, dc = _load_draft(project_name)
    mats = dc.get("materials", {})
    vid_mats = {v["id"]: v for v in mats.get("videos", [])}
    txt_mats = {t["id"]: t for t in mats.get("texts", [])}
    trans_mats = {t["id"]: t for t in mats.get("transitions", [])}

    tracks_summary = []
    for idx, tr in enumerate(dc.get("tracks", [])):
        segs_info = []
        for si, s in enumerate(tr.get("segments", [])):
            tt = s.get("target_timerange", {})
            entry: dict[str, Any] = {
                "idx": si,
                "start_s": round(tt.get("start", 0) / US, 3),
                "dur_s": round(tt.get("duration", 0) / US, 3),
            }
            if tr.get("type") == "video":
                vm = vid_mats.get(s.get("material_id"), {})
                st = s.get("source_timerange") or {}
                clip = s.get("clip") or {}
                entry.update({
                    "file": Path(vm.get("path", "")).name,
                    "src_start_s": round(st.get("start", 0) / US, 3),
                    "speed": s.get("speed", 1.0),
                    "scale": clip.get("scale", {}).get("x", 1.0),
                    "keyframes": [k.get("property_type") for k in s.get("common_keyframes", [])],
                    "transitions": [trans_mats[r]["name"] for r in s.get("extra_material_refs", []) if r in trans_mats],
                })
            elif tr.get("type") == "text":
                tm = txt_mats.get(s.get("material_id"), {})
                try:
                    txt_val = json.loads(tm.get("content", "{}")).get("text", "")
                except Exception:
                    txt_val = ""
                entry["text"] = txt_val
                entry["y"] = (s.get("clip") or {}).get("transform", {}).get("y", 0.0)
            segs_info.append(entry)
        tracks_summary.append({"track_idx": idx, "type": tr.get("type"), "count": len(segs_info), "segments": segs_info})

    return {
        "project": project_name,
        "canvas": dc.get("canvas_config"),
        "fps": dc.get("fps"),
        "duration_sec": round(dc.get("duration", 0) / US, 3),
        "locked": (proj_dir / ".locked").exists(),
        "tracks": tracks_summary,
    }


@mcp.tool()
def probe_media(file_path: str) -> dict[str, Any]:
    """Probe duration, resolution, fps, and audio presence of a media file using ffprobe."""
    abs_path = _norm_path(file_path)
    out = subprocess.check_output(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration,size:stream=codec_type,width,height,r_frame_rate", "-of", "json", abs_path],
        text=True,
    )
    info = json.loads(out)
    vstream = next((s for s in info.get("streams", []) if s.get("codec_type") == "video"), None)
    astream = next((s for s in info.get("streams", []) if s.get("codec_type") == "audio"), None)
    fps = 0.0
    if vstream and vstream.get("r_frame_rate") and "/" in vstream["r_frame_rate"]:
        num, den = vstream["r_frame_rate"].split("/")
        if float(den) > 0:
            fps = round(float(num) / float(den), 3)
    return {
        "path": abs_path,
        "duration_sec": round(float(info["format"]["duration"]), 3),
        "file_size_mb": round(int(info["format"].get("size", 0)) / (1024 * 1024), 2),
        "width": int(vstream["width"]) if vstream else 0,
        "height": int(vstream["height"]) if vstream else 0,
        "fps": fps,
        "has_audio": astream is not None,
    }


@mcp.tool()
def extract_frame(file_path: str, timestamp_sec: float, output_path: str) -> str:
    """Extract a single frame at timestamp_sec from a video file using ffmpeg."""
    abs_in = _norm_path(file_path)
    out_p = Path(output_path)
    out_p.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["ffmpeg", "-y", "-ss", f"{max(0.0, timestamp_sec):.3f}", "-i", abs_in, "-frames:v", "1", "-q:v", "2", str(out_p)],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return str(out_p)


@mcp.tool()
def extract_contact_sheet(
    file_path: str,
    start_sec: float = 0.0,
    end_sec: float = 0.0,
    cols: int = 4,
    rows: int = 4,
    output_path: str = "",
) -> str:
    """Extract a labeled contact sheet grid across [start_sec, end_sec] so the agent can inspect footage."""
    meta = probe_media(file_path)
    dur = float(meta["duration_sec"])
    s0 = max(0.0, start_sec)
    s1 = dur if end_sec <= s0 else min(dur, end_sec)
    count = max(1, cols * rows)
    cell_w, cell_h = 320, 180
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (12, 12, 16))
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype(FONT_NUNITO, 18) if os.path.exists(FONT_NUNITO) else ImageFont.load_default()
    except Exception:
        font = ImageFont.load_default()

    with tempfile.TemporaryDirectory() as tmpd:
        for idx in range(count):
            t = s0 + (s1 - s0) * (idx + 0.5) / count
            frame_p = Path(tmpd) / f"f_{idx}.jpg"
            extract_frame(file_path, t, str(frame_p))
            if frame_p.exists():
                im = Image.open(frame_p).convert("RGB").resize((cell_w, cell_h), Image.Resampling.LANCZOS)
                r, c = divmod(idx, cols)
                x0, y0 = c * cell_w, r * cell_h
                sheet.paste(im, (x0, y0))
                draw.rectangle([x0 + 4, y0 + 4, x0 + 82, y0 + 28], fill=(0, 0, 0))
                draw.text((x0 + 8, y0 + 6), f"{t:.1f}s", fill=(255, 220, 60), font=font)

    out_p = Path(output_path) if output_path else Path(tempfile.gettempdir()) / f"sheet_{Path(file_path).stem}.jpg"
    out_p.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_p, quality=90)
    return str(out_p)


def _eval_keyframes_at(seg: dict[str, Any], src_t_us: int) -> tuple[float, float, float, float]:
    clip = seg.get("clip") or {}
    scale = float(clip.get("scale", {}).get("x", 1.0))
    tx = float(clip.get("transform", {}).get("x", 0.0))
    ty = float(clip.get("transform", {}).get("y", 0.0))
    rot = float(clip.get("rotation", 0.0))

    def _interp(kf_list: list[dict[str, Any]], default_val: float) -> float:
        if not kf_list:
            return default_val
        pts = sorted(kf_list, key=lambda p: p["time_offset"])
        if src_t_us <= pts[0]["time_offset"]:
            return float(pts[0]["values"][0])
        if src_t_us >= pts[-1]["time_offset"]:
            return float(pts[-1]["values"][0])
        for a, b in zip(pts, pts[1:]):
            t_a, t_b = a["time_offset"], b["time_offset"]
            if t_a <= src_t_us <= t_b:
                if t_b == t_a:
                    return float(b["values"][0])
                u = (src_t_us - t_a) / (t_b - t_a)
                if a.get("curveType") == "FreeCurveInOut":
                    u = u * u * (3.0 - 2.0 * u)
                v_a, v_b = float(a["values"][0]), float(b["values"][0])
                return v_a + (v_b - v_a) * u
        return default_val

    for kf in seg.get("common_keyframes", []):
        pt = kf.get("property_type")
        kfl = kf.get("keyframe_list", [])
        if pt == "KFTypeScaleX":
            scale = _interp(kfl, scale)
        elif pt == "KFTypePositionX":
            tx = _interp(kfl, tx)
        elif pt == "KFTypePositionY":
            ty = _interp(kfl, ty)
        elif pt == "KFTypeRotation":
            rot = _interp(kfl, rot)
    return scale, tx, ty, rot


def _draw_styled_text_on_canvas(
    canvas: Image.Image,
    tm: dict[str, Any],
    seg: dict[str, Any],
    width: int,
    height: int,
) -> None:
    try:
        cdata = json.loads(tm.get("content", "{}"))
    except Exception:
        return
    text = cdata.get("text", "")
    if not text:
        return
    styles = cdata.get("styles") or []
    clip = seg.get("clip") or {}
    tx = float(clip.get("transform", {}).get("x", 0.0))
    ty = float(clip.get("transform", {}).get("y", 0.0))
    draw = ImageDraw.Draw(canvas)
    scale_factor = width / 1080.0

    # Build per-character (color, font_path, size)
    char_styles: list[tuple[tuple[int, int, int], str, float]] = [
        ((255, 255, 255), FONT_NUNITO, 13.5) for _ in text
    ]
    for st in styles:
        r0, r1 = st.get("range", [0, len(text)])
        col_f = st.get("fill", {}).get("content", {}).get("solid", {}).get("color", [1.0, 1.0, 1.0])
        rgb = tuple(max(0, min(255, int(round(c * 255)))) for c in col_f[:3])
        fpath = st.get("font", {}).get("path", "") or FONT_NUNITO
        fsize = float(st.get("size", 13.5))
        for idx in range(max(0, r0), min(len(text), r1)):
            char_styles[idx] = (rgb, fpath, fsize)

    def _load_font(fp: str, capcut_size: float) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
        px = max(14, int(round(capcut_size * 4.2 * scale_factor)))
        for cand in (fp, FONT_NUNITO, FONT_BURBANK):
            if cand and os.path.exists(cand):
                try:
                    return ImageFont.truetype(cand, px)
                except Exception:
                    pass
        return ImageFont.load_default()

    # Split into explicit lines and wrap lines wider than 82% of canvas width
    max_line_w = width * 0.84
    lines_chars: list[list[tuple[str, tuple[int, int, int], str, float]]] = []
    pos = 0
    for raw_line in text.split("\n"):
        words = raw_line.split(" ")
        cur_line: list[tuple[str, tuple[int, int, int], str, float]] = []
        for wi, word in enumerate(words):
            chunk_items = []
            for ch in word:
                c_rgb, c_fp, c_sz = char_styles[min(pos, len(char_styles) - 1)]
                chunk_items.append((ch, c_rgb, c_fp, c_sz))
                pos += 1
            if wi < len(words) - 1:
                c_rgb, c_fp, c_sz = char_styles[min(pos, len(char_styles) - 1)]
                chunk_items.append((" ", c_rgb, c_fp, c_sz))
                pos += 1
            test_str = "".join(x[0] for x in cur_line + chunk_items)
            rep_fp = (chunk_items[0][2] if chunk_items else FONT_NUNITO)
            rep_sz = (chunk_items[0][3] if chunk_items else 13.5)
            fnt = _load_font(rep_fp, rep_sz)
            bbox = draw.textbbox((0, 0), test_str, font=fnt)
            if cur_line and (bbox[2] - bbox[0]) > max_line_w:
                lines_chars.append(cur_line)
                cur_line = chunk_items
            else:
                cur_line.extend(chunk_items)
        if cur_line or not raw_line:
            lines_chars.append(cur_line)
        pos += 1  # account for '\n'

    line_heights = []
    line_widths = []
    for litems in lines_chars:
        if not litems:
            line_heights.append(int(20 * scale_factor))
            line_widths.append(0)
            continue
        lw = 0
        lh = 0
        i = 0
        while i < len(litems):
            j = i + 1
            while j < len(litems) and litems[j][1:] == litems[i][1:]:
                j += 1
            seg_txt = "".join(x[0] for x in litems[i:j])
            fnt = _load_font(litems[i][2], litems[i][3])
            bb = draw.textbbox((0, 0), seg_txt, font=fnt)
            lw += bb[2] - bb[0]
            lh = max(lh, bb[3] - bb[1])
            i = j
        line_widths.append(lw)
        line_heights.append(max(lh, int(24 * scale_factor)))

    total_h = sum(line_heights) + max(0, len(line_heights) - 1) * int(8 * scale_factor)
    center_x = width * (0.5 + tx * 0.5)
    center_y = height * (0.5 - ty * 0.5)
    cur_y = center_y - total_h / 2.0

    for litems, lw, lh in zip(lines_chars, line_widths, line_heights):
        cur_x = center_x - lw / 2.0
        i = 0
        while i < len(litems):
            j = i + 1
            while j < len(litems) and litems[j][1:] == litems[i][1:]:
                j += 1
            seg_txt = "".join(x[0] for x in litems[i:j])
            rgb, fp, sz = litems[i][1], litems[i][2], litems[i][3]
            fnt = _load_font(fp, sz)
            sw = max(2, int(round(4 * scale_factor)))
            draw.text((cur_x, cur_y), seg_txt, font=fnt, fill=rgb, stroke_width=sw, stroke_fill=(0, 0, 0))
            bb = draw.textbbox((0, 0), seg_txt, font=fnt)
            cur_x += bb[2] - bb[0]
            i = j
        cur_y += lh + int(8 * scale_factor)


@mcp.tool()
def preview_project_frame(
    project_name: str,
    timestamp_sec: float,
    output_path: str,
    width: int = 540,
    height: int = 960,
) -> str:
    """Render an accurate 9:16 preview of what CapCut shows at timestamp_sec (crop, scale, keyframes, texts)."""
    _, dc = _load_draft(project_name)
    t_us = int(round(max(0.0, timestamp_sec) * US))
    mats = dc.get("materials", {})
    vid_mats = {v["id"]: v for v in mats.get("videos", [])}
    txt_mats = {t["id"]: t for t in mats.get("texts", [])}

    canvas = Image.new("RGB", (width, height), (0, 0, 0))
    vtracks = [t for t in dc.get("tracks", []) if t.get("type") == "video"]
    active_vseg = None
    if vtracks:
        for s in vtracks[0].get("segments", []):
            tr = s["target_timerange"]
            if tr["start"] <= t_us < tr["start"] + tr["duration"]:
                active_vseg = s
                break

    if active_vseg is not None:
        vmat = vid_mats.get(active_vseg["material_id"], {})
        vpath = vmat.get("path", "")
        src = active_vseg.get("source_timerange") or {"start": 0, "duration": active_vseg["target_timerange"]["duration"]}
        speed = float(active_vseg.get("speed", 1.0))
        rel_t_us = t_us - active_vseg["target_timerange"]["start"]
        src_t_us = int(round(src["start"] + rel_t_us * speed))
        scale, tx, ty, rot = _eval_keyframes_at(active_vseg, src_t_us)

        if vpath and os.path.exists(vpath):
            with tempfile.TemporaryDirectory() as tmpd:
                raw_f = Path(tmpd) / "raw.jpg"
                extract_frame(vpath, src_t_us / US, str(raw_f))
                if raw_f.exists():
                    im = Image.open(raw_f).convert("RGB")
                    fit_w = max(1, int(round(width * scale)))
                    fit_h = max(1, int(round(fit_w * im.height / im.width)))
                    im = im.resize((fit_w, fit_h), Image.Resampling.LANCZOS)
                    if abs(rot) > 0.01:
                        im = im.rotate(-rot, expand=True, resample=Image.Resampling.BICUBIC)
                    cx = width / 2.0 + tx * (width / 2.0)
                    cy = height / 2.0 - ty * (height / 2.0)
                    canvas.paste(im, (int(round(cx - im.width / 2.0)), int(round(cy - im.height / 2.0))))

    for tr in dc.get("tracks", []):
        if tr.get("type") == "text":
            for s in tr.get("segments", []):
                tt = s["target_timerange"]
                if tt["start"] <= t_us < tt["start"] + tt["duration"]:
                    tm = txt_mats.get(s.get("material_id"))
                    if tm:
                        _draw_styled_text_on_canvas(canvas, tm, s, width, height)

    out_p = Path(output_path)
    out_p.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_p, quality=92)
    return str(out_p)


@mcp.tool()
def render_project_storyboard(
    project_name: str,
    timestamps_sec: list[float],
    output_path: str,
    cols: int = 4,
) -> str:
    """Render a multi-frame 9:16 storyboard grid of a CapCut project for full visual verification."""
    if not timestamps_sec:
        raise ValueError("timestamps_sec cannot be empty")
    panel_w, panel_h = 360, 640
    rows = math.ceil(len(timestamps_sec) / cols)
    board = Image.new("RGB", (cols * panel_w, rows * panel_h), (10, 10, 14))
    draw = ImageDraw.Draw(board)
    try:
        font = ImageFont.truetype(FONT_NUNITO, 22) if os.path.exists(FONT_NUNITO) else ImageFont.load_default()
    except Exception:
        font = ImageFont.load_default()

    with tempfile.TemporaryDirectory() as tmpd:
        for idx, ts in enumerate(timestamps_sec):
            panel_p = Path(tmpd) / f"p_{idx}.jpg"
            preview_project_frame(project_name, ts, str(panel_p), width=panel_w, height=panel_h)
            im = Image.open(panel_p).convert("RGB")
            r, c = divmod(idx, cols)
            x0, y0 = c * panel_w, r * panel_h
            board.paste(im, (x0, y0))
            draw.rectangle([x0 + 6, y0 + 6, x0 + 96, y0 + 36], fill=(0, 0, 0))
            draw.text((x0 + 12, y0 + 8), f"{ts:.2f}s", fill=(255, 225, 70), font=font)

    out_p = Path(output_path)
    out_p.parent.mkdir(parents=True, exist_ok=True)
    board.save(out_p, quality=90)
    return str(out_p)


@mcp.tool()
def apply_source_captions(
    project_name: str,
    captions: list[dict[str, Any]],
    video_segment_index: int | None = None,
    highlight_color: str = "yellow",
    transform_y: float = -0.56,
    font_size: float = 13.5,
) -> str:
    """Remap source-timed captions onto timeline speed-adjusted segments with word-by-word timing."""
    if not captions:
        return "No captions provided."

    _, dc = _load_draft(project_name)
    vtracks = [t for t in dc.get("tracks", []) if t.get("type") == "video"]
    if not vtracks:
        raise ValueError(f"Project '{project_name}' has no video track.")

    vsegs = vtracks[0].get("segments", [])
    if video_segment_index is not None:
        if video_segment_index < 0 or video_segment_index >= len(vsegs):
            raise IndexError(f"video_segment_index {video_segment_index} out of range (0..{len(vsegs) - 1})")
        target_segs = [vsegs[video_segment_index]]
    else:
        target_segs = list(vsegs)

    added = 0
    for seg in target_segs:
        src = seg.get("source_timerange")
        tgt = seg.get("target_timerange")
        if not src or not tgt:
            continue
        speed = Fraction(str(seg.get("speed", 1.0)))
        if speed <= 0:
            continue
        src_start = int(src["start"])
        src_end = src_start + int(src["duration"])
        tgt_start = int(tgt["start"])
        tgt_end = tgt_start + int(tgt["duration"])

        for cap in captions:
            c_start_us = int(round(float(cap["start_sec"]) * US))
            c_end_us = int(round(float(cap["end_sec"]) * US))
            if c_end_us <= c_start_us:
                continue
            left = max(c_start_us, src_start)
            right = min(c_end_us, src_end)
            if left >= right:
                continue

            mapped_start = max(tgt_start, tgt_start + int((Fraction(left - src_start) / speed)))
            mapped_end = min(tgt_end, tgt_start + int((Fraction(right - src_start) / speed)))
            mapped_dur = mapped_end - mapped_start
            if mapped_dur <= 50_000:
                continue

            add_kinior_subtitle(
                project_name=project_name,
                text=str(cap["text"]),
                target_start_us=mapped_start,
                target_duration_us=mapped_dur,
                highlight_words=cap.get("highlight_words"),
                highlight_color=str(cap.get("highlight_color", highlight_color)),
                transform_y=transform_y,
                font_size=font_size,
                is_top_hook=False,
            )
            added += 1

    return f"Applied {added} source-remapped caption segments to '{project_name}'"


@mcp.tool()
def apply_edit_plan(
    project_name: str,
    operations: list[dict[str, Any]],
    dry_run: bool = False,
) -> dict[str, Any]:
    """Execute a batch of CapCut operations atomically with pre-snapshot rollback and final validation."""
    proj_dir, dc = _load_draft(project_name)
    main_tl_id = _get_main_timeline_id(proj_dir, dc)

    backup_files: dict[Path, bytes | None] = {}
    tracked_paths = [
        proj_dir / "draft_content.json",
        proj_dir / "draft_content.json.bak",
        proj_dir / "template-2.tmp",
        proj_dir / "draft_meta_info.json",
        proj_dir / "Timelines" / main_tl_id / "draft_content.json",
        proj_dir / "Timelines" / main_tl_id / "draft_content.json.bak",
        proj_dir / "Timelines" / main_tl_id / "template-2.tmp",
        CAPCUT_DRAFTS_DIR / "root_meta_info.json",
    ]
    for p in tracked_paths:
        backup_files[p] = p.read_bytes() if p.is_file() else None

    def _restore_snapshot() -> None:
        for p, data in backup_files.items():
            if data is not None:
                p.parent.mkdir(parents=True, exist_ok=True)
                p.write_bytes(data)

    dispatch = {
        "add_video_clip": add_video_clip,
        "add_audio_clip": add_audio_clip,
        "add_keyframe_animation": add_keyframe_animation,
        "set_custom_keyframes": set_custom_keyframes,
        "add_transition": add_transition,
        "add_video_effect": add_video_effect,
        "add_kinior_top_hook": add_kinior_top_hook,
        "add_kinior_subtitle": add_kinior_subtitle,
        "add_sfx_from_library": add_sfx_from_library,
        "add_background_music": add_background_music,
        "apply_source_captions": apply_source_captions,
        "update_segment_transform": update_segment_transform,
        "clear_track": clear_track,
    }

    applied = 0
    results: list[str] = []
    try:
        for idx, op in enumerate(operations):
            op_name = op.get("op")
            fn = dispatch.get(op_name or "")
            if fn is None:
                raise ValueError(f"Operation[{idx}] unknown op '{op_name}'")
            params = dict(op.get("params") or {})
            params["project_name"] = project_name
            res = fn(**params)
            results.append(str(res))
            applied += 1

        val = validate_project(project_name)
        if not val["valid"]:
            raise ValueError(f"Validation failed: {val['errors']}")
        summary = inspect_project(project_name)

        if dry_run:
            _restore_snapshot()
        return {
            "ok": True,
            "dry_run": dry_run,
            "applied": applied,
            "results": results,
            "validation": val,
            "summary": summary,
        }
    except Exception as exc:
        _restore_snapshot()
        return {
            "ok": False,
            "dry_run": dry_run,
            "rolled_back": True,
            "applied_before_error": applied,
            "error": str(exc),
        }


if __name__ == "__main__":
    mcp.run()
