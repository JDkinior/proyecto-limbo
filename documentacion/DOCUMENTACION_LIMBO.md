# Documentación Completa del Proyecto Limbo

**Versión Actual:** `1.0.37` (Build Code `38`)  
**Motor:** Godot Engine 4.7 Mobile / Desktop  
**Última Actualización:** 22 de Diciembre de 2026  

# Documentación Central y GDD - Proyecto Limbo

## 📌 Documento de Diseño de Juego (GDD Oficial)
Para el documento detallado y completo de diseño de mecánicas, niveles y narrativa, consultar:
- **[GDD_PROYECTO_LIMBO.md](file:///c:/Users/degkp/Documents/Proyectos/proyecto-limbo/documentacion/GDD_PROYECTO_LIMBO.md)**: Visión general, pilares, historia en 6 actos, bestiario, jefes y hoja de ruta.
- **[DISENO_NIVELES.md](file:///c:/Users/degkp/Documents/Proyectos/proyecto-limbo/documentacion/DISENO_NIVELES.md)**: Fichas técnicas de los 12 niveles en 6 zonas, actos, checklists y tareas del Hito M1.
- **Tablero de Desarrollo (Trello):** [Kanban Proyecto Limbo](https://trello.com/b/LcyBmqEC/kanban-proyecto-limbo) (Tablero privado con clasificación por etiquetas de Gameplay, Niveles, Peligros, Audio y Sistemas).

### 🎮 Resumen de Identidad y Mecánicas Asimétricas
Proyecto Limbo es un juego de plataformas 3D cooperativo asimétrico desarrollado en **Godot 4** para dispositivos móviles. La experiencia está orientada tanto a dos jugadores (cooperativo simultáneo) como a un solo jugador (alternancia manual por tramos con seguimiento automático y sin teletransporte).

| Característica | Jugador Vivo | Fantasma |
| :--- | :--- | :--- |
| **Color UI / Shader** | Amarillo / Original | Azul espectral con filtro y teñido shader |
| **Visión de Mundo** | Terrestre / Física | Espectral (Filtro azul/cian, plataformas ocultas) |
| **Salto y Movimiento** | Salto acrobático con **doble salto** y pisotón | **Salto largo único** con **planeo sostenido** |
| **Interacción** | Física directa (cajas, botones de presión, manivelas, palancas) | **Aura temporal** (activa plataformas) y **Posesión** |
| **Peligro y Salud** | 1 golpe / caída = reaparición en checkpoint conjunto | 1 golpe / caída = reaparición en checkpoint conjunto |

## 📂 Organización del Proyecto

### Escenas Principales (`.tscn`)
*   **`mundo_pruebas.tscn`**: Escenario sandbox de pruebas con iluminación, islas y spawns.
*   **`Nivel 1 _ El Despertar Separado.tscn`**: Primer nivel de la campaña (Pradera con ruinas, Acto 0 de descenso del Fantasma y encuentro).
*   **`jugador.tscn`**: Escena del personaje Vivo con física terrestre, doble salto y cámara en tercera persona.
*   **`fantasma.tscn`**: Escena del Fantasma con planeo, salto largo, halo de Aura y shaders espectrales.
*   **`controles_tactiles.tscn`**: HUD táctil universal con joysticks virtuales, botones de acción y modo Shorts (9:16).

### Scripts de Lógica (`.gd`)
*   **`red_manager.gd`**: Gestión multijugador P2P y LAN UDP, autoridad de red y sincronización RPC.
*   **`jugador.gd`**: Control de movimiento terrestre, doble salto y manipulación de mecanismos físicos.
*   **`fantasma.gd`**: Movimiento espectral, salto largo, planeo suspendido, activación de Aura y posesión de objetos.
*   **`nivel_base.gd`**: Clase base de nivel (`NivelBase`) con ciclo de vida contractual, checkpoints y optimizador de culling.
*   **`catalogo_niveles.gd`**: Registro centralizado de los 12 niveles de la campaña y sus metadatos.

## 🌐 Sistema Multijugador (P2P) y Modo Solitario
1.  **Multijugador:** Host (ID 1) controla al Vivo; Cliente controla al Fantasma. Sincronización continua de transformadas con `MultiplayerSynchronizer` y llamadas `RPC` para estados mecánicos. Reaparición conjunta en el último checkpoint.
2.  **Modo Solitario:** Control manual de un personaje mientras el inactivo sigue por el rastro a 2–3 metros. Al topar con un marcador `PuntoCambio` (bloqueo que requiere facultades del compañero), el seguidor se frena y la interfaz solicita alternar sin teletransportes.

## 🛠 Log de Actualizaciones - Versión 1.0.37 (22 de Diciembre de 2026)

### Implementaciones y Optimizaciones:
*   **Silueta Stencil X-Ray y Animaciones de Personajes (`silueta_stencil_xray.gdshader`, `character_base.gd`, `animacion_personaje_helper.gd`)**:
    *   Nuevo shader `silueta_stencil_xray.gdshader` integrado en `CharacterBase`, junto con mejoras de animaciones y expresiones en `animacion_personaje_helper.gd`, `jugador.gd`, `fantasma.gd` y `test_animaciones_personajes.gd`.
*   **Destello de Astro, Follaje y Optimización Gráfica (`destello_astro_controller.gd`, `destello_astro.gdshader`, `graphics_config_manager.gd`)**:
    *   Nuevo controlador y shader de destello solar/lunar (`destello_astro_controller.gd`, `destello_astro.gdshader`), ajustes en `controlador_entorno_visual.gd`, `generador_pasto.gd` y shaders de árboles (`follaje_viento.gdshader`, `follaje_viento_opaco.gdshader`, `tronco_estilizado.gdshader`).
    *   Ampliación de `graphics_config_manager.gd` y `test_optimizacion_grafica.gd`.
*   **Escenas de Entorno, Menú 3D, Nivel 1 y APK (`ruina_isla.tscn`, `cristales`, `fondo_menu_3d.gd`)**:
    *   Nueva escena `scenes/entorno/estructuras/ruina_isla.tscn`, ajustes en escenas de cristales (`cristal_individual.tscn`, `cristales.tscn`, `cristales_cluster_trio.tscn`, `cristales_formacion_baja.tscn`), `fondo_menu_3d.tscn`/`fondo_menu_3d.gd`, `Nivel 1 _ El Despertar Separado.tscn`, `mapa_grietas_sdf.png.import` y `Proyecto Limbo.apk`.

## 🛠 Log de Actualizaciones - Versión 1.0.36 (21 de Diciembre de 2026)

### Implementaciones y Optimizaciones:
*   **Animaciones Expresivas de Personajes (`animacion_personaje_helper.gd`, `jugador.gd`, `fantasma.gd`, `character_base.gd`, `burbuja_sueno.gdshader`)**:
    *   Ampliación sustancial del helper de animaciones y comportamientos idle/expresivos de Vivo y Fantasma, nuevo shader `burbuja_sueno.gdshader` y suite ampliada en `test_animaciones_personajes.gd`.
*   **Audio Limpio y Mezcla (`generar_sfx_cozy.py`, `audio_manager.gd`, `assets/audio/sfx/`)**:
    *   Regeneración de todo el catálogo SFX sin saturación armónica (filtro high-pass, eliminación de DC, fades de entrada/salida, Karplus-Strong más limpio).
    *   Ajustes de reverb del bus SFX, limiter maestro y volúmenes de ambiente en `AudioManager`.
*   **Cámara en Mecanismos y Sincronización (`manivela_continua.gd`, `torbellino.gd`)**:
    *   Notificación de cámara al activar mecanismos (`notificar_camara_mecanismo_activado`) y sincronización RPC del estado del torbellino corregida.
*   **Entorno**: ajuste en `flores_estilizadas.gdshader`.

## 🛠 Log de Actualizaciones - Versión 1.0.35 (20 de Diciembre de 2026)

### Implementaciones y Optimizaciones:
*   **Ambientación Atmosférica, Shaders Estilo Óleo y Flores (`ambientacion_nivel.gd`, `roca_entorno_oleo.gdshader`, `flores_estilizadas.gdshader`)**:
    *   Nuevo sistema modular de ambientación (`ambientacion_nivel.tscn`, `ambientacion_nivel.gd`, `test_ambientacion_nivel1.gd`) con partículas ambientales (`particula_ambiente_magica.gdshader`), luciérnagas (`luciernaga_magica.gdshader`), musgo (`musgo_estilizado.gdshader`), hojas en suelo (`hojas_suelo_oleo.gdshader`) y roca al óleo (`roca_entorno_oleo.gdshader`).
    *   Nuevos shaders y materiales para flores (`flores_estilizadas.gdshader`, `flores_fisico_mat.tres`, `flores_espiritual_mat.tres`), mejoras en `generador_pasto.gd`, `controlador_entorno_visual.gd`, `optimizador_culling.gd`, `cielo_estilizado_nubes.gdshader` y rocas `.glb`.
*   **Actualización del Plugin Godot AI MCP (`addons/godot_ai/`)**:
    *   Incorporación de `dock_palette.gd`, `status_dot.gd`, `profiler_handler.gd` y mejoras en handlers, clientes y utilidades del servidor MCP.
*   **Nivel 1 y Compilado (`Nivel 1 _ El Despertar Separado.tscn`, `Proyecto Limbo.apk`)**:
    *   Integración de ambientación en Nivel 1 y actualización de `Proyecto Limbo.apk`.

## 🛠 Log de Actualizaciones - Versión 1.0.34 (19 de Diciembre de 2026)

### Implementaciones y Optimizaciones:
*   **Pulido de Audio SFX y `AudioManager` (`audio_manager.gd`, `assets/audio/sfx/`)**:
    *   Regeneración y ajuste de niveles/timbres en todo el catálogo de efectos de sonido (`ambiente`, `coleccionables`, `entorno`, `habilidades`, `mecanismos`, `metas`, `peligros`, `personajes`, `posesion`, `ui`).
    *   Ajustes en `audio_manager.gd` y su integración en `character_base.gd`, `jugador.gd`, `habilidad_aura.gd`, `elemento_interactivo_base.gd`, `arbol_caida_proximidad.gd` e `isla_flotante.gd`.
*   **Mejoras en UI, Menús, Red y Compilado (`menu_inicio.gd`, `controles_tactiles.gd`, `red_manager.gd`)**:
    *   Ajustes en `menu_inicio.tscn`, `menu_inicio.gd`, `fondo_menu_3d.gd`, `controles_tactiles.gd`, `pantalla_resultados.gd`, `transition_manager.gd` y controladores de menú (`menu_amigos_opciones_ctrl.gd`, `menu_matchmaking_ctrl.gd`, `menu_navegacion_ctrl.gd`, `menu_social_ctrl.gd`).
    *   Actualización de `red_manager.gd`, `score_manager.gd`, `rocas.blend` y compilado `Proyecto Limbo.apk`.

## 🛠 Log de Actualizaciones - Versión 1.0.33 (18 de Diciembre de 2026)

### Implementaciones y Optimizaciones:
*   **Sistema Centralizado de Audio (`audio_manager.gd`, `assets/audio/`, `tools/audio/`, `test_audio_manager.gd`)**:
    *   Nuevo gestor global `AudioManager` con catálogo de efectos de sonido en `assets/audio/`, herramientas de generación/procesamiento en `tools/audio/` y suite de pruebas `test_audio_manager.gd`.
    *   Integración de audio reactivo en personajes (`character_base.gd`, `jugador.gd`, `fantasma.gd`, `habilidad_aura.gd`, `habilidad_posesion.gd`), mecanismos (`boton_presion.gd`, `caja_empujable.gd`, `interruptor_aura.gd`, `manivela_continua.gd`, `muro_agrietado.gd`, `palanca_interactiva.gd`, `puerta_interactiva.gd`, `ancla_estasis.gd`), posesión (`canon_espiritual.gd`, `engranaje_espiritual.gd`, `farol_espiritual.gd`), coleccionables/metas (`coleccionable_base.gd`, `gema_espiritual.gd`, `checkpoint.gd`, `goal.gd`), peligros (`boss_espectral.gd`, `enemigo_espectral.gd`, `torbellino.gd`), entorno (`arbol_interactivo.gd`, `arbol_caida_proximidad.gd`, `cristal_interactivo.gd`, `isla_flotante.gd`) y UI (`menu_inicio.gd`, `modo_foto.gd`, `pantalla_resultados.gd`, `transition_manager.gd`).
*   **Modelos 3D, Fuentes Blender y Escenas (`assets/modelos/`, `assets/fuentes_blender/`)**:
    *   Actualización de modelos `.glb` de caminos de rocas, rocas de entorno, pilares, columnas, ruina, coliseo y puerta de roca junto con sus archivos fuente `.blend` y material `m_camino_rocas.tres`.
    *   Actualización de `Nivel 1 _ El Despertar Separado.tscn` y `menu_escena_vivo_3d.tscn`.

## 🛠 Log de Actualizaciones - Versión 1.0.32 (14 de Diciembre de 2026)

### Implementaciones y Optimizaciones:
*   **Optimización Gráfica, Notificaciones Sociales y Core (`graphics_config_manager.gd`, `social_notificaciones_manager.gd`)**:
    *   Nuevo gestor de configuración gráfica (`graphics_config_manager.gd`) con pruebas automatizadas (`test_optimizacion_grafica.gd`).
    *   Nuevo gestor de notificaciones sociales (`social_notificaciones_manager.gd`) y mejoras en `red_manager.gd`, `chat_voz_manager.gd`, `camara_config_manager.gd`, `optimizador_culling.gd`, `nivel_base.gd`, `fps_counter.gd` y `vibration_manager.gd`.
*   **Onboarding, Scroll Táctil Móvil y Menús (`menu_onboarding_ctrl.gd`, `scroll_tactil_mobile.gd`)**:
    *   Nuevo flujo de onboarding (`menu_onboarding_ctrl.gd`, `test_onboarding_y_galeria.gd`) y soporte de scroll táctil móvil (`scroll_tactil_mobile.gd`).
    *   Actualización de `menu_inicio.gd`, `fondo_menu_3d.gd`, `controles_tactiles.gd`, `modo_foto.gd`, `pantalla_resultados.gd`, `transition_manager.gd` y controladores de menú.
*   **Checkpoints, Efectos Visuales y Gameplay (`checkpoint.gd`, `mapa_grietas_sdf.png`, `shaders/efectos/`)**:
    *   Nueva escena y script de checkpoint (`checkpoint.tscn`, `checkpoint.gd`, `test_checkpoint.gd`).
    *   Nuevos shaders de efectos (`shaders/efectos/`), textura SDF de grietas (`mapa_grietas_sdf.png`) y ajustes en `character_base.gd`, `torbellino.gd` y `grietas_espectrales.gdshader`.
*   **Entorno, Follaje Opaco y Niveles (`follaje_viento_opaco.gdshader`, `isla_flotante.gd`, `generador_pasto.gd`)**:
    *   Nuevo shader `follaje_viento_opaco.gdshader`, mejoras en árboles interactivos, cristales, islas flotantes, pasto y plugins de editor.
    *   Actualización de `Nivel 1 _ El Despertar Separado.tscn`, datos de pasto y compilado `Proyecto Limbo.apk`.

## 🛠 Log de Actualizaciones - Versión 1.0.31 (11 de Diciembre de 2026)

### Implementaciones y Optimizaciones:
*   **Menú Principal 3D, Interfaz y Shaders UI (`fondo_menu_3d.gd`, `estilo_menu_limbo.gd`, `menu_inicio.gd`)**:
    *   Nuevo fondo 3D interactivo para el menú principal (`fondo_menu_3d.tscn`, `menu_escena_vivo_3d.tscn`, `menu_escena_fantasma_3d.tscn`) con datos de pasto dedicados y shaders UI (`fondo_menu_rift.gdshader`, `titulo_dorado.gdshader`, `vidrio_hud.gdshader`, `guia_encuadre_3d.gdshader`).
    *   Incorporación de `mapa_niveles_panel.gd`, `menu_social_ctrl.gd`, `aplicador_estilo_fantasma_menu.gd`, `guia_encuadre_3d.gd` y fuentes en `assets/ui/fuentes/`.
    *   Actualización de `controles_tactiles.gd`, `ajuste_control.gd`, `ajuste_hud.gd`, `modo_foto.gd`, `pantalla_resultados.gd` y controladores de menú.
*   **Chat de Voz, Multijugador y Red (`chat_voz_manager.gd`, `eos_manager.gd`, `red_manager.gd`, `amigos_manager.gd`)**:
    *   Nuevo sistema `ChatVozManager` (`chat_voz_manager.gd`) con habilitación de entrada de audio en `project.godot` y permisos de grabación en `export_presets.cfg`.
    *   Mejoras en `eos_manager.gd` (modos de relay configurables `AllowRelays`/`ForceRelays`, `social_lobby`, reintento de login, logs configurables), `lan_discovery.gd`, `score_manager.gd` y suite `test_multijugador.gd`.
*   **Personajes, Shaders y Entorno (`character_base.gd`, `jugador.gd`, `fantasma.gd`, `controlador_entorno_visual.gd`)**:
    *   Actualización de `fantasma.tscn`, `jugador.tscn`, `caja_empujable.tscn`, `habilidad_aura.gd`, `gema_espiritual.gd` y `test_animaciones_personajes.gd`.
    *   Refinamiento integral de shaders en `shaders/characters/`, `shaders/components/` y `shaders/entorno/`.
*   **Plugin Godot AI MCP (`addons/godot_ai/`) y Compilado**:
    *   Actualización del plugin `godot_ai` con nuevos handlers (`animation_bezier.gd`, `audio_interactive.gd`, `multimesh_handler.gd`, `scene_instance_placement.gd`) y utilidades.
    *   Actualización de `Nivel 1 _ El Despertar Separado.tscn`, `pasto_nivel_1___el_despertar_separado_datos.res` y `Proyecto Limbo.apk`.

## 🛠 Log de Actualizaciones - Versión 1.0.30 (7 de Diciembre de 2026)

### Implementaciones y Optimizaciones:
*   **Árboles Interactivos y Caída de Hojas por Proximidad (`arbol_interactivo.gd`, `arbol_caida_proximidad.gd`, `follaje_viento.gdshader`)**:
    *   Nuevos scripts `arbol_interactivo.gd` y `arbol_caida_proximidad.gd` integrados en `arbol_1.tscn`–`arbol_4.tscn`, junto con ajustes en `follaje_viento.gdshader`.
    *   Pruebas automatizadas en `test_arbol_caida_proximidad.gd` y `test_interacciones_choque_y_arbol.gd`.
*   **Cuerpo Espectral del Fantasma y Animaciones (`fantasma_cuerpo.gdshader`, `m_fantasma_cuerpo.tres`, `animacion_personaje_helper.gd`)**:
    *   Nuevo shader y material dedicados para el cuerpo del Fantasma (`fantasma_cuerpo.gdshader`, `m_fantasma_cuerpo.tres`), actualización de `fantasma.glb`, `fantasma.tscn`, `fantasma.gd` y `jugador.gd`.
*   **Entorno, Islas, Pasto y Plugins (`isla_flotante.gd`, `generador_pasto.gd`, `pasto_estilizado.gdshader`)**:
    *   Mejoras en `escultor-islas/plugin.gd`, `pincel-pasto/plugin.gd`, `controlador_entorno_visual.gd`, `test_isla_flotante_caminos.gd` y `test_isla_salud_malla.gd`.
*   **Nivel 1 y Compilado (`Nivel 1 _ El Despertar Separado.tscn`, `Proyecto Limbo.apk`)**:
    *   Actualización de `Nivel 1 _ El Despertar Separado.tscn`, `pasto_nivel_1___el_despertar_separado_datos.res` y `Proyecto Limbo.apk`.

## 🛠 Log de Actualizaciones - Versión 1.0.29 (6 de Diciembre de 2026)

### Implementaciones y Optimizaciones:
*   **Expresiones Faciales y Animaciones de Personajes (`animacion_personaje_helper.gd`, `ojos_parpadeo.gdshader`, `corazon_particula.gdshader`)**:
    *   Nuevo helper modular de animaciones y expresiones (`animacion_personaje_helper.gd`) integrado con `CharacterBase`, `Jugador` y `Fantasma`.
    *   Shaders dedicados para parpadeo de ojos (`ojos_parpadeo.gdshader`) y partículas de corazón (`corazon_particula.gdshader`), actualización de `vivo.glb` y suite de pruebas `test_animaciones_personajes.gd`.
*   **Expresiones Espectrales en Enemigos y Jefe (`expresion_espectral_helper.gd`, `ojos_espectrales.gdshader`, `boca_espectral.gdshader`)**:
    *   Sistema de expresiones faciales dinámicas para `EnemigoEspectral` y `BossEspectral`, con shaders propios para ojos y boca espectrales y pruebas automatizadas en `test_expresiones_enemigos_boss.gd`.
    *   Ajustes en `Nivel 1 _ El Despertar Separado.tscn` y `nivel 2.tscn`.
*   **Pipeline de Edición con Concat MCP y Shorts (`tools/concat_mcp/`, `tools/short_producer/`)**:
    *   Integración de `concat_mcp`, actualización de `generate_voice.py` y `produce_short.py`, y nuevos skills de montaje y revisión en `.agents/skills/`.

## 🛠 Log de Actualizaciones - Versión 1.0.28 (3 de Diciembre de 2026)

### Implementaciones y Optimizaciones:
*   **Sistema de Vegetación, Pincel de Pasto y Shaders Arbóreos (`generador_pasto.gd`, `pasto_estilizado.gdshader`, `plugin.gd`)**:
    *   Mejoras en la generación, edición y almacenamiento de datos de pasto (`recurso_datos_pasto.gd`, `pasto_area.tscn`) y herramientas del plugin `pincel-pasto`.
    *   Nuevos shaders para árboles y hojas (`tronco_estilizado.gdshader`, `hoja_particula.gdshader`), junto con ajustes en `follaje_viento.gdshader` y materiales (`m_arbol_tronco.tres`, `m_follaje_base.tres`, `m_follaje_hojas.tres`, `m_hojas_particula.tres`).
*   **Jefe Espectral, Coliseo y Red (`boss_espectral.gd`, `plataforma_coliseo.gd`, `coliseo_boss.gd`, `red_manager.gd`)**:
    *   Evolución de la lógica de combate del Jefe Espectral, plataformas del coliseo y ampliación de `test_boss_espectral.gd`.
    *   Nuevo script `coliseo_boss.gd`, ajustes en `controlador_entorno_visual.gd` y mejoras en `red_manager.gd`.
*   **Modelos 3D, Fuentes Blender y Escenas de Entorno (`assets/modelos/`, `scenes/entorno/`)**:
    *   Actualización y exportación de modelos `.glb` (árboles de otoño, caminos de rocas, rocas colosales/medianas, faroles, pilares, columnas, `coliseo_boss.glb`, `ruina_isla.glb`, `puerta_roca.glb`) y sus archivos fuente `.blend`.
    *   Actualización de escenas modulares de caminos, rocas y estructuras en `scenes/entorno/`.
*   **Actualización Integral de Niveles (`scenes/levels/`)**:
    *   Sincronización de escenas desde `Nivel 1 _ El Despertar Separado.tscn` hasta `nivel_12_el_encuentro_en_el_limbo.tscn`, `plantilla_nivel.tscn`, `prueba_generador_islas.tscn` y `pasto_nivel_1___el_despertar_separado_datos.res`.

## 🛠 Log de Actualizaciones - Versión 1.0.27 (1 de Diciembre de 2026)

### Implementaciones y Optimizaciones:
*   **Islas Lejanas de Fondo y Salud de Malla en `IslaFlotante` (`islas_lejanas.gd`, `isla_flotante.gd`, `optimizador_culling.gd`)**:
    *   Nuevo sistema de islas lejanas decorativas (`islas_lejanas.tscn`, `islas_lejanas.gdshader`) para profundidad atmosférica del horizonte.
    *   Refactorización y optimización de `isla_flotante.gd` junto con nuevas pruebas de integridad geométrica en `test_isla_salud_malla.gd`.
    *   Ajustes en `optimizador_culling.gd` y limpieza/actualización de `Nivel 1 _ El Despertar Separado.tscn`, `fantasma.tscn`, `jugador.tscn` y `boss_armadura.blend`.
*   **Pipeline de Producción Audiovisual y Skills (`capcut_mcp`, `scene_recorder`, `short_producer`, `remotion`)**:
    *   Ampliación de herramientas de automatización para grabación de escenas (`tools/scene_recorder/`), producción de Shorts (`tools/short_producer/`), servidor MCP de CapCut (`tools/capcut_mcp/server.py`) y composición con Remotion (`remotion/`).
    *   Incorporación de skills en `.agents/skills/` (`grabar-escena-limbo`, `producir-short-limbo`, `remotion-*`) y registro en `skills-lock.json`.

## 🛠 Log de Actualizaciones - Versión 1.0.26 (22 de Noviembre de 2026)

### Implementaciones y Optimizaciones:
*   **Jefe Espectral y Arena del Coliseo (`boss_espectral.gd`, `plataforma_coliseo.gd`, `proyectil_tornado_boss.gd`)**:
    *   Implementación completa del combate contra el Jefe Espectral (`boss_espectral.tscn`) con armadura, proyectiles de tornado (`proyectil_tornado_boss.gd`), plataformas dinámicas de coliseo (`plataforma_coliseo.tscn`) y pruebas automatizadas (`test_boss_espectral.gd`).
    *   Integración de assets 3D en Blender y `.glb` (`boss_armadura`, `boss_espectral`, `coliseo_boss`).
*   **Expansión de Campaña: Niveles 2 al 12 (`catalogo_niveles.gd`, `nivel_base.gd`)**:
    *   Creación y registro de las escenas de campaña desde `nivel 2.tscn` hasta `nivel_12_el_encuentro_en_el_limbo.tscn`, junto con estructuras de entorno en `scenes/entorno/estructuras/` y actualización de `Nivel 1 _ El Despertar Separado.tscn`.
*   **Sistemas Core, Red, Cámara y Personajes (`red_manager.gd`, `camara_config_manager.gd`, `character_base.gd`)**:
    *   Mejoras sustanciales en `CharacterBase`, `Jugador`, `Fantasma`, `habilidad_posesion.gd`, `gamepad_manager.gd`, `camara_config_manager.gd` y `red_manager.gd`.
    *   Ampliación de suites de pruebas (`test_camara_shorts.gd`, `test_movimiento_odyssey.gd`).
*   **Entorno, Vegetación y Shaders (`isla_flotante.gd`, `generador_pasto.gd`, `isla_vivo.gdshader`)**:
    *   Evolución del generador de islas flotantes, sistema de pasto (`recurso_datos_pasto.gd`), shader de nubes (`cielo_estilizado_nubes.gdshader`) y materiales de roca/vórtice.
*   **Peligros, Mecanismos y UI (`torbellino.gd`, `interruptor_aura.gd`, `puerta_interactiva.gd`, `controles_tactiles.gd`)**:
    *   Mejoras en `enemigo_espectral.gd`, `torbellino.gd` (`test_torbellino.gd`), `moneda_vivo.gd`, `interruptor_aura.gd`, `puerta_interactiva.gd` y `elemento_interactivo_base.gd`.
    *   Actualización de interfaz táctil (`controles_tactiles.tscn`), menú de inicio (`menu_inicio.tscn`), modo foto, utilidades en `tools/` y compilado `Proyecto Limbo.apk`.

## 🛠 Log de Actualizaciones - Versión 1.0.25 (11 de Noviembre de 2026)

### Implementaciones y Optimizaciones:
*   **Gamefeel y Dinámicas de Movimiento del Vivo (`jugador.gd`)**:
    *   **Disponibilidad Continua de Dash/Embate**: El botón de acción y habilidad de embate (`puede_accionar = true`) permanece disponible permanentemente en tierra y aire sin bloqueos restrictivos.
    *   **Inclinación Aerodinámica y Dinámica de Carrera**: Inclinación hacia adelante unificada para embate y clavado (`0.42 rad`), con mayor ángulo frontal en carrera rápida (`factor_vel * 0.13`).
    *   **Micro-Squash Elástico en Pisadas**: Incorporación de pulso elástico de impacto en cada paso (`_pulso_paso_vivo`) que deforma y asienta suavemente el cuerpo con rebote vertical (`0.045m`), conservando volumen lateral ensanchado.
    *   **Estructura para Giro 360° en Doble Salto**: Lógica preparada y desacoplada mediante `HABILITAR_GIRO_DOBLE_SALTO`.
*   **Oclusión de Silueta Stencil en Partículas (`character_base.gd`, `jugador.gd`, `enemigo_espectral.gd`)**:
    *   Marcado de máscara stencil (`STENCIL_MODE_CUSTOM`, ref 1) en las partículas de polvo del Vivo y partículas de muerte/agarre de enemigos espectrales.
    *   Render priority ajustada a 20 en el shader de silueta X-Ray para dibujarse con posterioridad y evitar transparencias incorrectas sobre los efectos visuales volumétricos.
*   **Comportamiento Coordinado de Manada en `EnemigoEspectral`**:
    *   **Propagación de Hundimiento en Grupo (`_propagar_hundimiento`)**: Cuando el líder o un miembro de la manada se desvanece por abandono de plataforma o consume un golpe letal, toda la manada conectada se repliega y hunde sincronizadamente en el suelo.
*   **Ajustes de Escena en Nivel 1 ("El Despertar Separado")**:
    *   Saneamiento de propiedades de feedback en instancias de enemigos y actualización de límites del AABB multimesh de pasto.

## 🛠 Log de Actualizaciones - Versión 1.0.24 (10 de Noviembre de 2026)

### Implementaciones y Optimizaciones:
*   **Juice, Feedback Audiovisual y Dinámica de Combate en `EnemigoEspectral`**:
    *   **Feedback Cinemático de Derrota**: Incorporación de hit-stop configurable (`duracion_hit_stop`), temblor de cámara dependiente de distancia (`_sacudir_camara`), ráfagas de partículas con curvas orbitales y escala ascendente de pitch de audio por combo (`ventana_combo`).
    *   **Secuencia de Muerte y Respawn Cinemático del Vivo**: Al sufrir contacto mortal, se activa flash de pantalla rojo, sacudida con zoom dramático de FOV (`fov - 8.0`), compresión/disolución rápida del modelo y reaparición en checkpoint con impulso de rebote vertical (`velocity.y = 4.8`) sin pausa brusca.
    *   **Vulnerabilidad e Intangibilidad Condicionada**: Los espectros solo pueden ser eliminados mediante pisotón o embate cuando están visibles y vulnerables (`ANTICIPANDO_ATAQUE` o revelados en `TANGIBLE_VULNERABLE`).
    *   **Control Anti-Elevación e Histéresis de Plataforma**: Implementación de `_y_objetivo` para prevenir que enemigos apilados ganen altura infinita, y ventana de gracia (`TIEMPO_GRACIA_FUERA_PLATAFORMA = 1.6s`) que evita que se desvanezcan al realizar saltos cortos al borde.
    *   **Fade Paramétrico en Shader (`enemigo_espectral.gdshader`)**: Uniform `fade` integrado para transiciones de disolución y opacidad progresivas sin artefactos de renderizado.
*   **Ajuste y Magnetismo Suave en Pisotón del Jugador Vivo (`jugador.gd`)**:
    *   Atracción ágil exponencial en los ejes X/Z e Y (`lerpf` amortiguado) hacia la coronilla del espectro durante la compresión.
    *   Squash visual adaptativo del Vivo (`escala_y = 0.58`) durante el impacto contra la cabeza del enemigo antes del impulso catapultado.
*   **Actualizaciones de Nivel 1 ("El Despertar Separado")**:
    *   Sincronización de parámetros de enemigos espectrales y datos binarios en `scenes/levels/Nivel 1 _ El Despertar Separado.tscn` y `pasto_nivel_1___el_despertar_separado_datos.res`.

## 🛠 Log de Actualizaciones - Versión 1.0.23 (8 de Noviembre de 2026)

### Implementaciones y Optimizaciones:
*   **Mecánicas Cooperativas y Rebote Asimétrico (`jugador.gd`, `fantasma.gd`, `character_base.gd`)**:
    *   **Rebote Cooperativo de Vivo sobre Fantasma**: Detección dinámica y tolerante de pies de Vivo con la coronilla del Fantasma (`ALTURA_CIMA_FANTASMA`, `ALTURA_PIES_VIVO_LOCAL`). Activa squash & stretch reactivo en el Fantasma (`recibir_pisada_de_companero()`) y catapulta verticalmente a Vivo con impulso amplificado.
    *   **Exclusión de SpringArm para Enemigos Espectrales**: Configuración en `CharacterBase` para ignorar los colisionadores de enemigos en el `SpringArm3D`, evitando tirones y zooms involuntarios de cámara durante el combate.
*   **Mecánica de Pisotón y Gestión de Packs en Enemigos Espectrales (`enemigo_espectral.gd`, `enemigo_espectral.tscn`, `grietas_espectrales.gdshader`)**:
    *   **Impacto Letal por Pisotón (`recibir_impacto_pisoton`)**: Soporte de eliminación tanto en el aire como por colisión física frontal-superior. El enemigo sufre compresión anclada al suelo y se disuelve, liberando un anillo expansivo de partículas de muerte desacoplado del nodo (`reparent`).
    *   **Sincronización de Packs de Spawns**: Formaciones de líderes y clones (`_pack_enemigos`) donde el suelo agrietado y las partículas de brasas espectrales se desvanecen suavemente solo tras la aniquilación de todos los integrantes del grupo.
    *   **Ajuste de Cápsula de Colisión**: Radio de 0.36m y altura de 0.88m optimizados para colisiones precisas y justas.
*   **Optimización de Alto Rendimiento en Vegetación y Pincel de Pasto (`generador_pasto.gd`, `plugin.gd`)**:
    *   **Indexación Espacial Grid (`GRID_CELL_SIZE = 2.0m`)**: Sistema de celdas 2D para búsqueda y borrado instantáneo en radio (`obtener_posiciones_en_radio()`) con coste algorítmico O(1).
    *   **Edición Incremental en Memoria de Buffer**: Escritura directa en `multimesh.buffer` (`PackedFloat32Array`) sin regenerar colecciones de objetos `Transform3D`.
    *   **Snapshots Ligeros de Undo/Redo**: Integración con el plugin de editor para registrar únicamente deltas de instancias en el historial sin saturar la memoria ni congelar la interfaz de Godot.
*   **Regeneración Exclusiva de Decoración en `IslaFlotante`**:
    *   Nuevo método `_solicitar_actualizacion_decoracion()` para refrescar elementos decorativos sin recalcular la malla geométrica ni los colliders de la isla.
    *   Filtrado de pendiente y normal previo a la instanciación de escenas decorativas.

## 🛠 Log de Actualizaciones - Versión 1.0.22 (7 de Noviembre de 2026)

### Implementaciones y Optimizaciones:
*   **Curvatura Procedural de Briznas en Bordes de Islas (`generador_pasto.gd`, `pasto_estilizado.gdshader`)**:
    *   **Cálculo Analítico de Arco Circular**: Incorporación de propiedades configurables `curvar_en_bordes_isla`, `margen_curvatura_borde` (0.72m), `caida_vertical_borde` (0.34m) y `empuje_exterior_borde` (0.16m).
    *   **Codificación en Datos de Instancia**: `GeneradorPasto` calcula la dirección 2D hacia el precipicio y el factor de proximidad al borde en `INSTANCE_CUSTOM.rgb`, permitiendo que el vertex shader doble suavemente las briznas hacia afuera y hacia abajo sin compresión de geometría ni plegados invertidos bajo la superficie.
    *   **Snapping Topográfico Preciso**: Detección de colisión triangular sobre la malla de la isla para asentar las raíces con tolerancia cero milimétrica en aristas pronunciadas.
*   **Borde de Pasto Colgante en Shaders de Islas (`isla_vivo.gdshader`, `isla_fantasma.gdshader`)**:
    *   **Perfil Orgánico Dentado**: Implementación de fleco o faldón de pasto que cae sobre el acantilado superior (`habilitar_borde_pasto_colgante`, `longitud_borde_pasto`, `escala_mechones_borde`).
    *   **Normales Alineadas al Cenit**: Orientación de las normales del borde hacia arriba (`0.0, 1.0, 0.0`) para igualar la iluminación con la superficie superior plana y las briznas 3D, eliminando sombras duras y cortes visuales en la silueta perimetral.
*   **Sincronización Reactiva de Silueta en `IslaFlotante`**:
    *   Detección de modificaciones manuales de silueta (`_silueta_modificada_por_usuario`), refresco de cache de anillos superiores y vértices perimetrales, y notificación a los generadores de pasto en tiempo de diseño.
*   **Actualización del Nivel 1 ("El Despertar Separado")**:
    *   Configuración de parámetros de curvatura en las islas de `Nivel 1 _ El Despertar Separado.tscn` y reempaquetado optimizado del buffer de datos `pasto_nivel_1___el_despertar_separado_datos.res` (5.45 MB).

## 🛠 Log de Actualizaciones - Versión 1.0.21 (7 de Noviembre de 2026)

### Implementaciones y Optimizaciones:
*   **Rediseño Atmosférico Integral y Controlador de Entorno Visual (`controlador_entorno_visual.gd`, `entorno_fantasma.tres`)**:
    *   **Conmutación Dinámica de Planos**: Nuevo nodo `ControladorEntornoVisual` que adapta en tiempo real la iluminación solar, niebla volumétrica y ajustes visuales según la perspectiva activa del personaje (Vivo o Fantasma).
    *   **Cielo Estilizado Procedural**: Shader `cielo_estilizado_nubes.gdshader` y recursos `cielo_vivo_mat.tres` / `cielo_limbo_mat.tres` completamente renovados con horizonte gradual, sol/luna calibrados y capas de nubes estilizadas con movimiento natural.
*   **Shader y Material Exclusivo del Personaje Vivo (`vivo_cuerpo.gdshader`, `m_vivo_cuerpo.tres`, `jugador.tscn`)**:
    *   Shader espacial dedicado para el cuerpo del Vivo con compensación de sombreado suave y preservación de tonos cálidos, logrando total coherencia estética con la nueva atmósfera.
*   **Remodelación de Follaje, Viento y Vegetación Estilizada**:
    *   Actualización de `follaje_viento.gdshader` y árboles (`arbol_1.tscn` a `arbol_4.tscn`) con balanceo armónico del viento.
    *   Calibración de shaders de pasto (`pasto_estilizado.gdshader`, `pasto_fisico_mat.tres`, `pasto_espiritual_mat.tres`) y optimización del generador.
*   **Armonización de Materiales de Islas y Terreno**:
    *   Calibración tonal de `m_isla_hierba.tres`, `m_isla_roca.tres` y `m_isla_roca_pura.tres`. Refinamiento de gradientes y faldón en `isla_vivo.gdshader`.
*   **Actualización Masiva del Nivel 1 y Limpieza de Escenas**:
    *   `Nivel 1 _ El Despertar Separado.tscn` actualizado integralmente con la nueva atmósfera, iluminación, árboles y nuevo horneado de pasto (`pasto_nivel_1___el_despertar_separado_datos.res`).
    *   Sincronización de `plantilla_nivel.tscn` con la nueva arquitectura visual.
    *   Depuración y retiro de la escena sandbox obsoleta `mundo_pruebas.tscn`.
*   **Ajustes de Movimiento y Game Feel**:
    *   Refinamientos en `jugador.gd`, `fantasma.gd` y `character_base.gd` para caídas suaves, transiciones cinemáticas y respuesta física al suelo.

## 🛠 Log de Actualizaciones - Versión 1.0.20 (6 de Noviembre de 2026)

### Implementaciones y Optimizaciones:
*   **Generador y Pincel de Senderos Procedurales en Islas Flotantes (`isla_flotante.gd`, `addons/escultor-islas/plugin.gd`)**:
    *   **Sistema de Caminos de Roca y Tierra**: Integración de senderos en las mallas de las islas (`trazar_camino()`, `limpiar_caminos()`, splines y máscaras de blending).
    *   **Pincel de Caminos en Escultor**: Nuevo modo de dibujo y edición en tiempo real de caminos sobre la superficie poligonal desde el plugin del editor.
    *   **Materiales y Shaders de Terreno**: Nuevos recursos `m_camino_rocas.tres`, `ruido_terreno.tres` y `ruido_terreno_normal.tres`. Actualización de `isla_vivo.gdshader` e `isla_fantasma.gdshader` con triplanar, máscaras y desaturación controlada.
    *   **Suite de Tests de Caminos**: Incorporación de `tests/test_isla_flotante_caminos.gd`.
*   **Modelos 3D y Elementos de Entorno (Cristales, Rocas y Caminos)**:
    *   **Fuentes Blender y GLBs Modulares**: Modelado y exportación de `camino_rocas.blend`, `cristales.blend`, `rocas_entorno.blend`, `rocas_grandes.blend`.
    *   **Clústeres de Cristales Luminosos**: Generación de `cristal_individual.glb`, `cristales_cluster_principal.glb`, `cristales_cluster_trio.glb`, `cristales_formacion_baja.glb` y material emisivo `m_cristal_luminoso.tres`.
    *   **Escenas Reutilizables de Entorno**: Creación de escenas modulares en `scenes/entorno/cristales/` y `scenes/entorno/caminos/`.
*   **Expansión y Optimización Masiva del Nivel 1 ("El Despertar Separado")**:
    *   Enriquecimiento visual con senderos de piedra, nuevos clústeres de cristales y rocas decorativas.
    *   **Compresión de Pasto (-79.5%)**: Optimización y compactación del recurso binario `pasto_nivel_1___el_despertar_separado_datos.res` de 8.20 MB a 1.68 MB manteniendo cobertura y densidad visual completas.
*   **Ajustes en Enemigo Espectral y Escenarios de Prueba**:
    *   Refinamiento de shaders de distorsión espectral (`distorsion_espectral_mat.tres`, `enemigo_espectral.gdshader`, `enemigo_espectral_mat.tres`).
    *   Ampliación de la arena de pruebas `scenes/levels/prueba_enemigos_shorts.tscn` y nuevos casos de prueba en `tests/test_enemigo_espectral.gd`.
*   **Actualización del Addon Godot AI**:
    *   Integración de clientes de IA adicionales (`qoder.gd`, `qoder_cn.gd`, `client_configurator.gd`).
    *   Nuevos controladores para AnimationTree (`animation_tree_handler.gd`), buses de audio (`audio_bus_handler.gd`), constructores de recursos (`resource_builders.gd`) y políticas de resolución UV.

## 🛠 Log de Actualizaciones - Versión 1.0.18 (4 de Noviembre de 2026)

### Implementaciones y Optimizaciones:
*   **Mecánicas de Movimiento Acrobático Estilo Mario Odyssey (jugador.gd, antasma.gd, 	est_movimiento_odyssey.gd)**:
    *   **Ground Pound (Pisotón Aéreo en Vivo)**: Ejecutable en el aire mediante input de agacharse o botón contextual HUD. Realiza una pausa breve en suspensión (DURACION_PAUSA_GROUND_POUND = 0.12s) seguida de una caída vertical acelerada a alta velocidad (-22.0 m/s), impacto squash sísmico en el suelo y una ventana de salto de rebote de alto impulso (VENTANA_SALTO_GROUND_POUND = 0.35s).
    *   **Dive (Zambullida Frontal en Vivo)**: Salto lanzado hacia adelante con impulso horizontal sostenido (FUERZA_HORIZONTAL_DIVE = 8.5 m/s) e impulso vertical (1.8 m/s), encadenable desde el suelo, tras un salto o interrumpiendo un pisotón, con animación de estiramiento y rodamiento de recuperación.
    *   **Planeo Sostenido y Salto Largo en Fantasma**: El Fantasma adquiere una física aérea etérea única con salto largo amplio y planeo continuo sustentado con desaceleración de caída y estela mística.
*   **Peligros y Bestiario Espectral (enemigo_espectral.gd, enemigo_espectral.tscn, shaders dedicados)**:
    *   **Entidad Enemiga Espectral**: Sistema de patrulla, detección de proximidad con estados de alerta y persecución, ondas de choque y peligro de contacto mortal sincronizado en red.
    *   **Shaders de Distorsión y Grietas**: Shaders visuales de refracción (distorsion_espectral.gdshader, distorsion_espectral_prepass.gdshader, grietas_espectrales.gdshader) para materializar el impacto visual de los entes oscuros del Limbo.
    *   **Escena y Suite de Pruebas**: Nivel de demostración prueba_enemigos_shorts.tscn y test automatizado 	est_enemigo_espectral.gd.
*   **Perfeccionamiento del Cañón Espiritual Balístico (canon_espiritual.gd, mira_canon_espiritual.gd)**:
    *   Alineación y encaje volumétrico preciso del Vivo dentro de la recámara cilíndrica del cañón (offset_vertical_canon).
    *   Cálculo en tiempo real de trayectoria parabólica y visualización mediante arco de mira holográfica (mira_canon.gdshader).
    *   Disparo conjunto, eyección con impulso balístico y rotación continua calibrada.
*   **Adaptación de Controles Táctiles (HUD) y Modos de Cámara (controles_tactiles.gd, camara_config_manager.gd)**:
    *   Botones contextuales dinámicos para Ground Pound, Dive, Posesión y Disparo de cañón, sincronizados con vibración háptica y controles táctiles adaptables al formato Shorts (9:16).
*   **Documentación de Diseño Formal (GDD y Diseño de Niveles)**:
    *   Incorporación de las fichas maestras **GDD_PROYECTO_LIMBO.md** y **DISENO_NIVELES.md** cubriendo la hoja de ruta de los 12 niveles, arquetipos de enemigos, narrativa en 6 actos y vinculación al Kanban de Trello.
*   **Herramientas Godot AI y Skills de Devlog**:
    *   Actualización del addon godot_ai (handlers de mutación, rutas y runners) y registro de skills locales para edición de video y devlogs (concat-video-editor, kinior-devlog-shorts).

## 🛠 Log de Actualizaciones - Versión 1.0.17 (20 de Octubre de 2026)

### Implementaciones y Optimizaciones:
*   **Corrección Integral del Ciclo de Posesión y Acabado Visual (`isla_flotante.gd`, `plataforma_taxi.tscn`, `cabeza_fantasma_emergente.gd`, `isla_espectral_poseida.gdshader`)**:
    *   **Ciclo de Estados y Color Normal en Reposo**:
        *   La plataforma poseíble permanece con su material de roca normal (`m_isla_roca.tres`) en estado de reposo (idle), sin verse prematuramente como un objeto espiritual.
        *   Al aproximarse el Fantasma, activa el indicador azul tenue de candidato (`indicador_objeto_poseible.gdshader` vía `material_overlay`).
        *   Únicamente al ser poseída se transmuta al material espiritual azul espectral (`m_isla_espectral_poseida.tres`). Al desposeer, regresa suavemente a su estado y color de roca normal.
    *   **Emergencia Dinámica del Copete/Cabeza y Homogeneidad Visual**:
        *   La cabeza y copete ya no permanecen visibles en reposo: inician ocultos (`scale = Vector3.ZERO`) y emergen con animación elástica suave (`emerger()`) únicamente al entrar en posesión. Al salir, se sumergen de nuevo en la piedra (`ocultar_suave()`).
        *   Se recalibró la escala de la cabeza (factor 0.58) para ajustarse fielmente a las proporciones reales del personaje en el juego y dejar espacio transitable en la cubierta.
        *   Se reexportó la malla con normales de vértice suaves (`NORMAL`), eliminando el corte tosco y logrando que la cabeza y la plataforma compartan exactamente la misma iluminación Fresnel.
        *   Se reajustó la emisión en [`isla_espectral_poseida.gdshader`](file:///c:/Users/degkp/Documents/Proyectos/proyecto-limbo/shaders/components/posesion/isla_espectral_poseida.gdshader) (energía de rim moderada a 0.70) para evitar que el brillo sobreexponga y queme la imagen en blanco por efecto del bloom.
    *   **Reposicionamiento Exterior de los Ojos 3D**:
        *   Se corrigió la profundidad de los ojos en la faceta inclinada frontal (`Z = -2.06`, `Y = -0.32`, inclinación a -28°), garantizando que se ubiquen plenamente por fuera de la superficie de la roca y no hundidos dentro de la geometría.
        *   Los ojos aparecen al poseer y desaparecen al desposeer en sincronía con la cabeza.
    *   **Validación**: Suite `posesion_objetos` 100% aprobada (14/14 tests).

## 🛠 Log de Actualizaciones - Versión 1.0.16 (20 de Octubre de 2026)

### Implementaciones y Optimizaciones:
*   **Rediseño Visual Fiel de Plataforma Poseída (`cabeza_fantasma_emergente.glb`, `ojos_fantasma.glb`, `isla_espectral_poseida.gdshader`, `plataforma_taxi.tscn`)**:
    *   **Diseño Estético Específico (Basado en Arte Conceptual de Referencia)**:
        *   **Cabeza Fantasma Emergente**: Extracción de la geometría superior de la cabeza y copete (mechón curvado hacia atrás) del modelo original `fantasma.glb`. Se modeló un faldón perimetral de transición tangencial suave y redondeado que conecta matemáticamente la base del cuello con la superficie superior plana de la isla a nivel `Y = 0` (`cabeza_fantasma_emergente.glb` / `scenes/components/posesion/cabeza_fantasma_emergente.tscn`).
        *   **Ojos Auténticos del Fantasma**: Extracción directa de la malla 3D de los ojos (`ojos_fantasma.glb` / `ojo_fantasma_malla.glb`) con su silueta de cápsula ovalada y material PBR negro profundo brillante (`m_ojos_fantasma.tres`, rugosidad 0.15, metálico 0.35 y brillo especular). Se ubican en la faceta inclinada frontal de la plataforma conservando la animación reactiva de parpadeo y seguimiento de mirada (`OjosPosesion`).
        *   **Shader y Material Espectral Unificado**: Creación de [`isla_espectral_poseida.gdshader`](file:///c:/Users/degkp/Documents/Proyectos/proyecto-limbo/shaders/components/posesion/isla_espectral_poseida.gdshader) y su recurso [`m_isla_espectral_poseida.tres`](file:///c:/Users/degkp/Documents/Proyectos/proyecto-limbo/assets/materiales/entorno/m_isla_espectral_poseida.tres), reproduciendo la paleta azul eléctrico de alta luminosidad (`#0b57f8` a `#2279fe`), resalte Fresnel en contornos y facetas con cian brillante (`#4fcbfe`) y emisión viva. Tanto el cuerpo de la roca como la cabeza emergente comparten este material monolítico.
    *   **Integración Procedural y Escenas**:
        *   `PlataformaTaxi` y cualquier `IslaFlotante` con `puede_ser_poseida = true` instancian y posicionan automáticamente la cabeza emergente y los ojos frontales, aplicando el shader espectral.
        *   Se actualizó la escena [`plataforma_taxi.tscn`](file:///c:/Users/degkp/Documents/Proyectos/proyecto-limbo/scenes/components/posesion/plataforma_taxi.tscn) y el nivel [`prueba_posesion_shorts.tscn`](file:///c:/Users/degkp/Documents/Proyectos/proyecto-limbo/scenes/levels/prueba_posesion_shorts.tscn).
    *   **Validación de Tests**: Suite automatizada `test_posesion_objetos` 100% aprobada (14/14 tests).

## 🛠 Log de Actualizaciones - Versión 1.0.15 (20 de Octubre de 2026)

### Implementaciones y Optimizaciones:
*   **Plataformas Procedurales Poseíbles y Reemplazo de Bloques Fijos (`isla_flotante.gd`, `plataforma_taxi.gd`, `plataforma_poseible.gd`, `habilidad_posesion.gd`)**:
    *   **Mecánica Polimórfica de Posesión en Islas**: Integración de `TipoComportamiento.POSEIBLE` y la propiedad `@export var puede_ser_poseida: bool` en `IslaFlotante`. Al igual que las plataformas procedurales pueden configurarse como estándar (mundo normal) o espirituales (mundo fantasmal), ahora pueden activarse como poseíbles con un solo interruptor o selector en el inspector.
    *   **Reemplazo de la Geometría Cúbica Rígida**: `PlataformaTaxi` y las plataformas taxi ahora heredan de `IslaFlotante`, sustituyendo los antiguos bloques primitivos `BoxMesh` por geometría 3D procedural estilizada con roca facetada, superficie de pasto y faldón perimetral.
    *   **Integración de Efectos de Posesión y Game Feel**:
        *   Detección de candidatos con shader de resalte azul sutil (`indicador_objeto_poseible.gdshader`).
        *   Ojos expresivos procedurales (`OjosPosesion`) ubicados en el frontal de la isla que reaccionan a la dirección de movimiento y expresan sorpresa al acelerar.
        *   Propulsión de partículas espectrales (`PropulsionEspectral`) y shader translúcido cian con Fresnel (`objeto_poseido.gdshader`).
        *   Control vehicular reactivo en modos `HORIZONTAL`, `VERTICAL`, `HORIZONTAL_Y_VERTICAL` y `RIEL_DIRECCIONAL`, con aceleración turbo mediante el botón de salto y eyección vertical limpia del Fantasma con el botón de aura.
        *   Temporizador de espera tras abandonar la posesión (`tiempo_espera_retorno = 3.5s`) y retorno progresivo a velocidad suave hacia el origen.
    *   **Soporte Universal en `HabilidadPosesion`**: Admite polimórficamente tanto objetos basados en `ObjetoPoseibleBase` como plataformas procedurales `IslaFlotante` en el grupo `"objetos_poseibles"`.
    *   **Batería de Pruebas Unitarias Automatizadas**: Suite `test_posesion_objetos.gd` ampliada a 14/14 tests pasando exitosamente (100% de efectividad).

## 🛠 Log de Actualizaciones - Versión 1.0.14 (19 de Octubre de 2026)

### Implementaciones y Optimizaciones:
* **Sistema de Posesión Espectral de Objetos Estilo Kirby / Mario Odyssey (`habilidad_posesion.gd`, `objeto_poseible_base.gd`, `ojos_posesion.gd`)**:
    * **Picada Espectral y Captura**: El Fantasma se lanza en picada con estela y onda expansiva hacia objetos físicos para poseerlos.
    * **Ojos Expresivos y Shader Translúcido (`ojos_posesion.tscn`, `objeto_poseido.gdshader`)**: Los objetos poseídos adoptan un material azul cian etéreo con Fresnel y brotan dos ojos animados proceduralmente (parpadeo aleatorio, seguimiento de mirada y expresión de sorpresa).
    * **Adaptación Dinámica de Cámara por Objeto**: Cada objeto posee parámetros de cámara dedicados (`distancia_camara_posesion`, `altura_spring_arm_posesion`, `pitch_defecto_posesion`) que se escalan automáticamente si el modo Shorts vertical 9:16 está activo.
* **Catálogo de Objetos Poseíbles (`plataforma_taxi.gd`, `canon_espiritual.gd`, `farol_espiritual.gd`, `engranaje_espiritual.gd`)**:
    * **Plataforma Taxi Espectral**: Vuelo libre horizontal XZ o guiado por riel, con límites de distancia, propulsión mística, balanceo en curvas e inercia fija para que el Vivo viaje firme sin resbalar.
    * **Cañón Espiritual Ancestral**: Control de Pitch y Yaw 3D para calibrar la puntería balística elevada al cielo (+45° por defecto). Integración como mecanismo interactivo estándar:
        * **Activación por Botón de Acción**: El Vivo detecta la recámara a nivel de suelo sin ser succionado involuntariamente; el botón de acción de la interfaz HUD / controles táctiles se activa e ilumina (puede_accionar = true), acompañado de una luz etérea en la recámara (luz_recamara).
        * **Entrada y Disparo Dinámico**: Al pulsar el botón de interactuar/acción, el Vivo entra en el cañón. Desde el interior puede auto-dispararse pulsando de nuevo el botón de acción, salirse saltando, o ser disparado por el Fantasma poseedor con un impulso balístico de 32 m/s.
    * **Farol Espectral Revelador**: Rotación continua de haz místico que activa plataformas secretas.
    * **Engranaje Mecánico Espiritual**: Rueda de piedra para manipular compuertas y puentes interactivos.
* **Cámara Orbital Desbloqueada durante la Posesión**:
    * Control orbital completo de 360° habilitado para el jugador (stick derecho, ratón o arrastre táctil) durante la posesión de cualquier objeto, adaptando suavemente la distancia y altura del brazo de cámara (SpringArm3D).
* **Suite de Pruebas y Escenario para Shorts (	ests/test_posesion_objetos.gd, scenes/levels/prueba_posesion_shorts.tscn)**:
    * Batería completa de 8 pruebas unitarias automatizadas ejecutadas y validadas con 100% de éxito.
    * Nuevo escenario preparado para grabación de Shorts con todos los elementos de gameplay listos.

## 🛠 Log de Actualizaciones - Versión 1.0.13 (17 de Octubre de 2026)

### Implementaciones y Optimizaciones:
*   **Animación Procedural de Squash & Stretch y Game-Feel en Personajes (`jugador.gd`, `fantasma.gd`, `character_base.gd`)**:
    *   **Anticipación, Despegue y Aterrizaje**: Implementación de sistema elástico de deformación no destructiva con conservación de volumen (\(X Z = 1/\sqrt{Y}\)). Incluye agazapado enérgico al saltar, estiramiento aerodinámico según velocidad vertical (\(vel_y\)) e impacto de aplastamiento con rebote elástico (*overshoot*) anclado a los pies al tocar el suelo.
    *   **Giro Dinámico y Flotación del Fantasma**: Ajuste procedural de balanceo espectral continuo, respuesta a caídas y saltos sin romper la sensación incorpórea.
    *   **Desacople Seguro en Desactivación de Plataformas**: Señal `al_desactivarse_plataforma_soporte()` que detecta cuando una plataforma espiritual o de colapso se desvanece bajo el jugador para reanudar la gravedad de inmediato sin estados suspendidos.
*   **Levitación de Rocas Satélite y Shaders de Entorno (`isla_flotante.gd`, `roca_suavizada.gdshader`, `isla_fantasma.gdshader`)**:
    *   **Animación por Vértice de Rocas Satélite**: Empaquetado de coordenadas locales y fases pseudoaleatorias en `UV`, `UV2` y canal alfa de color de vértice (`COLOR.a`). Los shaders ejecutan rotación 3D (pitch, roll, yaw) y traslación ondulante directamente en la GPU sin costo de CPU.
    *   **Materiales de Roca y Hierba Estilizados**: Nuevos presets `m_isla_roca_pura.tres`, `m_isla_roca_fantasma_pura.tres`, shader de perspectiva física (`isla_vivo.gdshader`) y armonización tonal de la vegetación dorada y espectral.
*   **Fade Out Continuo de Pasto y Optimización de Chunks (`generador_pasto.gd`, `pasto_estilizado.gdshader`, `optimizador_culling.gd`)**:
    *   **Desvanecimiento Suave por Brizna**: Reducción progresiva de altura y grosor de cada brizna hacia el suelo en función de la distancia a la cámara (rango 40m a 60m), eliminando bordes de corte abruptos o *popping*.
    *   **Subdivisión Óptima de Chunks**: Chunks redimensionados a \(8.0\text{ m}\) con `custom_aabb` local y vaciado de instancias fuera de pantalla para un *frustum culling* agresivo y ligero.
    *   **Optimización de Culling en Nivel**: Descarte de oclusión selectivo para vegetación (`ignore_occlusion_culling = true`) evitando saturar el rasterizador de oclusión de Godot.
*   **Suite de Pruebas Automatizadas y Calibración del Nivel 1**:
    *   Nuevos tests unitarios: `test_camara_plataforma_espiritual.gd`, `test_isla_flotante_satelites.gd` y `test_isla_salud_malla.gd`.
    *   Optimización y compactación del recurso binario `pasto_nivel_1___el_despertar_separado_datos.res` de 16.86 MB a 8.20 MB sin pérdida de densidad visual.

## 🛠 Log de Actualizaciones - Versión 1.0.12 (12 de Octubre de 2026)

### Implementaciones y Optimizaciones:
*   **Suavizado Automático por Secciones en Rocas de Islas Flotantes (`isla_flotante.gd`)**:
    *   **Algoritmo Auto Smooth Estilo Blender**: Integración del sistema `suavizado_automatico_roca` en la generación de mallas procedurales rocosas. Agrupa caras adyacentes conectadas por aristas compartidas cuyo ángulo diedro sea inferior al umbral configurable (`angulo_suavizado_roca`, por defecto \(54.5^\circ\)).
    *   **Volumen Curvo y Aristas Silueteadas**: Interpola normales de vértices internos en cada sección conservando normales facetadas independientes en aristas vivas, crestas y fisuras (`intensidad_suavizado_roca`), eliminando el aspecto facetado excesivamente plano sin perder la definición rocosa.
    *   **Determinismo y Eficiencia**: Uso de buffer de triángulos (`_tris_roca_buffer`) y grafo de adyacencia de aristas, garantizando generación determinista con el generador pseudoaleatorio (`rng`) del nivel.
*   **Shader y Material Alternativo de Roca Suavizada (`m_isla_roca_suavizada.tres`, `roca_suavizada.gdshader`)**:
    *   **Interpolación de Normales en Screen-Space**: Shader espacial optimizado para Forward Mobile que combina normales planas con derivadas de posición (`dFdx`/`dFdy`), proporcionando atenuación y sombreado suave de contacto en grietas (`edge_shadow`, `facet_contrast`) sin alterar el consumo de vértices.
    *   **Ajuste Tonal de Roca Base**: Actualización sutil de balance en [`m_isla_roca.tres`](file:///c:/Users/degkp/Documents/Proyectos/proyecto-limbo/assets/materiales/entorno/m_isla_roca.tres) para mayor armonía cromática con la iluminación ambiental.
*   **Ajustes de Configuración y Escena de Pruebas**:
    *   **Modo de Ventana en `project.godot`**: Configuración de `window/size/mode=3` para arranque maximizado en pruebas de escritorio.
    *   **Actualización de `prueba_generador_islas.tscn`**: Integración de parámetros de suavizado automático para validación visual de islas en tiempo de desarrollo.

## 🛠 Log de Actualizaciones - Versión 1.0.11 (12 de Octubre de 2026)

### Implementaciones y Optimizaciones:
*   **Cancelación Manual y Retracción Rápida del Aura (`habilidad_aura.gd`, `test_habilidad_aura_retraccion.gd`)**:
    *   **Mecánica de Retracción Inmediata**: Al volver a presionar el botón de interactuar mientras el aura está activa, el radio colapsa aceleradamente hacia el origen con una curva cúbica *Ease-In* (`duracion_retraccion_cancelacion = 0.28s`), eliminando el tiempo de espera forzado y ofreciendo control preciso al jugador.
    *   **Desvanecimiento Visual y Háptico Limpio**: Transición fluida de opacidad en el halo y cese inmediato de emisión de partículas y vibración háptica (`VibrationManager.detener_vibracion_aura`).
    *   **Sincronización P2P Robusta**: Nuevos métodos RPC `rpc_retraer_aura` y comprobación segura `_es_multijugador_en_linea()` para evitar llamadas RPC inválidas en modo solitario o local.
*   **Aviso de Desactivación con Parpadeo Progresivo y Materiales Espectrales en Islas (`isla_flotante.gd`, `isla_fantasma.gdshader`)**:
    *   **Aviso Preventivo de Plataformas Espirituales**: Secuencia de advertencia de desvanecimiento con fases de parpadeo suave (`ciclos_parpadeo_lento`) y parpadeo rápido urgente (`ciclos_parpadeo_rapido`) antes de que la plataforma vuelva a ser intangible para el Vivo, evitando caídas inesperadas.
    *   **Tangibilidad Preservada durante el Aviso**: La colisión física con el jugador Vivo (`Capa 2`) se mantiene firme e ininterrumpida durante toda la animación de advertencia y solo se deshabilita en el fade-out final.
    *   **Materiales Espectrales Duales en Tiempo Real**: Incorporación de `m_isla_hierba_fantasma.tres`, `m_isla_roca_fantasma.tres` y `isla_fantasma.gdshader`. Las islas detectan automáticamente la perspectiva activa (`_detectar_es_fantasma()`) y conmutan al estilo translúcido espiritual con resplandor cian y fresnel personalizado para el Fantasma.
*   **Enriquecimiento del Nivel 1 y Vegetación**:
    *   **Ampliación de Cobertura de Pasto**: Incremento de `scenes/levels/pasto_nivel_1___el_despertar_separado_datos.res` de 14.89 MB a 16.86 MB para tapizar las plataformas recién integradas.
    *   **Nuevas Baterías de Pruebas Automatizadas**: Incorporación de `tests/test_habilidad_aura_retraccion.gd` y `tests/test_isla_flotante_materiales_fantasma.gd`.

## 🛠 Log de Actualizaciones - Versión 1.0.10 (12 de Octubre de 2026)

### Implementaciones y Optimizaciones:
*   **Unificación y Polimorfismo de Plataformas en Mallas Procedurales (`isla_flotante.gd`, `plataforma_colapso.gd`, `plataforma_espiritual_base.gd`)**:
    *   **Arquitectura Polimórfica en Islas**: Integración del enumerador `TipoComportamiento` (`ESTANDAR`, `COLAPSO`, `ESPIRITUAL`) directamente en `IslaFlotante`, permitiendo que cualquier isla procedimental actúe como elemento de gameplay sin necesidad de modelos fijos o rígidos.
    *   **Refactorización de `PlataformaColapso`**: Ahora hereda de `IslaFlotante` con preconfiguración procedural `COLAPSO`, dotada de ciclo de estremecimiento (`delay_antes_caida`), caída hacia el abismo (`distancia_caida`, `duracion_caida`) y regeneración temporizada (`tiempo_respawn`).
    *   **Refactorización de `PlataformaEspiritualBase`**: Hereda de `IslaFlotante` con comportamiento `ESPIRITUAL`, conectándose nativamente a disparadores interactivos (`InterruptorAura`, botones, etc.), asignación de Capas físicas (Capa 3 espiritual / Capas 2 y 3 activa) y transición suave de opacidad.
    *   **Material y Shader Espiritual Procedural (`m_isla_espiritual.tres`, `plataforma_espiritual.gdshader`)**: Shader adaptativo con soporte para desfase vertical (`desfase_y`) y escalado armónico de ondas místicas según la profundidad de la roca.
*   **Optimizaciones de Alto Rendimiento en el Pincel y Generador de Pasto (`addons/pincel-pasto/`, `generador_pasto.gd`)**:
    *   **Aceleración Espacial por Grilla Local**: Sistema de hashing espacial con grilla localizada (`_asegurar_grid_local()`), reduciendo drásticamente la búsqueda de briznas cercanas de \(O(N)\) a \(O(1)\) relativo al radio del pincel.
    *   **Sistema de Snapshots Undo/Redo en Memoria**: Métodos `guardar_snapshot_undo()` y `restaurar_snapshot_undo()` que gestionan arrays ligeros sin clonar o serializar masivamente millones de matrices Transform3D en el histórico de Godot.
    *   **Interpolación de Trazos y Densidad Adaptativa**: Suavizado de pasos de pincel en movimientos rápidos del ratón (`dist_paso`) y sincronización bidireccional inmediata con los controles visuales.
*   **Actualizaciones del Nivel 1 ("El Despertar Separado") y Build Android**:
    *   **Expansión del Escenario**: Nombres canónicos de hitos de nivel (`Isla Inicio`, `Isla Boton`, `Isla Salto 1`, `Isla Previa Salto`, `IslaFlotante5` espiritual), integración de desafíos de plataformeo y ajuste de spawns.
    *   **Densidad de Vegetación en Alta Fidelidad**: Ampliación del recurso binario `pasto_nivel_1___el_despertar_separado_datos.res` (de 6.09 MB a 14.89 MB) para una cobertura completa y sin fisuras de todas las islas.
    *   **Exportación Limpia de APK**: Compilación y sincronización del binario actualizado `Proyecto Limbo.apk` (115 MB).

## 🛠 Log de Actualizaciones - Versión 1.0.9 (12 de Octubre de 2026)

### Implementaciones y Optimizaciones:
*   **Sincronización Bidireccional Isla-Pasto en Tiempo Real (`isla_flotante.gd`, `generador_pasto.gd`)**:
    *   **Adaptación Reactiva de Vegetación**: Método `adaptar_a_superficie_isla()` en `GeneradorPasto` y `_notificar_generadores_pasto()` en `IslaFlotante`. Cada vez que el usuario esculpe o altera la topografía de una isla, las briznas de hierba se proyectan dinámicamente y se anclan a la nueva cota de altura y normal del terreno sin flotar ni penetrar la roca.
    *   **Proyección y Azimut Estable**: Mantenimiento estricto del azimut horizontal y escala original de cada brizna durante la adaptación de altura, limitando la inclinación máxima según `pendiente_maxima` para evitar artefactos o briznas acostadas.
    *   **Ajuste Dinámico de Enterramiento de Raíz**: Función `_ajustar_profundidad_raiz()` y enterramiento configurable para fijar las raíces al nivel del suelo en pendientes pronunciadas.
*   **Optimizaciones y Nuevos Modos del Plugin Escultor de Islas (`addons/escultor-islas/`)**:
    *   **Modo Reducir a Base / Retorno Suave (Modo 4)**: Nueva funcionalidad de pincel que restituye progresivamente el relieve alterado a la superficie original del terreno sin cavar hoyos ni generar cráteres bajo el nivel base (`limitar_a_cero`).
    *   **Suspensión de Malla de Colisión durante Esculpido Continuo**: Evita regenerar pesadas mallas `ConcavePolygonShape3D` en cada frame del trazo; la colisión física final se reconstruye al soltar el clic (`finalizar_arrastre_escultura()`), garantizando fluidez a 60 FPS en el editor.
    *   **Mayor Muestreo de Anillos de Superficie**: Aumento de subdivisión a un mínimo de 22 anillos de superficie cuando hay montañas o esculpido activo para mayor fidelidad visual.
*   **Pincel de Pasto y Chunks de Runtime (`addons/pincel-pasto/`, `generador_pasto.gd`, `optimizador_culling.gd`)**:
    *   **Culling Automático de Chunks Locales**: Reestructuración de `_construir_chunks_runtime()` utilizando centros de chunk locales y `aabb_local`, permitiendo que el frustum culling del motor descarte bloques de hierba fuera de cámara de forma óptima sin desfasar las coordenadas del mundo.
    *   **Compatibilidad y Exclusión en Culling Global**: Registro del grupo `islas` en `optimizador_culling.gd` para evitar que mallas monolíticas procedimentales sean afectadas erróneamente por reglas de culling no deseadas.
    *   **Actualización de Nivel 1 ("El Despertar Separado")**:
        *   Incorporación de `PlataformaColapso` y `PlataformaEspiritualBase` vinculada a `InterruptorAura`.
        *   Migración de datos de vegetación en el nivel a `scenes/levels/pasto_nivel_1___el_despertar_separado_datos.res`.
        *   Reajuste de árboles de otoño y radios de pincel sobre islas secundarias.

## 🛠 Log de Actualizaciones - Versión 1.0.8 (11 de Octubre de 2026)

### Implementaciones y Optimizaciones:
*   **Generador Procedural de Islas Flotantes Low-Poly (`isla_flotante.gd`, `isla_flotante.tscn`)**:
    *   **Geometría Procedural Estilizada**: Generación procedural en tiempo de diseño y ejecución de islas flotantes completas con presets de tamaño (`PEQUENA`, `MEDIANA`, `GRANDE`, `PERSONALIZADA`).
    *   **Estilos de Montaña y Terrazas**: Soporte para perfiles topográficos variados (`COLINA_SUAVE`, `PICO_ROCOSO`, `MESETA_TERRAZA`, `CORDILLERA_CRESTA`, `CRATER_VALLE`) y estilos de mesetas transitables (`TERRAZAS_CONCENTRICAS`, `ESCALONADO_DIRECCIONAL`, `PLATAFORMAS_ORGANICAS`, `MESETA_CENTRAL_ELEVADA`).
    *   **Doble Material y Faldón de Pasto**: Generación automática de faldones perimetrales de pasto colgante con material de hierba dorada (`m_isla_hierba.tres`) y cuerpo rocoso facetado inferior con múltiples picos y rocas satélite flotantes (`m_isla_roca.tres`).
    *   **Herramienta de Esculpido en Editor (`addons/escultor-islas/`)**: Plugin interactivo de pincel 3D con modos (`ELEVAR`, `HUNDIR`, `APLANAR_TERRAZA`, `SUAVIZAR`) y formas (`CONICA_LOWPOLY`, `MESETA_PLANA`, `CUPULA_SUAVE`) con recálculo automático de colisiones `ConcavePolygonShape3D`.
    *   **Escena de Pruebas**: Incorporación de `scenes/levels/prueba_generador_islas.tscn`.
*   **Reestructuración y Expansión del Nivel 1 ("El Despertar Separado")**:
    *   Integración masiva de islas flotantes procedimentales, faroles, cristales decorativos y caminos escénicos.
    *   **Densidad de Pasto Enriquecida**: Ampliación de `scenes/levels/pasto_nivel_1_datos.res` (de 2.49 MB a 3.40 MB) para poblar densamente las nuevas superficies transitables y terrazas elevadas.
*   **Actualizaciones del Plugin Godot AI y Runtime MCP**:
    *   Soporte expandido de estrategias de cliente (VS Code, Zed, Roo Code, Kilo Code, Cline, Zoo Code), locks de mutación de cliente, diagnóstico robusto de transporte Unix/Windows y mejoras en `node_handler` y `filesystem_mutation`.

## 🛠 Log de Actualizaciones - Versión 1.0.7 (3 de Octubre de 2026)

### Implementaciones y Optimizaciones:
*   **Adaptación Dinámica a la Escala en Torbellinos Espirituales (`torbellino.gd`, `torbellino_espiritual.gdshader`, `tests/test_torbellino.gd`)**:
    *   **Compensación de escala de partículas**: Neutralización de la escala local del padre en los emisores `CPUParticles3D` para evitar que las partículas de hojas o rocas se estiren o deformen de forma no uniforme al escalar la instancia en el escenario.
    *   **Expansión volumétrica y densidad de partículas**: Cálculo automático del radio y altura del anillo emisor, incrementando proporcionalmente la cantidad de partículas (`amount`) para mantener la densidad visual al agrandar el tornado.
    *   **Escalado de colisiones**: Sincronización automática de radio y altura en `CylinderShape3D` (`AreaInfluencia` y `AreaAbsorcion`).
    *   **Shader adaptativo (`torbellino_espiritual.gdshader`)**: Paso de uniformes `escala_y` y `escala_xz` para ajustar dinámicamente la torsión de las cintas, el número de espirales y el ancho de las corrientes sin deformar la silueta ni estirar las texturas.
    *   **Pruebas unitarias**: Añadidos tests `test_adaptacion_escala_horizontal` y `test_adaptacion_escala_vertical` en `tests/test_torbellino.gd`.
*   **Ajustes de Video y Rendimiento 3D en `CamaraConfigManager`**:
    *   **Selector de Escala de Renderizado 3D**: Opciones de resolución de render 3D dinámico (50%, 75%, 100%, 125%, 150%, 200%) integradas directamente en el viewport (`scaling_3d_scale`).
    *   **Selector de Límite de FPS**: Opciones de tasa de cuadros (30, 60, 90, 120 FPS) vinculadas con `Engine.max_fps`.
    *   **Controles en UI**: Botones interactivos con soporte táctil y gamepad en el menú de pausa/opciones del HUD (`controles_tactiles.gd` / `.tscn`), panel de opciones (`menu_amigos_opciones_ctrl.gd`) y menú principal (`menu_inicio.tscn`).
*   **Oclusión y Stencil en Pasto Estilizado (`pasto_estilizado.gdshader`)**:
    *   Configuración `stencil_mode write, compare_always, 1` para que las briznas de pasto marquen el stencil de profundidad, eliminando la aparición indeseada del shader X-Ray/silueta de los personajes a través del suelo de pasto.
*   **Ajustes de Gameplay en Nivel 1**:
    *   Reubicación y ajuste de rango de patrulla en los torbellinos del Nivel 1 ("El Despertar Separado") para mayor fluidez plataformera.

## 🛠 Log de Actualizaciones - Versión 1.0.6 (3 de Octubre de 2026)

### Implementaciones y Optimizaciones:
*   **Gestor Global de Cámara y Modo Grabación Shorts (`CamaraConfigManager` / `camara_config_manager.gd`)**:
    *   **Autoload persistente**: Nuevo singleton `CamaraConfigManager` que persiste sus ajustes en `user://opciones.cfg` (sección `[camara]`).
    *   **Modo Grabación Shorts (9:16)**: Modifica dinámicamente la cinemática de la cámara en tercera persona (`SpringArm3D` a 0.65m de altura, distancia a 5.2m, pitch predeterminado de -0.22 rad y desplazamiento vertical `v_offset = -0.15m`) para encuadrar al personaje y plataformas en el tercio seguro superior/central en formatos verticales (TikTok, YouTube Shorts, Reels).
    *   **Guía Visual 9:16**: Overlay en `CanvasLayer` con oscurecimiento lateral semitransparente y líneas guía para encuadrar con precisión mientras se juega en pantalla panorámica.
    *   **Ocultar Controles en Pantalla**: Modo limpio para capturas de video que oculta el joystick virtual, botones de acción y contadores de monedas, manteniendo accesible el botón de pausa.
    *   **Integración de UI**: Nuevo subpanel `Panel_Ajustes_Video` accesible desde el menú de opciones tanto en el HUD (`controles_tactiles.gd` / `.tscn`) como en el menú principal (`menu_inicio.gd` / `.tscn`).
    *   **Suite de pruebas unitarias**: Implementada en `tests/test_camara_shorts.gd`.
*   **Rediseño Visual del Torbellino Espiritual (`torbellino_espiritual.gdshader`, `torbellino.tscn`)**:
    *   **Vórtice volumétrico multi-cinta**: Tres corrientes independientes de cintas energéticas celestes (principal, secundaria y acento) con velocidades angulares diferenciadas.
    *   **Borde y silueta orgánica**: Reemplazo de bordes rígidos por fresnel orgánico difuminado (`irregularidad_borde`, `difuminado_silueta`, `ancho_borde` y filo azul-blanco con halo envolvente).
    *   **Partículas de Hojas Absorbidas (`hojas_vortice_espectral.gdshader`, `m_hojas_vortice.tres`)**: Nuevo emisor de hojas que orbitan arrastradas por el vórtice, aportando fisicalidad y feedback visual al peligro.
    *   **Limitador de brillo fotométrico**: Control de luminancia máxima que preserva la saturación cian/azul impidiendo que el tonemapping y el bloom de la escena quemen el color a blanco puro.
*   **Cielos y Atmósfera Espiritual (`cielo_estilizado_nubes.gdshader`, `cielo_fantasma_mat.tres`)**:
    *   Soporte refinado para cielo nocturno espiritual con estrellas dinámicas (`mostrar_estrellas = true`, `densidad_estrellas`, `brillo_estrellas`), disco lunar estilizado y control de gradientes nadir/horizonte.
*   **Vegetación y Nivel 1**:
    *   Datos de pasto enriquecidos en `scenes/levels/pasto_nivel_1_datos.res` con mayor densidad y mejor integración en `Nivel 1 _ El Despertar Separado.tscn`.
    *   Limpieza de assets redundantes de monedas provisionales antiguas.

## 🛠 Log de Actualizaciones - Versión 1.0.5 (27 de Septiembre de 2026)

### Implementaciones y Optimizaciones:
*   **Shader de Follaje y Árboles de Otoño (`follaje_viento.gdshader`, `bake_follaje_viento.py`)**:
    *   **Anclaje procedural a ramas (`RAMAS[14]`)**: Incorporación de coordenadas de nodos de ramas principales para calcular la distancia mínima por vértice de forma procedimental cuando el modelo es re-exportado desde Blender sin Vertex Colors (`COLOR.r > 0.98`), garantizando que la base de las hojas nunca se desprenda de la madera.
    *   **Prioridad híbrida**: Si el modelo posee Vertex Colors horneados (`COLOR.r < 0.98`), se utiliza directamente a coste cero en GPU móvil.
    *   **Modelos GLB y Texturas**: Actualización de los 4 árboles de otoño y árbol base con texturas desacopladas de follaje base y tarjetas de hojas individuales (`arbol_otono_0X_follaje_*.png`).
*   **Sistema de Cielos Estilizados Dinámicos (`cielo_estilizado_nubes.gdshader`)**:
    *   **Dirección de viento vectorial unificada**: Sincronización precisa a `Vector2(0.868, 0.496)` compartida entre los materiales de cielo de Vivo (`cielo_vivo_mat.tres`), Fantasma (`cielo_fantasma_mat.tres`) y Limbo (`cielo_limbo_mat.tres`), armonizando la deriva visual de nubes con el viento de pasto y árboles.
    *   **Textura de ruido seamless**: Integración de `ruido_nubes_seamless.png` para muestreo rápido en GPU móvil reduciendo el cálculo analítico de ruido en el fragment shader.
    *   **Parámetros Celestes**: Opciones de halo solar, tamaño de sol, modo luna y atenuación de horizonte.
*   **Vegetación y Almacenamiento de Pasto Desacoplado (`recurso_datos_pasto.gd`, `generador_pasto.gd`)**:
    *   **Recursos binarios externos `.res`**: La densidad, transforms y posiciones de las instancias de pasto de cada nivel se almacenan independientemente en archivos como `pasto_nivel_1_datos.res` y `pasto_mundo_pruebas_datos.res`, reduciendo drásticamente el tamaño y fragmentación de los archivos de escena `.tscn`.
    *   **Pincel de pasto integrado**: Plugin de editor mejorado con soporte de guardado directo al recurso `.res`, control de radio, densidad y formas de pincel.
*   **Arquitectura de Niveles y Flujo de Juego (`catalogo_niveles.gd`, `nivel_base.gd`, `goal.gd`)**:
    *   **Catálogo Centralizado**: Autoload `CatalogoNiveles` que administra la secuencia de fases, metadatos y desbloqueo progresivo.
    *   **Plantilla de Nivel Estandarizada (`plantilla_nivel.tscn`)**: Escena modelo lista para crear nuevos niveles con contrato de `NivelBase`, iluminación, spawn points, zonas de reunión y optimizadores pre-configurados.
    *   **Sincronización de Meta y Pantalla de Resultados**: Transiciones P2P homogéneas con evaluación asimétrica de puntajes (`ScoreManager`) y flujo de retorno al lobby.
*   **Física 3D con Jolt Physics**:
    *   Calibración de Jolt Physics 3D en `project.godot`: 8 pasos de velocidad, `sleep_time_threshold = 0.25`, límites de 4096 cuerpos, 16384 pares de cuerpos y 8192 restricciones de contacto para máxima estabilidad en plataformas móviles y multijugador.
*   **Composición del Nivel 1 ("El Despertar Separado")**:
    *   Rebalanceo de distribución de faroles, ajuste de escala y rotación de arboledas de otoño, y repintado de pasto con mayor densidad en caminos principales.

## 🛠 Log de Actualizaciones - Versión 1.0.1 (26 de Septiembre de 2026)

### Implementaciones y Optimizaciones:
*   **Peligro Espiritual: Torbellino / Vórtice (`torbellino.gd` / `torbellino.tscn`)**:
    *   Física de atracción dinámica: fuerza centrípeta radial (`fuerza_succion_horizontal = 14.0`) y rotacional circular (`fuerza_giro_tangencial = 11.0`).
    *   Arrastre vertical hacia abajo (`fuerza_arrastre_vertical = 10.0`) para anular planeos del Fantasma.
    *   Cono de absorción central con descenso en espiral y expulsión descendente potente hacia el vacío (`fuerza_expulsion_vertical = -18.0`), coordinada con la altura del tornado (`altura_tornado = 5.2`) y el límite inferior del nivel (`LIMITE_CAIDA_Y = -8.0`).
    *   Partículas orbitales de rocas (`ParticulasZonaAtraccion` 1, 2 y 3) con materiales y mallas procedurales (`m_roca_vortice*.tres`), con `local_coords = true`, `ignore_occlusion_culling = true`, y AABB generoso para evitar culling visual en cámara.
    *   Suite de pruebas unitarias automatizadas (`tests/test_torbellino.gd`).
*   **Motor Háptico Dinámico y Continuo (`vibration_manager.gd`)**:
    *   Sistema de bucle continuo multicanal (`_efectos_continuos`) que orquesta simultáneamente pulsos en móviles (`Input.vibrate_handheld`) y motores débiles/fuertes en gamepads (`Input.start_joy_vibration`).
    *   Presets especializados:
        *   **Puertas interactivas**: rumble continuo dependiente de la proximidad del jugador y tope contundente al completar recorrido.
        *   **Aura espectral**: resonancia continua modulada por el radio de expansión/contracción del aura.
        *   **Torbellino**: turbulencia proporcional a la cercanía, retumbo violento continuo al ser absorbido y disparo explosivo al ser expulsado.
        *   **Mecanismos / Manivela continua**: clics rítmicos de engranaje (cada 0.16s) y traba de seguridad al 100%.
        *   **Empuje de cajas pesadas**: fricción continua sobre piedra.
        *   **Modo foto**: retroalimentación háptica de obturador.
*   **Refactorización del Sistema de Salto y Movimiento (`character_base.gd` y `jugador.gd`)**:
    *   Incorporación de `MULTIPLICADOR_GRAVEDAD_SUBIDA` en `CharacterBase` para desacoplar el ascenso del descenso.
    *   Ajuste en `Jugador`: Salto de altura fija enérgico (`FUERZA_SALTO = 9.8`, `MULTIPLICADOR_GRAVEDAD_SUBIDA = 2.4`, `MULTIPLICADOR_CAIDA = 3.4`, `MULTIPLICADOR_CORTE_SALTO = 1.0`, `VELOCIDAD_MAX_CAIDA = 28.0`), eliminando cualquier sensación de gravedad lunar y ofreciendo un control plataformero ágil y predecible.
*   **Estabilidad del Fantasma y Reset de Estados (`fantasma.gd`, `habilidad_aura.gd`)**:
    *   Reseteo completo de estela de partículas, interpolación física y rotación en `_al_resetear_estados()`.
    *   Manejo seguro de salida de escena (`_exit_tree`) en el aura para detener vibraciones residuales.
*   **Optimizaciones de Culling y Entorno (`optimizador_culling.gd`, `caida_hojas.tscn`, `arbol_4.tscn`)**:
    *   Regla en `OptimizadorCulling` para omitir occlusion culling y expandir márgenes (`extra_cull_margin = 4.0`) en sistemas de partículas de hojas, rocas y vórtices.
    *   Material de hojas con `billboard_mode = 3` (keep scale) y rotación libre completa (0-360º).
*   **Mejoras en el Modo Foto (`modo_foto.gd`)**:
    *   Solicitud de permisos de almacenamiento en tiempo de ejecución en Android (`OS.request_permissions()`).
    *   Guardado redundante en almacenamiento de usuario (`user://fotos/`) y en la galería pública del dispositivo (`Pictures/ProyectoLimbo`).
*   **Sincronización de Nivel 1**:
    *   Unificación del límite de caída `LIMITE_CAIDA_Y = -8.0` para el Fantasma en `scenes/levels/Nivel 1 _ El Despertar Separado.tscn`.

## 🛠 Log de Actualizaciones - 26 de Octubre de 2023

### Implementaciones del día:
*   **Separación de Autoridad**: Se corrigió el error donde ambos personajes se movían al mismo tiempo. Ahora cada instancia controla solo a su personaje asignado.
*   **Interfaz Dinámica**: 
	*   Se implementó un **Shader** en tiempo de ejecución que tiñe la interfaz de azul para el Fantasma, eliminando el color verde no deseado.
	*   El Jugador Vivo recupera su color original automáticamente al conectar.
*   **Aura Evolucionada**: La habilidad del Fantasma ya no es pasiva. Ahora se activa con el botón "Interactuar", tiene un radio que se encoge con el tiempo y entra en *cooldown* (recarga) tras agotarse.
*   **Visión Espiritual**: Se añadió un efecto de ambiente (`Environment`) con corrección de color mediante gradientes para que el Fantasma vea el mundo en tonos azules.
*   **Física Independiente**: Se configuraron capas de colisión para que el Fantasma pueda caminar sobre plataformas incluso cuando son intangibles para el Jugador Vivo.
*   **Desactivación de Colisión entre Jugadores**: Los personajes ya no se empujan ni bloquean entre sí.

## 🚀 Próximos Pasos
1.  **Barra de Energía**: Añadir un componente visual en la UI del Fantasma para mostrar el tiempo de recarga del aura.
2.  **Efectos de Partículas**: Agregar rastro espectral al Fantasma y partículas de polvo al Jugador Vivo al saltar.
3.  **Sistema de Muerte y Respawn**: Sincronizar por red cuando un jugador cae al vacío para reiniciar a ambos o al afectado.
4.  **Puzzles Cooperativos**: Crear la primera sala que requiera que el Fantasma mantenga activa una plataforma mientras el Vivo salta y acciona una palanca.
5.  **Menú Principal [COMPLETADO]**: Se ha implementado una interfaz de inicio con selección de modo local y online, y matchmaking dinámico por salas en servidor dedicado.

## 🏛️ Propuesta de Arquitectura y Escalabilidad

Para asegurar que el proyecto pueda crecer sin volverse inmanejable, se recomienda la siguiente reestructuración:

### 1. Reorganización de Directorios
Separar los recursos por dominio y tipo para evitar carpetas saturadas:
*   **`assets/`**: Modelos 3D, Texturas, Sonidos y recursos de Entorno (`.tres`).
*   **`scenes/`**:
	*   `characters/`: Escenas de los personajes.
	*   `ui/`: Interfaces y menús.
	*   `levels/`: Mapas y mundos.
	*   `components/`: Nodos reutilizables (Cámaras, Áreas de detección).
*   **`scripts/`**:
	*   `core/`: Singletons/Autoloads (Red, Configuración Global).
	*   `base/`: Clases maestras de las que heredan otros scripts.
	*   `ui/`: Lógica de control de interfaz.

### 2. Refactorización de Lógica
*   **Herencia de Personajes**: Crear un `BaseCharacter.gd` que gestione el movimiento 3D, gravedad y cámara compartido. `jugador.gd` y `fantasma.gd` solo extenderán esta clase para añadir sus habilidades únicas.
*   **Desacoplamiento mediante Señales**: Evitar que los personajes busquen nodos de UI directamente. Los personajes deben emitir señales (ej. `aura_recargando(porcentaje)`) y la UI debe encargarse de escucharlas y actualizarse.
*   **Componentización**: Extraer lógicas complejas a nodos hijos. Por ejemplo, un nodo `HabilidadAura` que maneje su propio cooldown y radio, aligerando el script principal del personaje.
*   **Red como Singleton**: Convertir el `RedManager` en un Autoload para que la conexión persista entre cambios de niveles y sea accesible desde cualquier lugar.

### 3. Flujo Ideal de Trabajo
Implementar una comunicación de "Arriba hacia Abajo" (Llamadas de funciones) y de "Abajo hacia Arriba" (Señales):
1.  **Input**: Detecta la acción del jugador.
2.  **Lógica**: El personaje procesa la acción o delega a un componente.
3.  **Comunicación**: El componente emite una señal informando el cambio de estado.
4.  **Visual**: Los Shaders, la UI y los Efectos de Partículas reaccionan a la señal de forma independiente.




### Notas:
Si en el futuro quieres que el fantasma deje rastro o tenga efectos que el jugador vivo no deba ver nunca (incluso si están activos), la mejor práctica es usar Cull Layers:

1. Pones el Aura en la Capa Visual 2.
2. Configuras la cámara del Fantasma para ver capas 1 y 2.
3. Configuras la cámara del Vivo para ver solo la capa 1. De esta forma, el motor ni siquiera intentará renderizar el aura en la cámara del jugador vivo.

---
*Documento generado para el equipo de desarrollo de Proyecto Limbo.*


---

# Proyecto Limbo - Documentacion Tecnica Actual

Ultima actualizacion de este documento: 2026-06-16 (sesion nocturna).

Este archivo describe el estado actual de Proyecto Limbo para que una persona o una IA pueda continuar el desarrollo sin perder contexto. Debe leerse como la fuente tecnica viva del proyecto: arquitectura, archivos, conexiones, reglas de red, flujo de control, convenciones y puntos delicados.

## 1. Vision General

Proyecto Limbo es un juego cooperativo asimetrico en Godot 4.6, pensado para dos jugadores:

- Jugador Vivo: personaje fisico, amarillo, con movimiento de plataformeo mas tradicional.
- Fantasma: personaje espectral, azul/translucido, con salto unico mas alto, caida lenta tipo levitacion y una habilidad de aura que activa plataformas para el Jugador Vivo.

La fantasia principal es que ambos personajes existen en planos distintos y deben cooperar. El Vivo depende de plataformas fisicas activadas por el Fantasma; el Fantasma puede interactuar con el plano espiritual y manipular la realidad temporalmente.

## 2. Configuracion Del Proyecto

Archivo principal:

- `project.godot`

Datos importantes:

- Motor objetivo: Godot 4.6.
- Escena principal: `scenes/levels/mundo_pruebas.tscn`.
- Render: mobile.
- Fisica: Jolt Physics.
- Autoload activo:
  - `RedManager`: `scripts/core/red_manager.gd`.
  - `ScoreManager`: `scripts/core/score_manager.gd` (singleton de puntuacion, agregado 2026-06-16).
  - `GamepadManager`: `scripts/core/gamepad_manager.gd` (singleton de gestión y asignación de controles).
  - `VibrationManager`: `scripts/core/vibration_manager.gd` (singleton de vibración y respuesta háptica para mando y móvil).
  - `_mcp_game_helper`: helper del addon `godot_ai`.
- Controles tactiles:
  - `input_devices/pointing/emulate_touch_from_mouse=true`, util para probar controles moviles con mouse.

Acciones de input registradas:

- `mover_adelante`: W.
- `mover_atras`: S.
- `mover_izquierda`: A.
- `mover_derecha`: D.
- `saltar`: Space.
- `interactuar`: tecla registrada como keycode `4194325`.

Nota importante: la lógica de movimiento base se ha migrado para utilizar las acciones `mover_izquierda`, `mover_derecha`, `mover_adelante` y `mover_atras` de forma directa a través de `CharacterBase.obtener_direccion_movimiento()`.

Capas fisicas nombradas:

- Layer 1: `Estructura_Global` (entorno, suelo, paredes).
- Layer 2: `Plano_Fisico` (Jugador Vivo).
- Layer 3: `Plano_Espiritual` (Fantasma).
- Layer 4: `Objetivo_Moneda` (monedas y objetivo de nivel, agregada 2026-06-16).

Resumen rapido de colisiones entre capas:

| Nodo | `collision_layer` | `collision_mask` | Colisiona con |
| --- | --- | --- | --- |
| Entorno/Suelo | Capa 1 (`1`) | Capa 1 (`1`) | Todo lo que escuche capa 1 |
| Jugador | Capa 2 (`0b0010`) | Capas 1, 2, 4 (`0b1011`) | Entorno, plataformas fisicas, monedas/objetivo |
| Fantasma | Capa 3 (`0b0100`) | Capas 1, 3, 4 (`0b1101`) | Entorno, plataformas espirituales, monedas/objetivo |
| Moneda/Coin | Capa 4 (`0b1000`) | Capas 2, 3 (`0b0110`) | Jugador y Fantasma |
| Goal/Objetivo | Capa 4 (`0b1000`) | Capas 2, 3 (`0b0110`) | Jugador y Fantasma |

Nota critica: Jugador y Fantasma NO colisionan entre si. Jugador solo esta en capa 2, Fantasma solo en capa 3, y ninguno escucha la capa del otro.

## 3. Estructura De Carpetas

La organizacion actual ya sigue una arquitectura separada por dominio:

```text
assets/
  fuentes_blender/
  materiales/
    entorno/
  modelos/
    entorno/
      arboles/
      cristales/
      estructuras/
      iluminacion/
    interactivos/
    personajes/
    provisional/
  texturas/
    efectos/
    entorno/
    fondos/
    provisional/
  ui/
    controles/
    fondos/
    iconos/

documentacion/
  DOCUMENTACION_PROYECTO.md
  DOCUMENTACION_TECNICA_ACTUAL.md

scenes/
  characters/
    fantasma.tscn
    jugador.tscn
  components/
    coleccionables/
      gema_espiritual.tscn
      moneda_fantasma.tscn
      moneda_vivo.tscn
    mecanismos/
      ancla_estasis.tscn
      boton_presion.tscn
      caja_empujable.tscn
      interruptor_aura.tscn
      manivela_continua.tscn
      muro_agrietado.tscn
      palanca_interactiva.tscn
      puerta_interactiva.tscn
    metas/
      goal.tscn
    peligros/
      torbellino.tscn
    plataformas/
      plataforma_colapso.tscn
      plataforma_espiritual_base.tscn
  entorno/
    arboles/
      arbol_1.tscn ... arbol_4.tscn
      caida_hojas.tscn
    cielo/
      administrador_nubes_3d.tscn
      nube_estilizada_3d.tscn
      nube_estilizada_espiritual_3d.tscn
    cristales/
      cristales.tscn
    iluminacion/
      farol.tscn
    pilares/
      pilar_antiguo.tscn
    vegetacion/
      pasto_area.tscn
  levels/
    mundo_pruebas.tscn
    Nivel 1 _ El Despertar Separado.tscn
    nivel 2.tscn
  ui/
    ajuste_hud.tscn
    controles_tactiles.tscn
    menu_inicio.tscn
    pantalla_resultados.tscn

scripts/
  base/
    character_base.gd
  characters/
    fantasma.gd
    habilidad_aura.gd
    jugador.gd
  components/
    coleccionables/
      coleccionable_base.gd
      gema_espiritual.gd
      moneda_fantasma.gd
      moneda_vivo.gd
    mecanismos/
      ancla_estasis.gd
      boton_presion.gd
      caja_empujable.gd
      elemento_interactivo_base.gd
      interruptor_aura.gd
      manivela_continua.gd
      muro_agrietado.gd
      palanca_interactiva.gd
      puerta_interactiva.gd
    metas/
      goal.gd
    peligros/
      torbellino.gd
    plataformas/
      plataforma_colapso.gd
      plataforma_espiritual_base.gd
  core/
    amigos_manager.gd
    eos_manager.gd
    lan_discovery.gd
    nivel_base.gd
    optimizador_culling.gd
    red_manager.gd
    score_manager.gd
  entorno/
    cielo/
      administrador_nubes.gd
      nube_flotante.gd
    vegetacion/
      generador_pasto.gd
  ui/
    ajuste_hud.gd
    boton_tactil_visual.gd
    controles_tactiles.gd
    hud_config_manager.gd
    menu_ctrls/
    menu_inicio.gd
    pantalla_resultados.gd
    transition_manager.gd

shaders/
  characters/
    aura_espiritual.gdshader
    aura_halo.gdshader
    silueta_personaje.gdshader
  components/
    coleccionables/
      material_orbe_espiritual.tres
      orbe_espiritual.gdshader
    peligros/
      torbellino_espiritual.gdshader
      torbellino_espiritual_mat.tres
    plataformas/
      plataforma_espiritual.gdshader
      plataforma_espiritual_mat.tres
  entorno/
    cielo/
      cielo_estilizado_nubes.gdshader
      cielo_fantasma_mat.tres
      cielo_limbo_mat.tres
      cielo_vivo_mat.tres
      nube_3d_espiritual_mat.tres
      nube_3d_estilizada.gdshader
      nube_3d_fisica_mat.tres
    vegetacion/
      pasto_espiritual_mat.tres
      pasto_estilizado.gdshader
      pasto_fisico_mat.tres
```

Regla de mantenimiento:

- Las escenas viven en `scenes/`.
- Los scripts reutilizables o de logica deben vivir en `scripts/`.
- No poner scripts de logica dentro de `scenes/characters/`; ya se corrigio el caso de `HabilidadAura`.

## 4. Escenas Principales

### `scenes/levels/mundo_pruebas.tscn`

Escena principal del proyecto.

Contiene:

- `AdministradorPlataformas`.
- `Controles_Tactiles`.
- Instancia de `Fantasma`.
- `WorldEnvironment`.
- `DirectionalLight3D`.
- `Suelo`.
- Plataformas/obstaculos `StaticBody3D` del nivel, algunos marcables como plataformas de aura mediante la capa `Plano_Espiritual`.
- Instancia de `Jugador`.

Importante para el sistema de plataformas:

- El Fantasma detecta plataformas buscando nodos `StaticBody3D` que tengan configurada la capa o mascara espiritual.
- Ya no depende del nombre `Caja_Fisica`.
- Si se agregan nuevas plataformas espirituales, deben ser `StaticBody3D` y tener `collision_layer` o `collision_mask` con `CAPA_ESPIRITUAL = 4`, que corresponde a la layer 3 `Plano_Espiritual`.

### `scenes/characters/jugador.tscn`

Escena del Jugador Vivo.

Nodos principales:

- `Jugador`: `CharacterBody3D`.
- `MeshInstance3D`: capsula amarilla.
- `CollisionShape3D`.
- `Node3D`: pivote de camara.
- `Camera3D`: camara en tercera persona.
- `MultiplayerSynchronizer`: sincroniza posicion y rotacion.

Script:

- `scripts/characters/jugador.gd`.

Colisiones actuales (configuradas por codigo en `_ready()`):

- `collision_layer = 1 << 1` → solo capa 2 (`Plano_Fisico`).
- `collision_mask = (1 << 0) | (1 << 1) | (1 << 3)` → capas 1 (entorno), 2 (plataformas fisicas), 4 (monedas/objetivo).
- NO incluye capa 3 en mask → no colisiona con el Fantasma.

### `scenes/characters/fantasma.tscn`

Escena del Fantasma.

Nodos principales:

- `Fantasma`: `CharacterBody3D`.
- `MeshInstance3D`: capsula azul/translucida.
- `Aura`: cilindro visual que se escala cuando el aura esta activa.
- `Node3D`: pivote de camara.
- `Camera3D`: camara en tercera persona.
- `MultiplayerSynchronizer`: sincroniza posicion y rotacion.
- `HabilidadAura`: nodo hijo que maneja la habilidad de aura.

Scripts:

- `scripts/characters/fantasma.gd`.
- `scripts/characters/habilidad_aura.gd`.

Colisiones actuales (configuradas por codigo en `_ready()`):

- `collision_layer = 1 << 2` → solo capa 3 (`Plano_Espiritual`).
- `collision_mask = (1 << 0) | (1 << 2) | (1 << 3)` → capas 1 (entorno), 3 (plataformas espirituales), 4 (monedas/objetivo).
- NO incluye capa 2 en mask → no colisiona con el Jugador.

Camera cull_mask:

- La camara del Fantasma usa `cull_mask = (1 << 0) | (1 << 1) | (1 << 2)` → renderiza capas 1, 2 y 3.
- Excluye capa 4 → las monedas y el objetivo NO se dibujan en la pantalla del Fantasma, aunque este sigue pudiendo detectarlas por colision.

### `scenes/ui/controles_tactiles.tscn`

HUD tactil universal para ambos jugadores.

Nodos principales:

- `Controles_Tactiles`: raiz `Control`, usa `scripts/ui/controles_tactiles.gd`.
- `Joystick_Virtual`: control analogico, usa `scripts/ui/joystick_virtual.gd`.
- `Area_Camara`: zona derecha para arrastre de camara, usa `scripts/ui/area_camara.gd`.
- `Zona_Botones_Accion`.
- `Boton_Saltar`: `TouchScreenButton`, accion `saltar`.
- `Boton_Interactuar`: `TouchScreenButton`, accion `interactuar`.

La UI cambia de estilo segun el personaje local:

- Jugador Vivo: estilo amarillo/original.
- Fantasma: shader azul aplicado recursivamente.

## 5. Arquitectura De Personajes

### `scripts/base/character_base.gd`

Clase base:

```gdscript
extends CharacterBody3D
class_name CharacterBase
```

Responsabilidades:

- Parametros compartidos de movimiento.
- Parametros compartidos de salto.
- Rotacion de camara tactil.
- Lectura de joystick virtual.
- Aplicacion de friccion y movimiento.
- `move_and_slide()`.
- Respawn simple si el personaje cae bajo `LIMITE_CAIDA_Y`.
- Seleccion de camara local segun `is_multiplayer_authority()`.

Funciones clave:

- `_ready()`: guarda rotacion inicial, posicion inicial y actualiza visibilidad local.
- `actualizar_visibilidad_local()`: activa la camara solo para la autoridad local.
- `procesar_camara_base(delta)`: consume arrastre de `Controles_Tactiles`.
- `procesar_salto_base(delta)`: gravedad, salto, coyote time, buffer y multiples saltos.
- `obtener_direccion_movimiento()`: joystick virtual o input de teclado.
- `aplicar_friccion_y_movimiento(direccion, delta)`: movimiento horizontal y `move_and_slide()`.
- `procesar_movimiento_base(delta)`: wrapper de direccion + movimiento.
- `resetear_estados()`: limpia saltos y buffers.
- `_comprobar_caida_vacio()`: respawn local.

Regla para futuras IA:

- No duplicar movimiento, camara o salto dentro de `jugador.gd` o `fantasma.gd`.
- Si ambos personajes necesitan una mejora de locomocion, hacerla aqui.
- Si solo un personaje necesita diferencias de parametros, cambiar valores desde su script o desde la escena.

### `scripts/characters/jugador.gd`

Clase:

```gdscript
extends CharacterBase
class_name Jugador
```

Responsabilidades:

- Registrar el Jugador Vivo en `RedManager`.
- Ejecutar la logica base si tiene autoridad local.

Flujo:

```gdscript
procesar_camara_base(delta)
procesar_salto_base(delta)
procesar_movimiento_base(delta)
```

Comportamiento actual:

- Usa los valores por defecto de `CharacterBase`.
- Tiene doble salto (`MAX_SALTOS = 2` heredado).
- Caida mas fisica y rapida que el Fantasma.

### `scripts/characters/fantasma.gd`

Clase:

```gdscript
extends CharacterBase
class_name Fantasma
```

Senal publica:

```gdscript
signal aura_estado_actualizado(activo: bool, progreso: float)
```

Responsabilidades:

- Registrar el Fantasma en `RedManager`.
- Ajustar parametros propios de movimiento.
- Configurar vision espiritual.
- Conectar el componente `HabilidadAura`.
- Detectar plataformas espirituales.
- Sincronizar por RPC el estado de plataformas.
- Emitir senales hacia la UI sin que la UI este hardcodeada en el personaje.

Parametros actuales del Fantasma:

```gdscript
FUERZA_SALTO = 8.0
MULTIPLICADOR_SEGUNDO_SALTO = 1.0
MULTIPLICADOR_CAIDA = 0.45
MULTIPLICADOR_CORTE_SALTO = 1.1
TIEMPO_COYOTE = 0.15
TIEMPO_BUFFER_SALTO = 0.12
MAX_SALTOS = 1
```

Resultado:

- El Fantasma tiene un solo salto.
- Salta mas alto que el Jugador Vivo.
- Cae mas lento, como si levitara.
- Se diferencia claramente del Jugador Vivo, que tiene doble salto mas fisico.

Vision espiritual:

- Si `fantasma_camera_environment` esta asignado, se usa ese Environment.
- Si no esta asignado, se duplica el entorno base o se crea uno nuevo.
- Se aplica `adjustment_color_correction` con gradiente azul.

Plataformas:

- Busca plataformas `StaticBody3D` con capa o mascara espiritual (`CAPA_ESPIRITUAL = 4`, layer 3 `Plano_Espiritual`).
- Cuando el aura esta activa, calcula distancia entre Fantasma y plataforma.
- Si entra o sale del radio, llama `rpc_sincronizar_estado_plataforma.rpc(path, estado)`.
- El RPC usa:

```gdscript
@rpc("any_peer", "call_local", "reliable")
```

Estados aplicados:

- Plataforma activa:
  - `collision_layer = 6`.
  - `collision_mask = 6`.
  - opacidad `1.0`.
- Plataforma inactiva:
  - `collision_layer = 4`.
  - `collision_mask = 4`.
  - opacidad `0.5`.

Advertencia:

- La logica de plataformas existe tambien en `AdministradorPlataformas`. Actualmente el Fantasma ya aplica/sincroniza directamente el estado, asi que hay duplicidad conceptual. Si se refactoriza, elegir una unica autoridad de plataformas.

## 6. Sistema De Aura

### `scripts/characters/habilidad_aura.gd`

Clase:

```gdscript
extends Node3D
class_name HabilidadAura
```

Senales:

```gdscript
signal estado_cambiado(activo: bool, progreso_cooldown: float)
signal radio_actualizado(radio: float)
```

Responsabilidades:

- Controlar si el aura esta activa.
- Manejar radio actual.
- Reducir radio con el tiempo.
- Manejar cooldown.
- Escalar el mesh visual `Aura`.
- Emitir senales para que otros sistemas reaccionen.

Parametros actuales:

- `radio_maximo = 10.0`.
- `velocidad_encogimiento = 2.5`.
- `tiempo_recarga = 4.0`.

Flujo:

1. El Fantasma detecta input `interactuar`.
2. Llama `habilidad_aura.intentar_activar()`.
3. `HabilidadAura` activa el aura si no esta activa ni en cooldown.
4. Se muestra el mesh `Aura`.
5. Cada frame:
   - reduce `radio_actual`;
   - escala el mesh;
   - emite `radio_actualizado(radio_actual)`.
6. El Fantasma escucha `radio_actualizado` y revisa plataformas.
7. Cuando el radio llega a 0:
   - se desactiva;
   - inicia cooldown;
   - emite `estado_cambiado(false, progreso)`.
8. La UI escucha el estado del aura a traves del Fantasma.

Regla de arquitectura:

- `HabilidadAura` no debe llamar directamente metodos del padre.
- Debe comunicar cambios mediante senales.
- El Fantasma decide que hacer con esas senales.
- La UI no debe consultar el componente directamente; escucha al Fantasma mediante `aura_estado_actualizado`.

## 7. UI Tactil Y Senales

### `scripts/ui/controles_tactiles.gd`

Responsabilidades:

- Detectar arrastre de camara en el lado derecho de la pantalla.
- Proveer `consumir_arrastre()` para `CharacterBase`.
- Configurar estilo visual segun personaje local.
- Conectarse a `Fantasma.aura_estado_actualizado`.
- Actualizar color del boton de aura durante cooldown.

Funciones clave:

- `configurar_personaje_local(personaje)`.
- `aplicar_estilo_jugador()`.
- `aplicar_estilo_fantasma()`.
- `actualizar_boton_aura(activo, progreso)`.

Flujo de desacoplamiento:

```text
HabilidadAura -> estado_cambiado
Fantasma -> aura_estado_actualizado
Controles_Tactiles -> actualizar_boton_aura
```

Esto evita que el Fantasma busque y pinte la UI directamente.

### `scripts/ui/joystick_virtual.gd`

Responsabilidades:

- Control analogico tactil.
- Detectar dedo/mouse que inicio el toque.
- Calcular `vector_salida`.
- Dibujar base y palanca.

Variables importantes:

- `tocando`.
- `vector_salida`.
- `id_dedo`.

`CharacterBase.obtener_direccion_movimiento()` lee este nodo por ruta relativa:

```gdscript
../Controles_Tactiles/Joystick_Virtual
```

Por eso los personajes y `Controles_Tactiles` deben seguir siendo hermanos dentro de la escena de nivel, o se debe cambiar la ruta.

### `scripts/ui/area_camara.gd`

Actualmente conserva una logica propia de arrastre con `_gui_input()` y `consumir_arrastre()`.

Nota importante:

- `CharacterBase` consume el arrastre desde `Controles_Tactiles`, no desde `Area_Camara`.
- `area_camara.gd` puede estar redundante tras la creacion de `controles_tactiles.gd`.
- Si se limpia el proyecto, revisar si `Area_Camara` sigue siendo necesaria.

### `scripts/ui/boton_tactil_visual.gd`

Responsabilidades:

- Renderizar los botones táctiles utilizando la suite completa de texturas gráficas de `assets/ui/controles/`:
  - Salto: `salto_vivo.png` y `salto_fantasma.png`.
  - Acción / Interactuar: `accion_vivo.png` y `accion_fantasma.png`.
  - Cambio de Personaje: `boton_cambio_vivo.png` y `boton_cambio_fantasma.png`.
  - Pausa: `boton_pausa.png`.
- Conmutar automáticamente los sprites en tiempo real según el personaje activo (Vivo vs Fantasma).
- Centrar y escalar automáticamente los sprites gráficos con los radios de interacción (`CircleShape2D`).
- Proporcionar respuesta visual táctil interactiva al presionar (click feedback al 92%).
- Gestionar los estados visuales especiales de la habilidad espectral del fantasma (anillo de pulso activo y arco de cooldown circular sobre el botón de acción).

## 8. Sistema Multijugador

### `scripts/core/red_manager.gd`

Es Autoload con nombre `RedManager`.

Responsabilidades:

- Administrar la conexión multijugador en modo Local (LAN P2P) y en modo Online (Servidor de Matchmaking Dedicado).
- Auto-descubrimiento en red local (LAN) usando broadcast/listener UDP en el puerto 7001.
- Matchmaking online mediante servidor dedicado de salas (puerto 7000, IP 134.65.24.63) usando RPCs de sincronización.
- Registrar referencias a `Jugador` y `Fantasma`.
- Asignar autoridad multiplayer y gestionar la carga/sincronización de niveles.

Constantes de red:

```gdscript
const PORT = 7000           # Puerto para la partida ENet (P2P y Matchmaking)
const PORT_UDP_LAN = 7001   # Puerto para la transmisión UDP en red local
```

Flujo en modo Local (LAN):
- **Host**: Llama a `crear_partida()`, levanta el servidor ENet, inicia un emisor UDP (`iniciar_lan_broadcaster()`) enviando su IP local periódicamente.
- **Cliente**: Llama a `iniciar_lan_listener()` para escuchar emisiones UDP, recupera las partidas locales disponibles, permite seleccionar una IP y llama a `unirse_a_partida(ip)`.

Flujo en modo Online (Matchmaking):
- **Clientes**: Conectan al servidor dedicado (`134.65.24.63`). Entran a un panel de salas y pueden crear o unirse a salas existentes (`rpc_crear_sala`, `rpc_unirse_a_sala`).
- **Transición P2P**: Al iniciar la partida en una sala llena, el servidor dedicado ejecuta `rpc_solicitar_inicio_p2p` indicando a ambos clientes que se desconecten del servidor y que el Host de la sala abra un servidor P2P local. El cliente recibe la IP pública del Host a través del servidor y se conecta a él directamente.

Reglas de autoridad:

- Host ID 1: Jugador Vivo.
- Cliente: Fantasma.
- Cada personaje solo procesa `_physics_process` si `is_multiplayer_authority()` es true.

Punto delicado:

- La escena contiene ambos personajes en ambos peers.
- La cámara actual se activa/desactiva con autoridad local.
- Si se agregan mas niveles, `RedManager` deberia persistir y volver a registrar personajes al cargar escena.

## 9. Sincronizacion De Posicion

Tanto `jugador.tscn` como `fantasma.tscn` tienen `MultiplayerSynchronizer`.

Propiedades sincronizadas:

- `position`.
- `rotation`.

No se sincronizan directamente:

- velocidad.
- saltos.
- estado de aura.
- entorno visual.
- UI.

El estado de plataformas se sincroniza con RPC desde `Fantasma`.

## 10. Sistema De Plataformas

El sistema de plataformas espirituales está completamente refactorizado bajo un esquema desacoplado y orientado a eventos mediante Grupos de Godot 4 y RPCs en un entorno multijugador:

### Plataformas (PlataformaAura)

`scripts/objects/plataforma_aura.gd`:

- Cada plataforma del plano espiritual hereda de `StaticBody3D` (clase `PlataformaAura`) y pertenece al grupo global `"plataformas_aura"`.
- Tiene un área de detección dinámica (`Area3D` interna llamada `AreaContacto`) que duplica y expande ligeramente su colisión física. Esta área detecta la presencia del fantasma (capa 3) sin fallas físicas ni parpadeos al moverse.
- Expone la función `@rpc("any_peer", "call_local", "reliable") func rpc_sincronizar_estado(activo: bool)` para aplicar local e individualmente su estado físico (`collision_layer` y `collision_mask`) y visual (opacidad recursiva de sus materiales).

### NivelBase (Ciclo de Vida y Estandarización de Niveles)

`scripts/core/nivel_base.gd`:

- Hereda de `Node3D` con `class_name NivelBase`. Reemplaza la funcionalidad del antiguo `administrador_plataformas.gd`.
- **Inicialización de Plataformas**: Al arrancar el nivel (`_ready`), escanea de forma recursiva la jerarquía, detecta las plataformas espirituales (capa 3), les adjunta dinámicamente el script `PlataformaAura` si no lo tienen y las registra en el grupo `"plataformas_aura"`.
- **Optimización de Culling**: Invoca automáticamente a `OptimizadorCulling.optimizar_nivel(self)` para habilitar frustum culling, oclusión y agrupar mallas estáticas.
- **Validación de Contrato de Nivel**: Verifica la existencia de los nodos esenciales (`Vivo`, `Fantasma`, `HUD`, `Goal`) emitiendo advertencias claras si algún componente falta en la escena.
- **Puntuación y Coleccionables**: Cuenta automáticamente todas las monedas (`Coin`) presentes en el nivel y llama de forma diferida a `ScoreManager.iniciar_nivel(total_monedas)`.
- **Ganchos Virtuales**: Expone `_al_iniciar_nivel()` y `_al_terminar_nivel()` para que cada nivel hijo extienda lógica particular sin romper el contrato base.

### Fantasma

`scripts/characters/fantasma.gd`:

- Como autoridad del multijugador, monitoriza en cada tick de física si está en contacto con alguna plataforma del grupo `"plataformas_aura"` consultando su área de detección.
- Si el fantasma la toca y su habilidad de aura está activa, refresca un temporizador de contacto con amortiguación (`BUFFER_CONTACTO_PLATAFORMA = 0.25` segundos) para evitar pérdidas de colisión transitorias al moverse.
- Sincroniza el estado llamando a `plataforma.rpc_sincronizar_estado.rpc(true)` si la habilidad está activa y hay contacto, o `false` en caso contrario (desactivándose para el vivo cuando se apaga la habilidad o se pierde el contacto).

## 10.1 Mecánicas Interactivas y Puzles Cooperativos

Se han diseñado e implementado 6 componentes interactivos modulares (`scripts/objects/` y `scenes/components/`) para enriquecer las mecánicas de cooperación asimétrica entre el Jugador Vivo y el Fantasma:

### 1. Caja Empujable (`caja_empujable.gd` / `caja_empujable.tscn`)
- **Física**: `RigidBody3D` con masa equilibrada, fricción moderada y restricciones angulares (`axis_lock_angular_*`) para prevenir vuelcos involuntarios.
- **Interacción**: Empujable físicamente por el Jugador Vivo mediante impulsos calculados en `CharacterBase._physics_process` (`aplicar_empuje(fuerza, direccion)`).
- **Utilidad**: Bloquea pasos, sirve de escalón para alcanzar salientes y presiona placas de presión o interruptores de suelo.
- **Sincronización**: Estado físico replicado con autoridad de red o `MultiplayerSynchronizer`.

### 2. Plataforma de Colapso (`plataforma_colapso.gd` / `plataforma_colapso.tscn`)
- **Física y Detección**: `StaticBody3D` con colisión en Capas 1 (Mundo) y 2 (Vivo), dotada de un `Area3D` superior de detección.
- **Mecánica**: Al ser pisada por el Vivo, inicia una secuencia de advertencia con vibración (`tiempo_aviso`), colapsa deshabilitando su colisión y desvaneciéndose visualmente (`tiempo_colapso`), y se restaura automáticamente.
- **Sinergia con Fantasma (Éxtasis / Estasis)**: Incluye funciones `congelar_estasis()` y `descongelar_estasis()`. Si el Fantasma activa su aura o un `AnclaEstasis` cerca de la plataforma, el temporizador de colapso o caída se congela en el tiempo, permitiendo al Vivo cruzar tramos imposibles.
- **Red**: Sincronización de eventos mediante RPCs confiables `@rpc("call_local", "reliable")`.

### 3. Muro Agrietado (`muro_agrietado.gd` / `muro_agrietado.tscn`)
- **Física**: `StaticBody3D` destructible en Capa 1 y 2.
- **Mecánica**: Requiere impactos o golpes contundentes del Jugador Vivo (`recibir_impacto(fuerza)`). Cuenta con puntos de resistencia (`salud`).
- **Feedback**: Sacudida de impacto procedimental y al destruirse genera una explosión de partículas (`CPUParticles3D`/`GPUParticles3D`) desactivando sus colisiones.
- **Red**: Notificación RPC a todos los clientes (`destruir_muro`).

### 4. Manivela Continua (`manivela_continua.gd` / `manivela_continua.tscn`)
- **Mecánica**: Requiere que un jugador mantenga presionado el botón de interactuar dentro de su `Area3D` para girar la manivela progresivamente de 0.0 a 1.0.
- **Comportamiento**: Si el jugador suelta el botón o se aleja antes de llegar al 100%, la manivela retrocede elásticamente a su posición inicial, salvo que esté congelada en el tiempo por el Fantasma (`congelar_estasis()`).
- **Señales**: Emite `progreso_cambiado(progreso)` y `completado()` para accionar compuertas, puentes o elevadores.

### 5. Palanca Interactiva (`palanca_interactiva.gd` / `palanca_interactiva.tscn`)
- **Mecánica**: Interruptor conmutable (`Area3D`) con soporte para modo biestable (toggle on/off) o con temporizador de retorno automático (`tiempo_retorno`).
- **Soporte Co-op**: Configurable para interacción física del Vivo, interacción espiritual del Fantasma o ambas.
- **Feedback**: Animación de rotación interpolada (`Tween`) y luz indicadora de estado (rojo = inactivo, verde = activo).
- **Señales y Red**: Emite `palanca_activada(nuevo_estado)` y sincroniza el cambio vía RPC.

### 6. Ancla de Estasis (`ancla_estasis.gd` / `ancla_estasis.tscn`)
- **Mecánica Espiritual**: `Area3D` configurada en Capa 4 (Aura). Reacciona a la presencia del campo de aura del Fantasma.
- **Sinergia Cooperativa**: Al recibir la energía del aura, el ancla entra en estado de resonancia y propaga la congelación temporal (`congelar_estasis()`) a todos los nodos vinculados en su lista (`nodos_afectados`: plataformas móviles, manivelas en progreso, plataformas de colapso).
- **Finalización**: Cuando el Fantasma apaga su aura o se retira del radio, el ancla descongela suavemente los mecanismos.

## 11. Flujo General De Juego

```text
Inicio en escena menu_inicio.tscn
  El jugador elige entre "Modo Local (LAN)" y "Modo Online (Internet)"

Opción A: Modo Local (LAN)
  1. El Host crea la partida. Se inicia el servidor local y el broadcast UDP.
  2. El Cliente inicia el listener UDP y escanea la red local.
  3. Al descubrirse la partida local, el Cliente presiona Conectar o introduce la IP del Host.
  4. Ambos entran al Lobby. Eligen personaje (Vivo o Fantasma), el Cliente se prepara, y el Host inicia.

Opción B: Modo Online (Matchmaking)
  1. Ambos se conectan automáticamente al servidor dedicado en la IP 134.65.24.63.
  2. Uno de los dos crea una sala con un nombre descriptivo; el otro la ve en la lista de salas y se une.
  3. En la sala del lobby, eligen personaje, configuran el modo (Historia o Libre) y el Cliente se prepara.
  4. El Host inicia la partida. El servidor dedicado realiza el redireccionamiento P2P desconectándolos y forzando al Host a abrir el puerto para que el Cliente se conecte directamente usando su IP pública.

Durante juego
  CharacterBase procesa cámara, salto y movimiento del personaje local.
  Jugador Vivo realiza plataformeo físico (Capa 2).
  Fantasma se mueve en capa espiritual (Capa 3), salta alto y flota en su caída.
  Fantasma activa habilidad de Aura, lo cual recalcula en tiempo real el rango.
  Las plataformas espirituales entran en el rango de Aura y se activan/desactivan mediante RPCs sincronizados en red.
  Los jugadores recogen monedas (sincronizadas por RPC y ScoreManager).
  Ambos entran en la zona del Goal a la vez y se cambia de escena de manera sincronizada.
```

## 12. Diferencias Actuales Entre Personajes

| Sistema | Jugador Vivo | Fantasma |
| --- | --- | --- |
| Script | `jugador.gd` | `fantasma.gd` |
| Base | `CharacterBase` | `CharacterBase` |
| Collision layer | Capa 2 (`Plano_Fisico`) | Capa 3 (`Plano_Espiritual`) |
| Collision mask | Capas 1, 2, 4 | Capas 1, 3, 4 |
| Colision mutua | No colisionan entre si | No colisionan entre si |
| Saltos | 2 | 1 |
| Altura salto | Normal | Alta |
| Caida | Rapida/fisica | Lenta/levitacion |
| UI | Amarilla/original | Azul por shader |
| Vision | Normal | Azul espiritual (cull_mask excluye capa 4) |
| Habilidad | Ninguna especial todavia | Aura temporal |
| Plataformas | Solo usa activas | Detecta/activa con aura |
| Monedas | Ve y recoge | Recoge pero NO ve (cull_mask) |
| Red | Host ID 1 | Cliente |

## 13. Convenciones Importantes Para Futuras IA

Seguir estas reglas antes de modificar:

1. Leer este documento y `DOCUMENTACION_PROYECTO.md`.
2. Revisar `project.godot` para confirmar Autoloads, inputs y escena principal.
3. No duplicar movimiento en personajes. Usar `CharacterBase`.
4. No mover scripts de logica a `scenes/`.
5. No conectar UI directamente desde componentes de habilidad.
6. Usar senales para comunicacion de abajo hacia arriba.
7. Usar llamadas directas solo de arriba hacia abajo cuando el padre controla al hijo.
8. Respetar autoridad multiplayer: todo input local debe estar protegido con `is_multiplayer_authority()`.
9. Antes de cambiar plataformas, revisar tanto `fantasma.gd` como `nivel_base.gd`.
10. Si se agregan plataformas de aura, marcarlas con layer o mask `Plano_Espiritual`; el nombre ya no importa.
11. Si se agregan nuevos personajes o habilidades, crear componentes hijos como `HabilidadAura`.
12. Si se modifica la jerarquia de la escena de nivel, actualizar rutas relativas en `CharacterBase` y UI.

## 14. Puntos Delicados Y Riesgos

### Inputs de movimiento

Se ha migrado el uso de las acciones por defecto (`ui_left`, `ui_right`, `ui_up`, `ui_down`) a las acciones personalizadas del Input Map (`mover_izquierda`, `mover_derecha`, `mover_adelante`, `mover_atras`) en `CharacterBase.obtener_direccion_movimiento()`.

Estado:

- **Resuelto**. Las acciones de WASD y del joystick táctil virtual se han mapeado a las acciones personalizadas para mantener una consistencia completa y asegurar que el personaje responde correctamente a la configuración personalizada.

### Duplicidad de plataformas

`NivelBase` inicializa y decora plataformas una sola vez al cargar (`_ready()`), mientras que `Fantasma` sincroniza sus activaciones con RPC según la presencia del aura.

Estado:

- **Resuelto**. `NivelBase` únicamente decora y agrupa las plataformas en `"plataformas_aura"` durante el arranque, eliminando redundancias y llamadas duplicadas.

Solucion recomendada:

- Centralizar aplicacion de plataformas en un solo sistema.

### Deteccion por colision espiritual

Las plataformas se detectan por capa o mascara espiritual, no por nombre.

Riesgo:

- Una plataforma sin `collision_layer` o `collision_mask` espiritual no sera registrada por el Fantasma.

Solucion recomendada:

- Asegurar que toda plataforma de aura use `CAPA_ESPIRITUAL = 4` / layer 3 `Plano_Espiritual`, o migrar en el futuro a grupos de Godot si se quiere una marca semantica mas explicita.

### UI por rutas relativas

`CharacterBase` espera `../Controles_Tactiles`.

Riesgo:

- Si se reorganiza el nivel, la camara tactil y joystick dejan de funcionar.

Solucion recomendada:

- Usar grupo `ui_controles_tactiles` o inyeccion desde `RedManager`.

### Conexión P2P detrás de NAT / Cortafuegos

En el modo online, la conexión definitiva de juego se realiza directamente P2P (entre el cliente y el host).

Riesgo:

- Si el Host tiene cortafuegos estrictos (como el de Windows Defender) o su router bloquea puertos entrantes UDP, la conexión P2P fallará al iniciar la partida.

Solución recomendada:

- Asegurar que la configuración UPNP (`upnp_setup()`) se ejecute correctamente.
- Agregar reglas al Firewall de Windows para permitir tráfico UDP/TCP en los puertos 7000 y 7001.
- Habilitar DMZ o reenvío manual de puertos (port forwarding) en el puerto 7000 UDP en el router del Host.

### Godot en PATH

En la terminal usada durante esta documentacion, `godot` no estaba disponible en PATH.

Riesgo:

- No se pudo validar el proyecto desde consola con Godot.

Solucion recomendada:

- Agregar Godot al PATH o documentar ruta exacta del ejecutable.

## 15. Roadmap Recomendado

Prioridad alta:

1. Cambiar input de movimiento para usar las acciones personalizadas `mover_*`.
2. Unificar sistema de plataformas para evitar duplicidad.
3. Crear barra/indicador de energia del aura en UI.
4. Crear menu principal real para Host/Join e IP.
5. Validar red en dos instancias de Godot.
6. Agregar UI de puntuacion (Label) que escuche `ScoreManager.score_changed`.

Prioridad media:

1. Evaluar si conviene migrar plataformas de deteccion por colision a grupos.
2. Agregar particulas:
   - polvo al Jugador Vivo;
   - rastro espectral al Fantasma.
3. Implementar muerte/respawn sincronizado.
4. Crear primera sala puzzle cooperativa.
5. Separar entornos visuales en recursos `.tres` bien nombrados.
6. Crear escenas `.tscn` para Coin y Goal con nodos preconfigurados (Area3D + CollisionShape3D + MeshInstance3D).
7. Agregar efectos visuales/sonido a la recogida de monedas y al completar nivel.

Prioridad baja:

1. Mejorar materiales y modelos temporales.
2. Agregar sonidos de salto, aura y activacion de plataformas.
3. Agregar feedback visual cuando una plataforma entra en rango del aura.
4. Considerar pantalla de victoria/resumen al completar nivel antes de cambiar escena.

## 16. Como Agregar Una Nueva Habilidad

Patron recomendado:

1. Crear script en `scripts/characters/`, por ejemplo `habilidad_nueva.gd`.
2. Crear un nodo hijo en la escena del personaje.
3. El componente maneja su estado interno.
4. El componente emite senales.
5. El personaje conecta esas senales.
6. La UI escucha senales publicas del personaje, no del componente.

Ejemplo conceptual:

```text
Input local en Fantasma
  -> fantasma.gd llama habilidad.intentar_activar()
  -> habilidad emite estado_cambiado
  -> fantasma.gd emite senal publica
  -> controles_tactiles.gd actualiza UI
```

## 17. Como Agregar Una Nueva Plataforma Cooperativa

Forma actual:

1. Crear `StaticBody3D`.
2. Configurar `collision_layer` o `collision_mask` con `CAPA_ESPIRITUAL = 4` / layer 3 `Plano_Espiritual`.
3. Agregar `CollisionShape3D`.
4. Agregar `MeshInstance3D`.
5. Revisar que collision layer/mask iniciales permitan que el Fantasma la registre.

Forma recomendada futura:

1. Crear grupo `plataforma_aura`.
2. Agregar las plataformas a ese grupo.
3. Reemplazar busqueda por nombre con:

```gdscript
get_tree().get_nodes_in_group("plataforma_aura")
```

## 18. Como Probar Manualmente

Prueba local rapida:

1. Abrir el proyecto en Godot.
2. Ejecutar `mundo_pruebas.tscn`.
3. Usar F1 para iniciar Host.
4. Abrir segunda instancia del proyecto.
5. Usar F2 para conectar Cliente.
6. Verificar:
   - Host controla Jugador Vivo.
   - Cliente controla Fantasma.
   - Solo la camara del personaje local esta activa.
   - UI del Fantasma se vuelve azul.
   - Fantasma tiene un salto alto unico.
   - Fantasma cae lento.
   - Interactuar activa aura.
   - Plataformas con colision espiritual se vuelven solidas/visibles al entrar en radio.

Prueba de regresion recomendada:

- Mover ambos personajes.
- Saltar con ambos.
- Activar aura varias veces y esperar cooldown.
- Hacer que el Jugador Vivo intente usar plataforma inactiva y activa.
- Hacer caer personajes bajo `LIMITE_CAIDA_Y`.
- Confirmar que no se mueven ambos personajes desde una sola instancia.

## 19. Resumen De Estado Actual

Completado:

- Reorganizacion principal de carpetas.
- `RedManager` como Autoload.
- `ScoreManager` como Autoload (singleton de puntuacion).
- Base compartida `CharacterBase`.
- Jugador y Fantasma heredando de `CharacterBase`.
- Aura componentizada en `HabilidadAura`.
- UI desacoplada por senales para el estado del aura.
- Fantasma diferenciado con salto unico alto y caida lenta.
- Plataformas activables por aura con sincronizacion RPC.
- Camaras locales segun autoridad multiplayer.
- Sistema de monedas (`coin.gd`) con eliminacion sincronizada por RPC.
- Objetivo de nivel (`goal.gd`) que requiere ambos personajes para activarse, con cambio de escena sincronizado por RPC.
- Jugador y Fantasma NO colisionan entre si (capas 2 y 3 separadas, sin incluir la capa del otro en mask).
- Camera cull_mask del Fantasma excluye capa 4 → monedas/objetivo no se renderizan en su pantalla.
- Capa 4 (`Objetivo_Moneda`) creada y estandarizada para objetos coleccionables y objetivo.

Pendiente o mejorable:

- Unificar sistema de plataformas.
- Evaluar migración de detección por colisión a grupos.
- Cambiar input base a acciones `mover_*`.
- Barra visual de energía/cooldown del Fantasma.
- Respawn sincronizado por red al caer al vacío.
- Agregar UI de puntuacion (Label que escuche `ScoreManager.score_changed`).
- Crear escenas `.tscn` para Coin y Goal con nodos preconfigurados.
- Efectos visuales/sonido para recogida de monedas y completar nivel.
- Pantalla de victoria/resumen antes de cambiar escena.

## 20. Sistema De Objetos Interactivos (Nuevo)

### `scripts/objects/coin.gd`

Clase:

```gdscript
extends Area3D
```

Responsabilidades:

- Representar una moneda coleccionable.
- Incrementar la puntuacion mediante `ScoreManager`.
- Eliminarse de forma sincronizada en todos los peers via RPC.

Variable exportada:

- `value: int = 1` → puntos que otorga al recogerla.

Colisiones:

- `collision_layer = 1 << 3` → capa 4 (`Objetivo_Moneda`).
- `collision_mask = (1 << 1) | (1 << 2)` → detecta capas 2 (Jugador) y 3 (Fantasma).

Flujo:

1. Un personaje entra en el area.
2. Si el peer tiene autoridad, llama `ScoreManager.add_score(value)`.
3. Llama `rpc("_remover_para_todos")` para eliminar la moneda en todos los peers.
4. `queue_free()` local como respaldo.

Nota visual: la camara del Fantasma tiene `cull_mask` sin capa 4, por lo que las monedas no se ven en su pantalla, aunque puede recogerlas.

### `scripts/objects/goal.gd`

Clase:

```gdscript
extends Area3D
```

Responsabilidades:

- Representar el objetivo de nivel.
- Cambiar de escena solo cuando ambos personajes (Jugador y Fantasma) estan dentro simultaneamente.
- Sincronizar el cambio de escena en todos los peers.

Variable exportada:

- `next_scene_path: String = "res://scenes/levels/mundo_pruebas.tscn"` → ruta de la siguiente escena. Configurable desde el inspector.

Colisiones:

- `collision_layer = 1 << 3` → capa 4 (`Objetivo_Moneda`).
- `collision_mask = (1 << 1) | (1 << 2)` → detecta capas 2 y 3.

Flujo:

1. Cada vez que un personaje entra, se agrega a `_cuerpos_dentro`.
2. Cada vez que un personaje sale, se remueve de `_cuerpos_dentro`.
3. `_verificar_activacion()` comprueba si hay al menos un `Jugador` y un `Fantasma`.
4. Si ambos estan presentes y el peer tiene autoridad, llama `rpc("rpc_change_scene", next_scene_path)`.
5. El RPC ejecuta `get_tree().change_scene_to_file(path)` en todos los peers.

### `scripts/core/score_manager.gd`

Clase:

```gdscript
extends Node
```

Es Autoload con nombre `ScoreManager`.

Responsabilidades:

- Mantener las variables `score: int`, `score_vivo: int` y `score_fantasma: int`.
- Emitir las señales `score_changed(new_score)`, `score_vivo_changed(new_score)` y `score_fantasma_changed(new_score)` al incrementar.
- Métodos `add_score(value)`, `add_score_vivo(value)` y `add_score_fantasma(value)` para sumar puntos, los cuales están sincronizados a través de la red P2P mediante llamadas RPC (`rpc_add_score`, etc.) asegurando que ambos jugadores vean los mismos marcadores.

---

## HUD y Contador de Monedas Asimétrico (`scenes/ui/controles_tactiles.tscn` / `controles_tactiles.gd`)

- Agregamos un marcador visual asimétrico en la esquina superior izquierda del HUD táctil.
- **Rol de Vivo**: Se configura automáticamente con la textura de la moneda de rubí (`AncientCoinRuby`), se modula a color **Rojo**, muestra el texto inicial como `"Esencias de Vida: 0"`, y se conecta a la señal `score_vivo_changed` de `ScoreManager`.
- **Rol de Fantasma**: Se configura automáticamente con la textura de la moneda de esmeralda (`AncientCoinEmerald`), se modula a color **Verde**, muestra el texto inicial como `"Fragmentos Espectrales: 0"`, y se conecta a la señal `score_fantasma_changed` de `ScoreManager`.
- **Menú de Pausa**: Agrupado bajo un único botón de **Pausa** en la esquina superior derecha que despliega el panel de pausa (`Panel_Pausa`). Desde aquí se puede reanudar el juego (Continuar), reiniciar al punto de control (solo reubica a los personajes a su checkpoint sin reiniciar el nivel ni los mecanismos), reiniciar el nivel completo (`Boton_Reiniciar_Nivel`), abrir el sub-panel de Ajustes (`Panel_Opciones`), entrar al Modo Foto o desconectarse de forma limpia y salir al menú principal (llamando a `RedManager.desconectar()`).

---

## Nuevas Escenas y Scripts de Entorno Reutilizables

### 1. Moneda Vivo (`scenes/components/coleccionables/moneda_vivo.tscn` / `moneda_vivo.gd`)
- Moneda en Capa 4, detecta solo al Vivo (Capa 2). Suma score en el `ScoreManager` de forma sincronizada y se autodestruye mediante RPC. Gira constantemente en su eje Y.
- **Adaptación Visual Espectral**: Cuando es observada desde la perspectiva del Fantasma (en multijugador o en un solo jugador al alternar reino), se modula dinámicamente con un material azul espiritual brillante y una luz `OmniLight3D` cian, mientras que el Vivo la observa en su tono dorado cálido original.

### 2. Moneda Fantasma (`scenes/components/coleccionables/moneda_fantasma.tscn` / `moneda_fantasma.gd`)
- Moneda en Capa 4, detecta solo al Fantasma (Capa 3). Es invisible para el Vivo (ya que se modula a la Capa Visual 3 y la cámara del Vivo la excluye). Gira constantemente en su eje Y.

### 3. Caja Empujable (`scenes/components/mecanismos/caja_empujable.tscn` / `caja_empujable.gd`)
- RigidBody3D en Capa 2. Se congela localmente en el Cliente (`freeze = true`) y el movimiento se simula solo en el Servidor, enviándose a los clientes mediante `MultiplayerSynchronizer`.
- Los personajes aplican fuerzas mediante el RPC `rpc_aplicar_impulso` en el servidor, garantizando que el Cliente también pueda empujar la caja.

### 4. Meta de Nivel (`scenes/components/metas/goal.tscn` / `goal.gd`)
- Area3D en Capa 4. Lleva un registro indexado de cuerpos dentro del área. Si el Vivo y el Fantasma están dentro simultáneamente, realiza la transición de escena a través de `RedManager.completar_nivel()` o RPC a todos los peers.

### 5. Clase Base: Elemento Interactivo (`scripts/objects/elemento_interactivo_base.gd`)
- Clase base para puertas y plataformas espirituales.
- Expone un array de disparadores `disparadores_objetivo` y una condición lógica de combinación (`condicion_combinacion` tipo AND o OR) en el Inspector.
- Conecta dinámicamente señales mediante Callables en Godot 4.7 y sincroniza el estado en multijugador P2P usando el RPC `rpc_sincronizar_estado`.

### 6. Puerta Interactiva (`scenes/components/mecanismos/puerta_interactiva.tscn` / `puerta_interactiva.gd`)
- Hereda de `elemento_interactivo_base.gd`. Al activarse por sus disparadores, se desplaza suavemente vía `Tween` y desactiva su colisión.

### 7. Plataforma Espiritual Base (`scenes/components/plataformas/plataforma_espiritual_base.tscn` / `plataforma_espiritual_base.gd`)
- Hereda de `elemento_interactivo_base.gd`. Al activarse, se vuelve visible (opacidad 100%) y activa colisión en Capas 2 y 3. Al desactivarse es invisible e intangible.

### 8. Disparadores y Mecanismos Físicos y Espirituales
- **Botón de Presión (`scenes/components/mecanismos/boton_presion.tscn` / `boton_presion.gd`)**: Emite señales al ser pisado por el Vivo o la Caja.
- **Interruptor de Aura (`scenes/components/mecanismos/interruptor_aura.tscn` / `interruptor_aura.gd`)**: Emite señales cuando el Fantasma está cerca y su habilidad de aura está activa.
- **Palanca Interactiva (`scenes/components/mecanismos/palanca_interactiva.tscn` / `palanca_interactiva.gd`)**: Mecanismo físico que el Vivo acciona con el botón de Interactuar. Soporta modo conmutador On/Off o temporizado con auto-retorno.
- **Manivela Continua (`scenes/components/mecanismos/manivela_continua.tscn` / `manivela_continua.gd`)**: Mecanismo de torno que el Vivo opera manteniendo presionado Interactuar para mover plataformas/compuertas (0% a 100%), desenrollándose si se suelta. Soporta congelamiento por Aura del Fantasma.
- **Muro Agrietado Destructible (`scenes/components/mecanismos/muro_agrietado.tscn` / `muro_agrietado.gd`)**: Bloqueo de piedra física que el Vivo destruye ejecutando su Embate Físico hacia adelante.
- **Ancla de Éxtasis / Congelamiento (`scenes/components/mecanismos/ancla_estasis.tscn` / `ancla_estasis.gd`)**: Componente que al recibir el pulso de Aura del Fantasma, congela en el tiempo el mecanismo o plataforma asignado por X segundos (congelando caídas, rotaciones y retrocesos).

### 9. Habilidades Definitivas de los Personajes
| Personaje | Plano | Habilidad Activa (Botón Acción) | Movilidad Especial |
| :--- | :---: | :--- | :--- |
| **Jugador Vivo** | Físico (Capa 2) | **Accionar Mecanismos** (Palancas, Manivelas) o **Embate Físico** (Tackle rompe-muros e impulso) | Doble Salto ágil |
| **Fantasma** | Espiritual (Capa 3) | **Aura de Resonancia y Éxtasis** (Materializa plataformas, activa interruptores y congela mecanismos en el tiempo) | Levitación / Planeo lento con salto alto |


## 21. Sistemas de Peligros, Hápticos y Multimedia (Versión 1.0.1)

### 1. Peligro Espiritual: Torbellino (`scenes/components/peligros/torbellino.tscn` / `torbellino.gd`)
- **Propósito**: Vórtice dinámico de viento espectral que afecta principalmente a entidades incorpóreas (como el Fantasma).
- **Física de Succión**:
  - `radio_influencia = 4.2`: Radio donde los personajes son capturados.
  - `fuerza_succion_horizontal = 14.0`: Fuerza atractora radial que arrastra hacia el ojo de la tormenta.
  - `fuerza_giro_tangencial = 11.0`: Fuerza tangencial ortogonal que genera una órbita centrípeta en sentido horario.
  - `fuerza_arrastre_vertical = 10.0`: Fuerza descendente continua para evitar que el Fantasma eluda el peligro planeando indefinidamente.
- **Absorción y Expulsión**:
  - `radio_nucleo = 1.3`: Centro del embudo donde el personaje es absorbido en órbita descendente controlada (`ser_absorbido_en_vortice`).
  - `duracion_absorcion = 1.1s`: Tiempo de giro en el núcleo antes de la expulsión.
  - `fuerza_expulsion_vertical = -18.0`: Impulso descendente potente que expulsa al personaje por la base inferior del tornado directamente hacia el abismo (`y_salida = centro_y - (altura * 0.5) - 0.35`).
- **Renderizado Anti-Culling y Variedad Visual**:
  - Posee tres emisores `CPUParticles3D` con mallas procedurales de rocas (`m_roca_vortice_a.tres`, `m_roca_vortice_b.tres`, `m_roca_vortice_c.tres`).
  - Todas las partículas configuran `local_coords = true`, `ignore_occlusion_culling = true`, `extra_cull_margin = 4.0` y un `visibility_aabb` generoso `AABB(-4, -4, -4, 8, 8, 8)` para asegurar que las rocas no desaparezcan cuando el jugador gira la cámara.
- **Pruebas Automatizadas**: Implementadas en `tests/test_torbellino.gd`.

### 2. Motor Háptico Dinámico y Continuo (`scripts/core/vibration_manager.gd`)
- **Autoload Global**: Registrado como `VibrationManager`. Administra la vibración en hardware móvil (`Input.vibrate_handheld`) y mandos (`Input.start_joy_vibration`).
- **Arquitectura de Efectos Continuos**:
  - En lugar de pulsos aislados, soporta un diccionario `_efectos_continuos` procesado en `_process(delta)`.
  - Permite modular dinámicamente intensidad, cadencia entre pulsos y motores débiles/fuertes.
- **Catálogo de Presets Hápticos**:
  - `iniciar_vibracion_puerta(id, tiempo, proximidad)` / `detener_vibracion_puerta(id, con_impacto, factor)`: Rumble continuo durante la apertura/cierre de compuertas pesadas con choque seco final.
  - `iniciar_vibracion_aura(intensidad)` / `actualizar_intensidad_aura(ratio)` / `detener_vibracion_aura(con_desvanecimiento)`: Resonancia espectral que vibra al unísono con el radio del campo de fuerza.
  - `actualizar_succion_torbellino(factor)` / `iniciar_vibracion_torbellino_atrapado()` / `vibrar_expulsion_torbellino()`: Transición desde ligera brisa táctil hasta sacudida violenta y detonación háptica de salida.
  - `vibrar_manivela_giro()`: Tic mecánico rítmico cada 0.16s al girar una manivela o cabestrante.
  - `vibrar_manivela_bloqueo()`: Impacto sólido cuando el mecanismo alcanza el 100%.
  - `iniciar_vibracion_empuje_caja()` / `detener_vibracion_empuje_caja()`: Fricción continua al desplazar cajas sobre superficies rugosas.
  - `vibrar_salto()`, `vibrar_aterrizaje(intensidad)`, `vibrar_embate()`, `vibrar_coleccionable()`, `vibrar_dano()`.
- **Persistencia**: Guarda el estado On/Off en `user://opciones.cfg` (sección `[juego]`, clave `vibracion_habilitada`).

### 3. Modo Foto Multi-Plataforma (`scripts/ui/modo_foto.gd`)
- **Permisos Móviles**: Llama automáticamente a `OS.request_permissions()` en dispositivos Android para acceder al almacenamiento externo.
- **Guardado Dual Confiable**:
  - Almacenamiento primario en espacio de la aplicación (`user://fotos/`).
  - Almacenamiento secundario en la galería de imágenes del dispositivo (`OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)/ProyectoLimbo/`).
- **Feedback Visual y Háptico**: Destello blanco de obturador, sonido de cámara y pulso háptico instantáneo al tomar la captura.

### 4. Vegetación Desacoplada y Recursos `.res` (`scripts/entorno/vegetacion/recurso_datos_pasto.gd`)
- **Arquitectura de Almacenamiento Separado**:
  - En lugar de serializar arrays gigantescos de matrices `Transform3D` dentro de los archivos `.tscn` de cada nivel, los datos de pasto pintados se persisten en recursos binarios externos `pasto_<nivel>_datos.res`.
  - Reduce drásticamente el peso del archivo `.tscn` y los conflictos en control de versiones Git.
- **Pincel en Editor (`addons/pincel-pasto/plugin.gd`)**:
  - Pincel en tiempo de diseño con control de radio, densidad de instancias, filtros de pintado por objetos (`solo_pintar_en_objetos`) y exportación/importación instantánea al `.res`.
- **Rendimiento en Shaders**:
  - `pasto_estilizado.gdshader`: Viento continuo y flexión física reactiva ante la proximidad de los personajes calculada con distancias euclidianas cuadráticas optimizadas (`inversesqrt`, pre-cálculo de escala inversa).

### 5. Sistema de Cielos Estilizados Dinámicos (`shaders/entorno/cielo/cielo_estilizado_nubes.gdshader`)
- **Shader de Domo Atmosférico**:
  - Genera gradientes de cielo cenit-horizonte modulados por exponenciales, suelo y efecto horizonte.
  - Soporte de disco y halo solar configurable o modo lunar místico nocturno.
- **Nubes Procedurales Optimizadas**:
  - Muestreo rápido con textura de ruido seamless `ruido_nubes_seamless.png` para evitar ruido fractual en GPU móvil.
  - Dirección de viento vectorial unificada: `vec2(0.868, 0.496)` compartida entre los materiales de cielo de los reinos (`cielo_vivo_mat.tres`, `cielo_fantasma_mat.tres`, `cielo_limbo_mat.tres`).

### 6. Shader de Follaje de Viento y Anclaje Procedural a Ramas (`shaders/entorno/arboles/follaje_viento.gdshader`)
- **Anclaje Procedural Híbrido a Ramas**:
  - Los árboles de otoño usan un sombreado de viento basado en altura de copa y anclaje de ramas.
  - Para modelos con Vertex Colors pre-calculados (`COLOR.r < 0.98`), se utiliza el valor nativo sin coste en vertex shader.
  - Para modelos nuevos o re-exportados desde Blender sin vertex colors (`COLOR.r >= 0.98`), el shader evalúa dinámicamente la distancia mínima al array estático de 14 nudos de ramas (`RAMAS[14]`), fijando la base de las tarjetas de hojas a la madera estática e impidiendo desprendimientos visuales.

### 7. Catálogo de Niveles, Plantilla y Transiciones (`scripts/core/catalogo_niveles.gd`)
- **Autoload Global `CatalogoNiveles`**:
  - Mantiene el orden de progresión oficial, rutas de escenas de nivel, nombres y estados de bloqueo.
- **Plantilla de Nivel (`scenes/levels/plantilla_nivel.tscn`)**:
  - Escena base pre-configurada que implementa el contrato contractual de `NivelBase`: puntos de spawn para Vivo y Fantasma, iluminación ambiental, HUD táctil, `Goal` de nivel y límites de caída.
- **Motor Jolt Physics 3D**:
  - Configurado en `project.godot` con límites de 4096 cuerpos rígidos y 16384 pares de contacto para máxima fidelidad física.

### 8. Cámara Inteligente Predeterminada 9:16 y Ajustes de Grabación (`scripts/core/camara_config_manager.gd`, `scripts/base/character_base.gd`)
- **Cámara Predeterminada para Shorts / Video Vertical (9:16)**:
  - La posición de la cámara del juego se configuró como el estándar definitivo y predeterminado en todo el proyecto (`CharacterBase`, `jugador.tscn`, `fantasma.tscn`). Se eliminó toda la lógica previa de alternancia y cambio dinámico de modos de cámara:
    * `ALTURA_SPRING_ARM`: `0.65m` (eleva al personaje al tercio superior/central seguro, con amplio margen vertical).
    * `DISTANCIA_CAMARA`: `5.2m` (visibilidad amplia y clara de plataformas y entorno).
    * `PITCH_DEFECTO`: `-0.22 rad` (~ -12.6°) para visualizar claramente caídas y plataformas inferiores.
    * `V_OFFSET`: `-0.15m` asegurando que la interfaz y subtítulos de plataformas de video vertical no tapen a los personajes.
- **Herramientas de Apoyo a la Creación de Contenido en `CamaraConfigManager`**:
  - **Guía Visual 9:16**: Muestra barras laterales oscurecidas y retícula de encuadre en pantalla ancha.
  - **Ocultar Controles en Pantalla**: Esconde joysticks y botones de HUD dejando únicamente el botón de pausa accesible para capturas cinematográficas limpias.
  - **Panel de Ajustes de Video**: Simplificado en el HUD (`controles_tactiles.gd`) y menú principal (`menu_inicio.gd`), eliminando el botón de alternancia redundante.

### 9. Vórtice Volumétrico y Hojas Espectrales (`shaders/components/peligros/torbellino_espiritual.gdshader`)
- **Arquitectura Multi-Cinta y Fresnels Orgánicos**:
  - El torbellino espiritual combina tres fases de cintas helicoidales con torsiones sinusoidales y velocidades independientes.
  - Borde del cono difuminado con filo suave azul blanco y halo exterior envolvente mediante fresnels modulados por `irregularidad_borde`.
  - Disolución vaporosa en la cima (`difuminado_cima`) y corona de partículas en contacto con el suelo.
- **Partículas de Hojas en Órbita (`hojas_vortice_espectral.gdshader`)**:
  - Emisor `CPUParticles3D` con hojas translúcidas que giran en espiral ascendente/descendente reflejando el arrastre físico del viento vórtice.
- **Limitador de Brillo Fotométrico**:
  - Función analítica en fragment shader que acota el vector de salida `ALBEDO + EMISSION` antes de que el tonemapping y bloom sature los tonos cian a blanco puro.

### 10. Adaptabilidad Escalar Dinámica en Torbellinos (`scripts/components/peligros/torbellino.gd`)
- **Compensación de Deformación de Partículas**:
  - Al escalar una instancia del nodo `Torbellino` en el árbol de escena, `_actualizar_adaptacion_escala()` calcula la escala inversa local para cada emisor `CPUParticles3D`, garantizando que la escala global de las partículas de rocas y hojas sea siempre `Vector3(1, 1, 1)` (sin estiramientos indeseados).
- **Escala de Emisión y Densidad Proporcional**:
  - El radio y la altura del cono/anillo de emisión se expanden en función de `scale.xz` y `scale.y`.
  - La cantidad de partículas (`amount`) aumenta proporcionalmente al volumen para evitar vacíos visuales en tornados de gran escala.
- **Shader Parametrizado (`torbellino_espiritual.gdshader`)**:
  - Los uniformes `escala_y` y `escala_xz` reajustan la torsión angular y el número de cintas activas evitando que una escala alta diluya el detalle helicoidal.

### 11. Rendimiento y Escala 3D en `CamaraConfigManager`
- **Escalado Dinámico de Resolución 3D (`scaling_3d_scale`)**:
  - Soporta valores de 50% (máximo rendimiento en móviles de gama baja) hasta 200% (supermuestreo 4K en PC de gama alta).
- **Límite de Tasa de Refresco (`Engine.max_fps`)**:
  - Modos de 30, 60, 90 y 120 FPS persistidos en `user://opciones.cfg` (clave `limite_fps`).

### 12. Oclusión Stencil en Pasto Estilizado (`pasto_estilizado.gdshader`)
- **Control de Siluetas X-Ray**:
  - Gracias a `stencil_mode write, compare_always, 1;`, el renderizador de pasto escribe en el buffer de stencil impidiendo que la silueta espectral o física de los personajes se dibuje erróneamente sobre el pasto a sus pies, restringiendo el efecto únicamente a muros y oclusores reales.

### 13. Generador Procedural de Islas Flotantes y Addon Escultor (`scripts/entorno/isla_flotante.gd` / `addons/escultor-islas/`)
- **Arquitectura de Geometría Procedural Low-Poly**:
  - `IslaFlotante` genera en tiempo de diseño o ejecución geometría 3D facetada estilizada optimizada para móviles.
  - **Superficie Transitable y Faldón**: Genera la cima con material de hierba dorada (`m_isla_hierba.tres`) y un faldón perimetral de pasto colgante natural.
  - **Cuerpo Rocoso Inferior**: Cono invertido orgánico facetado con picos rocosos aleatorios y rocas satélite flotantes en órbita estática (`m_isla_roca.tres`).
  - **Presets y Personalización**: Presets de escala (`PEQUENA`, `MEDIANA`, `GRANDE`), estilos topográficos (`COLINA_SUAVE`, `PICO_ROCOSO`, `MESETA_TERRAZA`, `CORDILLERA_CRESTA`, `CRATER_VALLE`) y estilos de terrazas transitables (`TERRAZAS_CONCENTRICAS`, `ESCALONADO_DIRECCIONAL`, `PLATAFORMAS_ORGANICAS`, `MESETA_CENTRAL_ELEVADA`).
- **Addon Escultor de Islas (`addons/escultor-islas/`)**:
  - Plugin de editor para Godot 4 que agrega un pincel 3D interactivo en el viewport.
  - Permite esculpir la superficie de la isla seleccionada con modos de elevación, hundimiento, aplanado de terrazas y suavizado, regenerando instantáneamente la malla visual y su `ConcavePolygonShape3D` para colisiones físicas precisas.

## 22. Archivos Que Una IA Deberia Leer Primero

Orden recomendado:

1. `documentacion/DOCUMENTACION_TECNICA_ACTUAL.md`.
2. `project.godot`.
3. `scenes/levels/mundo_pruebas.tscn`.
4. `scripts/base/character_base.gd`.
5. `scripts/characters/jugador.gd`.
6. `scripts/characters/fantasma.gd`.
7. `scripts/characters/habilidad_aura.gd`.
8. `scripts/core/red_manager.gd`.
9. `scripts/core/score_manager.gd`.
10. `scripts/objects/coin.gd`.
11. `scripts/objects/goal.gd`.
12. `scripts/ui/controles_tactiles.gd`.
13. `scripts/core/nivel_base.gd`.

Con ese orden se entiende primero el objetivo, luego la configuracion, despues la escena principal y finalmente los sistemas que se comunican entre si.

### Red (WebRTC + Firebase Matchmaking)
- **Señalización**: Se usa Firebase Realtime Database (irebase_matchmaking.gd) para intercambiar SDP Offers/Answers y candidatos ICE. Se incluye un parámetro ?t= (Cache-buster) en las peticiones GET para evitar que las operadoras móviles almacenen en caché respuestas vacías.
- **WebRTC y NAT Traversal**: Para conectar jugadores a través de redes estrictas (CGNAT de operadoras móviles, VPNs Simétricas como ProtonVPN), se utiliza un servidor TURN (	urn:global.relay.metered.ca) configurado con TCP/UDP en los puertos 80 y 443.
- El uso de puertos HTTPS (443) y TCP es vital para perforar bloqueos corporativos o de VPN que de otra forma descartarían el tráfico UDP de WebRTC.
- **Consumo**: El servidor TURN solo consume datos (límite de 500MB en plan gratuito) cuando es estrictamente necesario. Conexiones locales o en redes amigables usarán STUN (P2P directo sin coste).


---

# Operación de multijugador EOS P2P

## Qué cambió

El modo Online ahora usa el socket `limbop2pv1`, espera a que EOS Connect entregue un Product User ID antes de crear el peer y publica salas con atributos de protocolo y nombre. Al unirse, el cliente debe entrar primero al lobby y el host solo acepta solicitudes P2P de miembros de ese lobby.

Las conexiones Online tienen un límite de 35 segundos. En NAT abierto o moderado se intenta la ruta directa y, si falla, se repite con `ForceRelays`. En NAT estricto, móvil, VPN o desconocido, se usa Epic Relay desde el primer intento. No es necesario abrir puertos ni configurar UPnP: eso no arregla CGNAT ni datos móviles.

## Configuración obligatoria en Epic Developer Portal

Esta configuración no puede corregirse desde el cliente. Antes de probar, confirma lo siguiente en el mismo producto de EOS que usan el editor y el APK:

1. En **Product Settings > Clients**, el `Client ID` activo debe tener una política de tipo **Peer2Peer**. Si se usa una política personalizada, debe permitir EOS Connect, Lobby y P2P; no habilites permisos que el juego no use.
2. Los dos ejecutables deben usar exactamente el mismo `Product ID`, `Sandbox ID`, `Deployment ID` y `Client ID`. Una mezcla entre credenciales de staging y producción no podrá verse ni conectar.
3. Para Android, el paquete debe incluir el SDK Android de EOS y las tres permisiones `INTERNET`, `ACCESS_NETWORK_STATE` y `ACCESS_WIFI_STATE`. La plantilla local ya contiene esta configuración y el proyecto exporta con Gradle y `arm64-v8a`.
4. Rota el `Client Secret` que estaba escrito en `scripts/core/eos_manager.gd` antes de distribuir o subir el repositorio. Mantén credenciales de desarrollo en `.env` (ahora ignorado por Git) y aplica el principio de privilegios mínimos a la Client Policy.

## Prueba de aceptación recomendada

1. Exporta e instala el mismo build actual en Android; los APK antiguos no ven las salas del nuevo protocolo.
2. Inicia una partida Online en Windows y verifica el mensaje `Sesión EOS lista` antes de crear la sala.
3. En Android, con datos móviles o una Wi-Fi distinta, refresca salas, entra a la sala y espera la pantalla de lobby.
4. En el log busca `Transporte EOS establecido por Epic Relay` o `ruta directa`. En datos móviles, `Epic Relay` es el resultado esperado.
5. Repite invirtiendo host y cliente, y una vez con ambos dispositivos en la misma Wi-Fi. Ninguna de las tres pruebas debe depender de redirección de puertos del router.

Si la sala se crea pero el log muestra `EOS no pudo iniciar sesión`, `No se pudo abrir el servidor EOS P2P` o `Solicitud P2P rechazada`, conserva el log completo y revisa primero las credenciales y la Client Policy. Si no aparece ninguna sala, ambos dispositivos no están apuntando al mismo sandbox/deployment o el host no consiguió publicar el lobby.


---


## 🚨 ADVERTENCIAS CRÍTICAS DE RED Y MULTIJUGADOR (¡No romper!) 🚨

### 1. EOS P2P y Epic Developer Portal
- El portal de Epic Games está configurado para habilitar automáticamente los servidores TURN (Relays) cuando se utiliza el tipo de política de cliente **Peer2Peer**. 
- Si la conexión online falla en redes móviles (CGNAT) con `Reason 7` o se queda colgada y da `Reason 3/Reason 2`, y sabes que tu código está bien, el problema **siempre será de infraestructura**. Revisa que el portal tenga los permisos habilitados y que la red móvil no bloquee los puertos UDP.
- **Nunca uses `ForceRelays` (Forzar Relays) en la misma red LAN para probar**, porque Epic rechazará la solicitud de relay (Hairpinning) y fallará instantáneamente con `Reason 7`. El código actual usa `AllowRelays` en el primer intento para permitir la conexión en la misma casa, y hace fallback a `ForceRelays` en el segundo intento. **Esta es la arquitectura definitiva, no la modifiques.**
- El host acepta las conexiones automáticamente en `_on_eos_incoming_connection_request` al momento (`eos_peer.accept_connection_request(remote_puid)`). No agregues retrasos ni comprobaciones asíncronas ahí porque romperán el flujo del SDK y causarán Timeouts.

### 2. Windows Firewall y Pruebas Locales (Zombis)
- Si intentas hostear desde PC y conectar desde un celular por Wi-Fi (LAN), **Windows Firewall bloqueará los paquetes UDP entrantes** y el celular no conectará. Tienes que apagar Windows Firewall o darle permiso explícito a Godot.
- Sin embargo, abrir 2 instancias de Godot en el **mismo PC** sí funciona porque usan el Localhost, el cual ignora el Firewall.
- Si en medio de las pruebas de red cierras la ventana bruscamente, el proceso `Godot` se puede quedar abierto en segundo plano (Zombi) ocupando el puerto de red e interceptando los paquetes. Si de repente el juego local deja de funcionar, revisa el Administrador de Tareas y mata el proceso oculto de Godot.

### 3. Conexiones Fantasmas (VPNs)
- Si cambias de red bruscamente o apagas una VPN durante el juego, el Host tardará **45 segundos** en darse cuenta de que la conexión murió. Si intentas reconectar antes de esos 45 segundos, te quedarás cargando en "Conectando...". Reinicia la sala para limpiar las conexiones fantasma al instante.
