---
name: grabar-escena-limbo
description: >-
  Director y grabador automático de escenas en Proyecto Limbo. Úsalo cuando el
  usuario pida grabar una escena, mecánica, animación o interfaz (por ejemplo:
  "graba la mecánica de salto", "graba las animaciones de movimiento") para
  generar clips naturales listos para editar en Shorts/Reels.
---

# Grabador Automático de Escenas — Proyecto Limbo

Este skill guía al agente para actuar como **director de cámara y jugador de prueba autónomo**, generando clips `.mp4` limpios y naturales sin intervención manual.

## 1. Reglas de Dirección

1. **Interfaz oculta por defecto (`"hide_ui": true`):**
   - Oculta controles táctiles, botón de pausa, FPS y guías 9:16.
   - **Excepción:** Si la petición trata explícitamente sobre la interfaz, HUD o menús, establece `"hide_ui": false`.
2. **Sujeto siempre centrado:**
   - `recorder_runner.gd` apunta `DirectorCamera.look_at()` al centro suavizado del personaje (`target_height_offset` ~`0.55`–`0.65`) con amortiguación separada en `XZ` (`~9.0`) y `Y` (`~5.5`) para que los saltos se sientan vivos sin perder el encuadre.
3. **Variedad de ángulos y paneos naturales:**
   - Divide la grabación en **3 a 5 tomas** cortas (`2.8`–`4.0` s) mostrando distintas variantes de la mecánica (ej. salto normal, doble salto, dive, ground pound + súper rebote).
   - Alterna modos de cámara:
     - `orbit_pan`: órbita suave (`yaw_start` -> `yaw_end`, `pitch_start` -> `pitch_end`, `distance_start` -> `distance_end`) con easing `sine_in_out`.
     - `follow`: seguimiento dinámico con deriva suave de ángulo.
     - `static_track`: cámara anclada en `anchor_offset` que hace paneo siguiendo al personaje pasar.
     - `dolly`: desplazamiento lineal de `offset_start` a `offset_end`.
   - Mantén `handheld_sway` sutil (`0.02`–`0.03`) para que no parezca una cámara robótica.
4. **Formato por defecto:** `9:16` (`1080x1920`, `60` fps) para Shorts/Reels, o `16:9` (`1920x1080`) si se pide formato horizontal.

## 2. Presets Disponibles

En `tools/scene_recorder/presets/`:
- `salto_vivo.json`: Salto normal en perfil con paneo, doble salto en órbita, salto + dive en seguimiento, y ground pound + súper rebote en ángulo heroico.
- `movimiento_vivo.json`: Caminar a correr frontal, derrape/cambio de dirección en plano fijo con paneo, y embate + reposo en órbita.

## 3. Flujo de Trabajo para Nuevas Peticiones

1. **Inspecciona la escena y la mecánica:** Verifica en el `.tscn` una posición segura de spawn (`reset_position`) y qué acciones (`mover_*`, `saltar`, `interactuar`, `cambiar_personaje`) activan la mecánica.
   - Nota: En `jugador.gd`, `interactuar` en el aire ejecuta **Dive** si hay dirección de movimiento, o **Ground Pound** si no hay movimiento activo.
2. **Crea el plan JSON:** Usa un preset existente o crea un plan personalizado (en `scratch/` o `tools/scene_recorder/presets/`).
3. **Ejecuta la grabación:**
   ```bash
   python tools/scene_recorder/record_scene.py --preset salto_vivo
   # o con un plan personalizado:
   python tools/scene_recorder/record_scene.py --plan scratch/mi_plan.json --aspect 9:16
   ```
4. **Verifica visualmente las miniaturas:**
   - Revisa `recordings/<timestamp>_<nombre>/thumbs/*.png` con `read_file` para confirmar que:
     - El personaje está centrado y bien iluminado.
     - La acción es clara y el encuadre es limpio.
     - No hay elementos de UI visibles (cuando `hide_ui: true`).
5. **Entrega los resultados:** Reporta la ruta de cada `clip_XX_*.mp4`, `preview_reel.mp4` y `manifest.json`.
