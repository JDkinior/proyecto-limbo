---
name: concat-video-editor
description: >-
  Edición automatizada de video local usando Concat v0.2.13 y su servidor MCP
  nativo (`concat.exe --mcp`). Utiliza este skill cuando el usuario solicite
  editar videos, añadir subtítulos estilo Kinior Labs, hacer cortes, aplicar
  transiciones/efectos, generar QA visual o exportar clips con Concat.
---

# Concat Video Editor Skill

Este skill controla el editor de video **Concat** (`C:\Program Files\Concat\concat.exe`, v0.2.13) a través de su servidor MCP nativo (`--mcp auto` o `--mcp headless`) y el puente Python [`tools/concat_mcp/client.py`](../../tools/concat_mcp/client.py).

## Conexión MCP
- Configurado en `C:\Users\degkp\.gemini\antigravity\mcp_config.json` bajo `"concat"` con `["--mcp", "auto"]`.
- Para automatización por scripts (`produce_short.py`), `ConcatMCPClient` lanza `concat.exe --mcp headless` por stdio (NDJSON JSON-RPC 2.0) y ejecuta `initialize` → `tools/call`.
- **Unidades en Concat (crítico)**:
  - **Tiempos y duraciones en timeline**: segundos (`float`).
  - **Posiciones de keyframes (`at`)**: fracción `0.0` a `1.0` dentro del clip.
  - **`offsetY` de títulos/subtítulos**: fracción del alto del frame (`0.0` = centro; **negativo = arriba**, **positivo = abajo**).
  - **`fontSize` de títulos**: fracción del alto del frame (p. ej. `0.065` = ~125 px en 1080×1920).

## Preset Visual Kinior Labs (Verificado con `GXYQ5dNts4I`)
- **Formato**: `1080×1920` (9:16), `60 fps`, `sdr`.
- **Renderizador RGBA 2x (`tools/concat_mcp/kinior_gfx.py`)**:
  - **Top Hook (primeros ~3.5s, tercio superior)**:
    - Bloque **alineado a la izquierda** (forma L):
      - Línea 1: `Burbank Big Condensed` (`Burbank Big Condensed Black.otf`), blanco `#FFFFFF`, más compacta.
      - Línea 2: `Edo SZ` (`edosz.ttf`), acento `#FF5A26`, **~1.35x–1.45x más grande y dominante**, solapada hacia arriba.
    - Fondo de **brocha negra irregular** (dry-brush deshilachado), **sin contorno burbuja grueso**.
  - **Subtítulos Karaoke (tercio inferior seguro, ~73%–81.5% vertical)**:
    - `Montserrat Black` (`tools/concat_mcp/assets/fonts/Montserrat-Black.ttf`), bloque de 2 líneas **alineado a la izquierda**.
    - **Tamaño variable por palabra** alineado por línea base (conectores pequeños `~0.68x`, palabras clave/inicio `~1.16x`).
    - **Sin contorno negro grueso** (solo sombra suave).
    - **Palabra activa** en caja amarilla sólida (`#FFD835`) con texto oscuro (`#1A1A1A`); palabra clave/inicio en amarillo (`#FFD835`); resto en blanco (`#FFFFFF`).
- **Transiciones y Efectos (`effects_list`)**:
  - `"Zoom recto"` → `concat.zoom-transition`
  - `"Cambio con zoom"` → `concat.zoom-blur-transition`
  - `"Sacudida y cambio"` → `concat.whip-pan`
  - `"Woosh"` → `concat.slide`
  - `"Flash"` → `concat.flash-transition`
  - `"Glitch"` → `concat.glitch-transition`
- **Audio (3 pistas)**:
  - Track voz: `volume: 1.0`
  - Track SFX (`LOCAL_SFX_LIBRARY`): `volume: 0.55`
  - Track música (opcional): `volume: 0.16` con `fadeIn: 0.4`, `fadeOut: 1.0`.

## Flujo de Trabajo Estándar
1. `project_create` (`location`, `name`, `video: {width: 1080, height: 1920, rateNum: 60, rateDen: 1}`).
2. `edit_apply` con `op: "addFont"` para registrar las fuentes Kinior.
3. `media_import` para cada clip de video, `voiceover.mp3`, SFX y música.
4. `clip_add` + `clip_frame` (`"fill"`) + `clip_update` (`muted: true` en gameplay, `transitionIn`, `volume` en audio) + `keyframe_set` (`scale` punch-in).
5. `title_add` + `title_style_words` para Top Hook y subtítulos Kinior.
6. `project_save` para persistir el proyecto editable.
7. **QA Visual obligatorio**: `preview_frame` en 8 instantes clave → `storyboard_qa.png` e inspección con `read_file`.
8. `export_start` + `export_wait` para renderizar el `.mp4` final.
