---
name: producir-short-limbo
description: >-
  Orquestador integral para producir Shorts/Reels completos de Proyecto Limbo
  a partir de una idea: redacta el guion (kinior-devlog-shorts), genera la voz
  en off neuronal con timestamps (edge-tts), graba los clips sincronizados en
  Godot (grabar-escena-limbo) con zona segura 9:16 y monta/exporta el proyecto
  en Concat (concat.exe --mcp).
---

# Producir Short Completo — Proyecto Limbo

Usa esta skill cuando el usuario te dé una idea para crear un Short/Reel completo (guion + voz + grabación + edición en Concat).

## Flujo de Producción en 4 Pasos

1. **Guion y `brief.json` (metodología `kinior-devlog-shorts`):**
   - Lee `.agents/skills/kinior-devlog-shorts/SKILL.md` y `.agents/skills/grabar-escena-limbo/SKILL.md`.
   - Escribe el guion respetando los 4 pilares (gancho en Frame 0, personificación del Vivo y el Fantasma, causa-efecto, cierre/loop).
   - Divide el guion en `beats` (cada beat = 1 toma de cámara + 1 frase corta de locución) y guarda un `brief.json` en `scratch/` o `tools/short_producer/examples/`.

2. **Reglas de Encuadre 9:16 y Herramientas de Shorts:**
   - Usa `v_offset: -0.22`, `auto_frame_vertical: true` y `safe_zone_guard: true` (activos por defecto en `produce_short.py`) para que el personaje quede en la **zona dorada** (`22%`–`64%` vertical), nunca tapado por los subtítulos (`offsetY: +0.26` en Concat) ni por el top hook (`offsetY: -0.31` / `-0.24` en Concat).
   - Para caídas rápidas (como Ground Pound), usa distancias más amplias (`6.2`–`6.8` m) y ángulos ligeramente picados.
   - Puedes usar herramientas nativas del juego en cada beat:
     - `"realm_view": "auto" | "vivo" | "fantasma"`
     - `"camera": {"mode": "game_static", "static_pos": [...], "static_rot": [...], "static_pitch_deg": -12}` o `"game_follow"`.

3. **Ejecutar la tubería automática:**
   ```powershell
   python tools/short_producer/produce_short.py --brief <ruta_brief.json> --export
   ```
   Esto genera:
   - `productions/<timestamp>_<slug>/voiceover.mp3` y `voice_timing.json`
   - `productions/<timestamp>_<slug>/clips/*.mp4` y `manifest.json`
   - `productions/<timestamp>_<slug>/concat_project/` (proyecto editable en Concat con clips, transiciones, voz, SFX, música, top hook y subtítulos sincronizados)
   - `productions/<timestamp>_<slug>/storyboard_qa.png`
   - `productions/<timestamp>_<slug>/<slug>_final.mp4` (si se pasa `--export`)

4. **Control de Calidad Visual (obligatorio):**
   - Abre `storyboard_qa.png` con `read_file` y verifica:
     - Top hook legible en la parte superior y subtítulos en la parte inferior sin cortar al personaje.
     - El personaje está centrado y visible en toda la acción (incluyendo saltos y caídas).
     - Cero UI/HUD no deseada (cuando `hide_ui: true`).
   - Si algún beat quedó mal encuadrado o se quiere re-editar solo Concat sin re-grabar Godot, ajusta el `brief.json` y usa `--skip-record`.
