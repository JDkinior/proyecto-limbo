@tool
extends "res://addons/godot_ai/testing/test_suite.gd"

## ==============================================================================
## SUITE DE PRUEBAS: OPTIMIZACIÓN MÓVIL 3D Y AJUSTES GRÁFICOS (PROYECTO LIMBO)
## Funciona tanto en el editor (test_run) como en runtime.
## ==============================================================================

func suite_name() -> String:
	return "optimizacion_grafica"

func _obtener_o_crear_gfx() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		var existente := tree.root.get_node_or_null("GraphicsConfigManager")
		if is_instance_valid(existente):
			return {"node": existente, "temporal": false}
		var script_gfx := load("res://scripts/core/graphics_config_manager.gd") as Script
		var inst := script_gfx.new() as Node
		inst.name = "GraphicsConfigManager"
		tree.root.add_child(inst)
		track(inst)
		return {"node": inst, "temporal": true}
	return {"node": null, "temporal": false}

func test_project_godot_config_movil() -> void:
	var txt := FileAccess.get_file_as_string("res://project.godot")
	assert_true(txt.contains("run/max_fps=0"), "project.godot debe tener run/max_fps=0")
	assert_true(txt.contains("GraphicsConfigManager=\"*res://scripts/core/graphics_config_manager.gd\""), "project.godot debe registrar GraphicsConfigManager")
	assert_true(txt.contains("occlusion_culling/use_occlusion_culling.mobile=false"), "project.godot debe desactivar occlusion culling en mobile")

	var export_txt := FileAccess.get_file_as_string("res://export_presets.cfg")
	assert_true(export_txt.contains("*.bak"), "export_presets.cfg debe excluir archivos .bak")
	assert_true(export_txt.contains("productions/*"), "export_presets.cfg debe excluir productions/*")

func test_graphics_config_manager_perfiles_y_fps() -> void:
	var info := _obtener_o_crear_gfx()
	var gfx: Node = info["node"]
	assert_ne(gfx, null, "GraphicsConfigManager debe instanciarse")
	if gfx == null:
		return

	var perfil_orig: int = gfx.perfil
	var fps_orig: int = gfx.limite_fps
	var escala_orig: float = gfx.escala_render

	gfx.establecer_perfil(gfx.Perfil.BAJO)
	assert_true(is_equal_approx(gfx.escala_render, 0.65), "Perfil BAJO debe usar escala 0.65")
	assert_eq(gfx.sombras, 0, "Perfil BAJO debe desactivar sombras")
	assert_eq(gfx.glow_activo, false, "Perfil BAJO debe desactivar glow")
	assert_eq(gfx.densidad_pasto, 0, "Perfil BAJO debe usar densidad de pasto Baja")
	assert_eq(gfx.vidrio_blur, false, "Perfil BAJO debe desactivar vidrio_blur")

	gfx.establecer_perfil(gfx.Perfil.ALTO)
	assert_true(is_equal_approx(gfx.escala_render, 1.0), "Perfil ALTO debe usar escala 1.0")
	assert_eq(gfx.sombras, 2, "Perfil ALTO debe usar sombras Medias")
	assert_eq(gfx.glow_activo, true, "Perfil ALTO debe mantener glow activo")
	assert_eq(gfx.densidad_pasto, 2, "Perfil ALTO debe usar densidad de pasto Alta")

	gfx.establecer_limite_fps(120)
	assert_eq(gfx.limite_fps, 120, "Debe permitir 120 FPS")
	assert_eq(Engine.max_fps, 120, "Engine.max_fps debe ser 120")

	gfx.establecer_limite_fps(0)
	assert_eq(gfx.limite_fps, 0, "Debe permitir FPS ilimitados (0)")

	gfx.establecer_sombras(1)
	assert_eq(gfx.perfil, gfx.Perfil.PERSONALIZADO, "Cambio manual debe pasar a PERSONALIZADO")

	gfx.cargar_config()
	assert_eq(gfx.limite_fps, 0, "cargar_config debe preservar limite_fps=0")
	assert_eq(gfx.sombras, 1, "cargar_config debe preservar sombras=1")

	gfx.establecer_perfil(perfil_orig)
	gfx.establecer_escala_render(escala_orig, false)
	gfx.establecer_limite_fps(fps_orig)

func test_camara_config_sin_tope_60() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var cam_mgr := tree.root.get_node_or_null("CamaraConfigManager") if (tree and tree.root) else null
	if cam_mgr == null and tree and tree.root:
		var sc := load("res://scripts/core/camara_config_manager.gd") as Script
		cam_mgr = sc.new() as Node
		cam_mgr.name = "CamaraConfigManager_Test"
		tree.root.add_child(cam_mgr)
		track(cam_mgr)
	assert_ne(cam_mgr, null, "CamaraConfigManager debe existir")
	if cam_mgr == null:
		return

	var fps_orig: int = cam_mgr.obtener_limite_fps()
	cam_mgr.establecer_limite_fps(120)
	cam_mgr.cargar_config()
	assert_eq(cam_mgr.obtener_limite_fps(), 120, "CamaraConfigManager.cargar_config no debe recortar 120 FPS a 60")
	cam_mgr.establecer_limite_fps(fps_orig)

func test_materiales_y_shaders_optimizados() -> void:
	var mat_grietas := load("res://shaders/components/peligros/grietas_espectrales_mat.tres") as ShaderMaterial
	assert_ne(mat_grietas, null, "grietas_espectrales_mat.tres debe cargar")
	if mat_grietas:
		assert_eq(bool(mat_grietas.get_shader_parameter("usar_mapa_sdf")), true, "grietas_espectrales debe tener usar_mapa_sdf = true")
		var tex_sdf = mat_grietas.get_shader_parameter("mapa_grietas_sdf")
		assert_ne(tex_sdf, null, "grietas_espectrales debe tener mapa_grietas_sdf asignado")

	var mat_base := load("res://assets/materiales/entorno/m_follaje_base.tres") as ShaderMaterial
	var mat_hojas := load("res://assets/materiales/entorno/m_follaje_hojas.tres") as ShaderMaterial
	assert_ne(mat_base, null, "m_follaje_base.tres debe cargar")
	assert_ne(mat_hojas, null, "m_follaje_hojas.tres debe cargar")
	if mat_base and mat_base.shader:
		assert_true(mat_base.shader.resource_path.ends_with("follaje_viento_opaco.gdshader"), "m_follaje_base debe usar follaje_viento_opaco.gdshader")
	if mat_hojas and mat_hojas.shader:
		assert_true(mat_hojas.shader.resource_path.ends_with("follaje_viento_opaco.gdshader"), "m_follaje_hojas debe usar follaje_viento_opaco.gdshader")

	var sh_polvo := load("res://shaders/efectos/polvo_particula.gdshader") as Shader
	var sh_hoja := load("res://shaders/entorno/arboles/hoja_particula.gdshader") as Shader
	assert_ne(sh_polvo, null, "polvo_particula.gdshader debe cargar")
	assert_ne(sh_hoja, null, "hoja_particula.gdshader debe cargar")

func test_ui_menus_graficos() -> void:
	var _gfx_info := _obtener_o_crear_gfx()
	var tree := Engine.get_main_loop() as SceneTree

	var menu_scn := load("res://scenes/ui/menu_inicio.tscn") as PackedScene
	assert_ne(menu_scn, null, "menu_inicio.tscn debe cargar")
	var menu := track(menu_scn.instantiate()) as Control
	if tree and tree.root:
		tree.root.add_child(menu)
	assert_ne(menu.get_node_or_null("PanelAjustesVideo/VBoxContainer"), null, "Menu debe tener PanelAjustesVideo/VBoxContainer")

	var hud_scn := load("res://scenes/ui/controles_tactiles.tscn") as PackedScene
	assert_ne(hud_scn, null, "controles_tactiles.tscn debe cargar")
	var hud := track(hud_scn.instantiate()) as Node
	assert_ne(hud, null, "controles_tactiles.tscn debe instanciar")
	if tree and tree.root and hud:
		tree.root.add_child(hud)
		assert_ne(hud.get_node_or_null("Panel_Ajustes_Video/VBoxContainer"), null, "HUD pausa debe tener Panel_Ajustes_Video/VBoxContainer")

	var code_menu := FileAccess.get_file_as_string("res://scripts/ui/menu_ctrls/menu_amigos_opciones_ctrl.gd")
	for btn_name in ["BtnPerfilGrafico", "BtnSombras", "BtnMSAA", "BtnGlow", "BtnDensidadPasto", "BtnDistanciaDibujado", "BtnParticulas", "BtnVSync"]:
		assert_true(code_menu.contains(btn_name), "MenuAmigosOpcionesCtrl debe definir " + btn_name)

	var code_hud := FileAccess.get_file_as_string("res://scripts/ui/controles_tactiles.gd")
	for btn_name in ["Boton_Perfil_Grafico", "Boton_Sombras", "Boton_MSAA", "Boton_Glow", "Boton_Densidad_Pasto", "Boton_Distancia_Dibujado", "Boton_Particulas", "Boton_VSync"]:
		assert_true(code_hud.contains(btn_name), "ControlesTactiles debe definir " + btn_name)

	assert_true(code_menu.contains("ScrollTactilMobileScript.new()"), "MenuAmigosOpcionesCtrl debe usar ScrollTactilMobile")
	assert_true(code_menu.contains("vbox_scroll.move_child(btn_lim_fps, 1)"), "MenuAmigosOpcionesCtrl debe ubicar BtnLimiteFPS arriba")
	assert_true(code_hud.contains("ScrollTactilMobileScript.new()"), "ControlesTactiles debe usar ScrollTactilMobile")
	assert_true(code_hud.contains("vbox_scroll.move_child(btn_lim_fps, 1)"), "ControlesTactiles debe ubicar Boton_Limite_FPS arriba")

	var scroll_test := track(ScrollTactilMobile.new()) as ScrollTactilMobile
	var vbox_test := VBoxContainer.new()
	var btn_test := Button.new()
	btn_test.name = "BtnTest"
	vbox_test.add_child(btn_test)
	scroll_test.add_child(vbox_test)
	if tree and tree.root:
		tree.root.add_child(scroll_test)
		assert_true(scroll_test.scroll_deadzone >= 10, "ScrollTactilMobile debe tener scroll_deadzone >= 10")
		assert_eq(btn_test.mouse_filter, Control.MOUSE_FILTER_PASS, "ScrollTactilMobile debe asignar MOUSE_FILTER_PASS a botones hijos")

func test_particulas_sin_mutar_amount_y_sombras_suaves() -> void:
	var info := _obtener_o_crear_gfx()
	var gfx: Node = info["node"]
	assert_ne(gfx, null, "GraphicsConfigManager debe instanciarse")
	if gfx == null:
		return

	var perfil_orig: int = gfx.perfil
	var fps_orig: int = gfx.limite_fps
	var escala_orig: float = gfx.escala_render

	var cp_cont := track(CPUParticles3D.new()) as CPUParticles3D
	cp_cont.amount = 18
	cp_cont.one_shot = false

	var cp_oneshot := track(CPUParticles3D.new()) as CPUParticles3D
	cp_oneshot.amount = 28
	cp_oneshot.one_shot = true

	var luz := track(DirectionalLight3D.new()) as DirectionalLight3D

	gfx.establecer_limite_fps(120)
	for p in [gfx.Perfil.ALTO, gfx.Perfil.BAJO, gfx.Perfil.MEDIO, gfx.Perfil.ULTRA, gfx.Perfil.ALTO]:
		gfx.establecer_perfil(p)
		assert_eq(gfx.limite_fps, 120, "Cambiar perfil gráfico no debe alterar limite_fps")
		gfx.aplicar_a_particulas(cp_cont)
		gfx.aplicar_a_particulas(cp_oneshot)
		assert_eq(cp_cont.amount, 18, "CPUParticles3D continuo nunca debe mutar amount")
		assert_eq(cp_oneshot.amount, 28, "CPUParticles3D one_shot nunca debe mutar amount")
		if p == gfx.Perfil.BAJO:
			assert_eq(cp_cont.fixed_fps, 24, "Perfil BAJO debe reducir fixed_fps a 24 en partículas continuas")
		elif p == gfx.Perfil.ALTO:
			assert_eq(cp_cont.fixed_fps, 0, "Perfil ALTO debe restaurar fixed_fps base")
			gfx.aplicar_a_luz_direccional(luz)
			assert_eq(luz.directional_shadow_blend_splits, true, "ALTO debe activar blend_splits")
			assert_true(luz.directional_shadow_split_1 >= 0.25, "ALTO debe alejar split_1 del jugador")
			assert_true(luz.directional_shadow_max_distance >= 55.0, "ALTO debe usar max_distance >= 55m")
			assert_true(luz.directional_shadow_fade_start <= 0.75, "ALTO debe suavizar fade_start")
			assert_true(luz.directional_shadow_pancake_size >= 20.0, "ALTO debe usar pancake_size >= 20")
			assert_true(luz.shadow_bias >= 0.08, "ALTO debe usar shadow_bias >= 0.08 para evitar shadow acne")
			assert_true(luz.shadow_normal_bias >= 2.0, "ALTO debe usar shadow_normal_bias >= 2.0 para evitar shadow acne")

	var arbol := track(ArbolCaidaProximidad.new()) as ArbolCaidaProximidad
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(arbol)
		assert_false(arbol._particulas_polvo_base.visible, "Polvo base debe iniciar oculto")
		assert_false(arbol._particulas_polvo_impacto.visible, "Polvo impacto debe iniciar oculto")
		assert_false(arbol._particulas_hojas_impacto.visible, "Hojas impacto debe iniciar oculto")

	gfx.establecer_perfil(perfil_orig)
	gfx.establecer_escala_render(escala_orig, false)
	gfx.establecer_limite_fps(fps_orig)

func test_generador_pasto_permutacion_y_componentes() -> void:
	var gen := GeneradorPasto.new()
	var buf := PackedFloat32Array()
	var count := 10
	buf.resize(count * 16)
	for i in range(count):
		buf[i * 16 + 3] = float(i)
	var perm := gen._permutar_buffer_instancias(buf, count)
	assert_eq(perm.size(), count * 16, "Buffer permutado debe conservar tamaño exacto")
	var suma_orig := 0.0
	var suma_perm := 0.0
	for i in range(count):
		suma_orig += buf[i * 16 + 3]
		suma_perm += perm[i * 16 + 3]
	assert_true(is_equal_approx(suma_orig, suma_perm), "Permutación debe conservar todas las instancias sin pérdida")
	gen.free()

	for path in [
		"res://scripts/ui/transition_manager.gd",
		"res://scripts/base/character_base.gd",
		"res://scripts/entorno/arboles/arbol_interactivo.gd",
		"res://scripts/entorno/cristales/cristal_interactivo.gd",
		"res://scripts/components/peligros/torbellino.gd",
		"res://scripts/entorno/isla_flotante.gd"
	]:
		var s := load(path)
		assert_ne(s, null, "Script debe compilar y cargar: " + path)

func test_carga_nivel_1_y_nivel_2() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var t0: int = Time.get_ticks_msec()
	var n1_scn := load("res://scenes/levels/Nivel 1 _ El Despertar Separado.tscn") as PackedScene
	assert_ne(n1_scn, null, "Nivel 1 debe cargar")
	var n1 := track(n1_scn.instantiate()) as Node3D
	if tree and tree.root:
		tree.root.add_child(n1)
	var t_n1: int = Time.get_ticks_msec() - t0
	print("[TestOpt] Tiempo carga+instancia Nivel 1: %d ms" % t_n1)

	var generadores := tree.get_nodes_in_group("generador_pasto")
	assert_true(generadores.size() > 0, "Nivel 1 debe tener GeneradorPasto")

	var t1: int = Time.get_ticks_msec()
	var n2_scn := load("res://scenes/levels/nivel 2.tscn") as PackedScene
	assert_ne(n2_scn, null, "Nivel 2 debe cargar")
	var n2 := track(n2_scn.instantiate()) as Node3D
	if tree and tree.root:
		tree.root.add_child(n2)
	var t_n2: int = Time.get_ticks_msec() - t1
	print("[TestOpt] Tiempo carga+instancia Nivel 2: %d ms" % t_n2)

func _contar_briznas_isla_y_camino(res_datos: Resource, pasto_node: GeneradorPasto, isla: Node, umbral: float) -> Dictionary:
	var res := {"total_isla": 0, "en_camino": 0}
	if res_datos == null or pasto_node == null or isla == null:
		return res
	var tab: PackedStringArray = res_datos.tabla_plataformas
	var pids: PackedInt32Array = res_datos.plataforma_ids
	var xfs: Array[Transform3D] = res_datos.transforms
	var ruta_i: String = pasto_node.obtener_ruta_plataforma(isla)
	var id_i: int = tab.find(ruta_i)
	if id_i == -1:
		return res
	var uso_fast := false
	if isla.has_method("_compilar_trazos_camino_rapidos"):
		isla._compilar_trazos_camino_rapidos()
		uso_fast = true
	var xf_p: Transform3D = pasto_node.global_transform
	var inv_i: Transform3D = isla.global_transform.affine_inverse()
	for i in range(mini(xfs.size(), pids.size())):
		if pids[i] != id_i:
			continue
		res["total_isla"] += 1
		if isla.has_method("_evaluar_peso_camino"):
			var lp: Vector3 = inv_i * (xf_p * xfs[i].origin)
			var w: Vector4 = isla._evaluar_peso_camino(Vector2(lp.x, lp.z))
			if maxf(w.x, w.y) >= umbral:
				res["en_camino"] += 1
	if uso_fast and "_cam_fast_activo" in isla:
		isla._cam_fast_activo = false
	return res

func test_pasto_sin_huerfanas_y_caminos_intactos() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var res_path := "res://scenes/levels/pasto_nivel_1___el_despertar_separado_datos.res"
	var res_pre := ResourceLoader.load(res_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	assert_ne(res_pre, null, "Debe cargar pasto_nivel_1___el_despertar_separado_datos.res")

	var n1_scn := load("res://scenes/levels/Nivel 1 _ El Despertar Separado.tscn") as PackedScene
	assert_ne(n1_scn, null, "Nivel 1 debe cargar")
	var n1 := track(n1_scn.instantiate()) as Node3D
	if tree and tree.root:
		tree.root.add_child(n1)

	var isla_v1 := n1.get_node_or_null("Islas/IslaVivo1_Inicio")
	assert_ne(isla_v1, null, "Nivel 1 debe tener IslaVivo1_Inicio")
	if isla_v1:
		assert_true(isla_v1.trazos_pintura_caminos.size() >= 300, "IslaVivo1_Inicio debe conservar sus >= 300 trazos de camino")

	var pasto_n1 := n1.get_node_or_null("PastoArea") as GeneradorPasto
	assert_ne(pasto_n1, null, "Nivel 1 debe tener PastoArea")

	if res_pre != null and pasto_n1 != null and ("tabla_plataformas" in res_pre):
		var tab_pre: PackedStringArray = res_pre.tabla_plataformas
		var purgadas := 0
		if tab_pre.has("../IslaPrincipal") or tab_pre.has("../IslaLejana"):
			purgadas = pasto_n1.limpiar_plataformas_huerfanas()
			print("[TestOpt] Briznas huérfanas purgadas en Nivel 1: %d" % purgadas)
		var borradas_cam_n1: int = pasto_n1.limpiar_pasto_en_caminos()
		print("[TestOpt] Briznas en camino despejadas en Nivel 1: %d" % borradas_cam_n1)
		if purgadas > 0 or borradas_cam_n1 > 0:
			var ok_save: bool = pasto_n1.guardar_a_recurso_binario(res_path, false)
			assert_true(ok_save, "Debe guardar pasto_nivel_1___el_despertar_separado_datos.res limpio")

	var res_post := ResourceLoader.load(res_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	assert_ne(res_post, null, "Debe recargar recurso limpio de Nivel 1")
	if res_post != null:
		var tab_post: PackedStringArray = res_post.tabla_plataformas
		assert_false(tab_post.has("../IslaPrincipal"), "tabla_plataformas no debe contener ../IslaPrincipal")
		assert_false(tab_post.has("../IslaLejana"), "tabla_plataformas no debe contener ../IslaLejana")
		var xf_post: Transform3D = pasto_n1.global_transform if pasto_n1 else Transform3D.IDENTITY
		var min_y: float = 999.0
		for t in res_post.transforms:
			var wy: float = (xf_post * t.origin).y
			if wy < min_y:
				min_y = wy
		assert_true(min_y >= -3.0, "Ninguna brizna de Nivel 1 debe flotar por debajo de Y=-3.0 (min_y=%.2f)" % min_y)
		var stats_v1 := _contar_briznas_isla_y_camino(res_post, pasto_n1, isla_v1, GeneradorPasto.UMBRAL_PESO_CAMINO_DESPEJE)
		assert_eq(int(stats_v1["en_camino"]), 0, "IslaVivo1_Inicio no debe tener briznas sobre su camino pintado")
		assert_true(int(stats_v1["total_isla"]) >= 85000, "IslaVivo1_Inicio debe conservar >= 85000 briznas fuera del camino (actual=%d)" % int(stats_v1["total_isla"]))

	# Verificar y limpiar menú 3D Vivo (IslaPrincipal)
	var res_menu_path := "res://scenes/levels/pasto_menu_escena_vivo_3d_datos.res"
	var menu_scn := load("res://scenes/ui/menu_escena_vivo_3d.tscn") as PackedScene
	assert_ne(menu_scn, null, "menu_escena_vivo_3d.tscn debe cargar")
	var menu_inst := track(menu_scn.instantiate()) as Node3D
	if tree and tree.root:
		tree.root.add_child(menu_inst)
	var isla_menu := menu_inst.get_node_or_null("IslaPrincipal")
	var isla_lejana_menu := menu_inst.get_node_or_null("IslaLejana")
	var pasto_menu := menu_inst.get_node_or_null("PastoArea") as GeneradorPasto
	assert_ne(isla_menu, null, "menu_escena_vivo_3d debe tener IslaPrincipal")
	assert_ne(pasto_menu, null, "menu_escena_vivo_3d debe tener PastoArea")
	if isla_menu:
		assert_true(isla_menu.trazos_pintura_caminos.size() >= 25, "IslaPrincipal debe conservar >= 25 trazos de camino")
	if pasto_menu:
		var borradas_menu: int = pasto_menu.limpiar_pasto_en_caminos()
		print("[TestOpt] Briznas en camino despejadas en menu_escena_vivo_3d: %d" % borradas_menu)
		if borradas_menu > 0:
			var ok_save_menu: bool = pasto_menu.guardar_a_recurso_binario(res_menu_path, false)
			assert_true(ok_save_menu, "Debe guardar pasto_menu_escena_vivo_3d_datos.res limpio")

	var res_menu_post := ResourceLoader.load(res_menu_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	assert_ne(res_menu_post, null, "Debe recargar pasto_menu_escena_vivo_3d_datos.res")
	if res_menu_post != null and pasto_menu != null:
		var tab_menu: PackedStringArray = res_menu_post.tabla_plataformas
		assert_true(tab_menu.has("../IslaPrincipal"), "menu_escena_vivo_3d debe conservar ../IslaPrincipal")
		assert_true(tab_menu.has("../IslaLejana"), "menu_escena_vivo_3d debe conservar ../IslaLejana")
		var stats_menu := _contar_briznas_isla_y_camino(res_menu_post, pasto_menu, isla_menu, GeneradorPasto.UMBRAL_PESO_CAMINO_DESPEJE)
		assert_eq(int(stats_menu["en_camino"]), 0, "IslaPrincipal no debe tener briznas sobre su camino pintado")
		assert_true(int(stats_menu["total_isla"]) >= 14000, "IslaPrincipal debe conservar >= 14000 briznas fuera del camino (actual=%d)" % int(stats_menu["total_isla"]))
		var obbs_menu: Array[Dictionary] = pasto_menu._recolectar_caminos_rocas_obb()
		assert_true(obbs_menu.size() > 0, "menu_escena_vivo_3d debe detectar OBBs de CaminoRocas*")
		var en_rocas_camino: int = 0
		var xf_menu_p: Transform3D = pasto_menu.global_transform
		for t_m in res_menu_post.transforms:
			if pasto_menu._punto_en_camino_rocas(xf_menu_p * t_m.origin, obbs_menu):
				en_rocas_camino += 1
		assert_eq(en_rocas_camino, 0, "menu_escena_vivo_3d no debe tener briznas sobre CaminoRocas*")
		var stats_lejana := _contar_briznas_isla_y_camino(res_menu_post, pasto_menu, isla_lejana_menu, GeneradorPasto.UMBRAL_PESO_CAMINO_DESPEJE)
		assert_true(int(stats_lejana["total_isla"]) >= 8000, "IslaLejana debe conservar >= 8000 briznas (actual=%d)" % int(stats_lejana["total_isla"]))

	var r_fantasma := ResourceLoader.load("res://scenes/levels/pasto_menu_escena_fantasma_3d_datos.res")
	assert_ne(r_fantasma, null, "Debe cargar pasto_menu_escena_fantasma_3d_datos.res")
	if r_fantasma != null and "transforms" in r_fantasma:
		assert_true(r_fantasma.transforms.size() > 0, "pasto_menu_escena_fantasma_3d_datos.res debe conservar su pasto")

	# Prueba unitaria en memoria de limpiar_plataformas_huerfanas()
	var root_u := track(Node3D.new()) as Node3D
	var plat_ok := Node3D.new()
	plat_ok.name = "PlatValida"
	root_u.add_child(plat_ok)
	var gen_u := GeneradorPasto.new()
	gen_u.name = "PastoTest"
	root_u.add_child(gen_u)
	if tree and tree.root:
		tree.root.add_child(root_u)
	gen_u.datos_pasto_pintado = [Transform3D(), Transform3D(Basis(), Vector3(1, 0, 1)), Transform3D(Basis(), Vector3(2, 0, 2))]
	gen_u.tabla_plataformas = PackedStringArray(["../PlatValida", "../PlatInexistente"])
	gen_u.plataformas_pasto_pintado = PackedInt32Array([0, 1, 0])
	gen_u._datos_modificados = true
	var eliminadas_u: int = gen_u.limpiar_plataformas_huerfanas()
	assert_eq(eliminadas_u, 1, "Debe eliminar exactamente 1 instancia huérfana")
	assert_eq(gen_u.datos_pasto_pintado.size(), 2, "Deben quedar 2 instancias válidas")
	assert_eq(gen_u.tabla_plataformas.size(), 1, "Debe quedar 1 plataforma válida")

func test_pincel_camino_despeja_pasto_y_hojas_grandes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var root_t := track(Node3D.new()) as Node3D
	var isla_scn := ResourceLoader.load("res://scenes/entorno/isla_flotante.tscn", "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	assert_ne(isla_scn, null, "isla_flotante.tscn debe cargar")
	var isla := isla_scn.instantiate() as IslaFlotante
	isla.name = "IslaTestCamino"
	root_t.add_child(isla)

	var gen := GeneradorPasto.new()
	gen.name = "PastoTestCamino"
	root_t.add_child(gen)
	if tree and tree.root:
		tree.root.add_child(root_t)

	var scr_isla := isla.get_script() as GDScript
	if scr_isla != null and not isla.has_method("obtener_generadores_pasto_escena"):
		scr_isla.source_code = FileAccess.get_file_as_string("res://scripts/entorno/isla_flotante.gd")
		scr_isla.reload(true)
	if "despejar_pasto_al_pintar_camino" in isla:
		isla.despejar_pasto_al_pintar_camino = true
	var scr_gen := gen.get_script() as GDScript
	if scr_gen != null and not gen.has_method("despejar_pasto_en_trazo_camino"):
		scr_gen.source_code = FileAccess.get_file_as_string("res://scripts/entorno/vegetacion/generador_pasto.gd")
		scr_gen.reload(true)

	assert_true(isla.has_method("obtener_generadores_pasto_escena"), "IslaFlotante debe tener obtener_generadores_pasto_escena()")
	assert_true(gen.has_method("despejar_pasto_en_trazo_camino"), "GeneradorPasto debe tener despejar_pasto_en_trazo_camino()")

	gen.datos_pasto_pintado = [
		Transform3D(Basis(), Vector3(0.0, 0.0, 0.0)),
		Transform3D(Basis(), Vector3(0.3, 0.0, 0.2)),
		Transform3D(Basis(), Vector3(-0.3, 0.0, -0.2)),
		Transform3D(Basis(), Vector3(6.0, 0.0, 0.0)),
		Transform3D(Basis(), Vector3(6.2, 0.0, 0.3)),
		Transform3D(Basis(), Vector3(5.8, 0.0, -0.3))
	]
	gen.tabla_plataformas = PackedStringArray(["../IslaTestCamino"])
	gen.plataformas_pasto_pintado = PackedInt32Array([0, 0, 0, 0, 0, 0])
	gen._datos_modificados = true
	gen._reconstruir_grid_espacial()

	isla.aplicar_trazo_camino(isla.global_position, 2.0, 0.85, false, 0)
	assert_eq(gen.datos_pasto_pintado.size(), 3, "Pintar camino debe borrar las 3 briznas del centro y conservar las 3 lejanas")
	for t in gen.datos_pasto_pintado:
		assert_true(t.origin.x > 5.0, "Las briznas restantes deben ser las lejanas (x=%.2f)" % t.origin.x)

	gen.datos_pasto_pintado.append(Transform3D(Basis(), Vector3(0.0, 0.0, 6.0)))
	gen.plataformas_pasto_pintado.append(0)
	gen._datos_modificados = true
	gen._reconstruir_grid_espacial()

	isla.aplicar_trazo_camino(isla.global_position + Vector3(0.0, 0.0, 6.0), 2.0, 0.85, false, 3)
	assert_eq(gen.datos_pasto_pintado.size(), 4, "Pintar con tipo=3 (Pasto) no debe borrar briznas")
	isla.aplicar_trazo_camino(isla.global_position + Vector3(0.0, 0.0, 6.0), 2.0, 0.85, true, 0)
	assert_eq(gen.datos_pasto_pintado.size(), 4, "Borrar camino (borrar=true) no debe borrar briznas")

	var hojas_scn := ResourceLoader.load("res://scenes/entorno/arboles/caida_hojas.tscn", "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	assert_ne(hojas_scn, null, "caida_hojas.tscn debe cargar")
	var hojas := track(hojas_scn.instantiate()) as CPUParticles3D
	assert_ne(hojas, null, "HojasCayendo debe instanciarse como CPUParticles3D")
	assert_true(hojas.mesh is QuadMesh, "La malla de hojas debe ser QuadMesh")
	var qm := hojas.mesh as QuadMesh
	assert_true(qm.size.is_equal_approx(Vector2(0.35, 0.35)), "QuadMesh de hojas debe conservar tamaño original (0.35, 0.35) (actual=%s)" % str(qm.size))
	assert_true(is_equal_approx(hojas.scale_amount_min, 0.5), "scale_amount_min debe ser 0.5")
	assert_true(is_equal_approx(hojas.scale_amount_max, 0.9), "scale_amount_max debe ser 0.9")

func test_vegetacion_movil_sin_surcos_y_flores_uniformes() -> void:
	var info := _obtener_o_crear_gfx()
	var gfx: Node = info["node"]
	assert_ne(gfx, null, "GraphicsConfigManager debe instanciarse")
	if gfx == null:
		return

	var perfil_orig: int = gfx.perfil
	var fps_orig: int = gfx.limite_fps
	var escala_orig: float = gfx.escala_render

	var tree := Engine.get_main_loop() as SceneTree
	var gen := track(GeneradorPasto.new()) as GeneradorPasto
	gen.name = "PastoTestMovil"
	var scr_gen := gen.get_script() as GDScript
	if scr_gen != null:
		var src_disco := FileAccess.get_file_as_string("res://scripts/entorno/vegetacion/generador_pasto.gd")
		if not src_disco.is_empty() and scr_gen.source_code != src_disco:
			scr_gen.source_code = src_disco
			scr_gen.reload(true)
	if tree and tree.root:
		tree.root.add_child(gen)

	# 1. Permutación Fisher-Yates sobre rejilla 20x20: sin filas vacías al 35% y 65%
	var cols := 20
	var rows := 20
	var count := cols * rows
	var buf := PackedFloat32Array()
	buf.resize(count * 16)
	for r in range(rows):
		for c in range(cols):
			var idx := r * cols + c
			buf[idx * 16 + 3] = float(c) # x
			buf[idx * 16 + 7] = 0.0      # y
			buf[idx * 16 + 11] = float(r) # z
	var perm := gen._permutar_buffer_instancias(buf, count)
	assert_eq(perm.size(), count * 16, "Buffer permutado debe mantener tamaño exacto")

	for frac in [0.35, 0.65]:
		var prefijo: int = int(round(float(count) * frac))
		var por_fila := PackedInt32Array()
		por_fila.resize(rows)
		var mitad_izq := 0
		var mitad_der := 0
		for i in range(prefijo):
			var x_v: float = perm[i * 16 + 3]
			var z_v: int = clampi(int(round(perm[i * 16 + 11])), 0, rows - 1)
			por_fila[z_v] += 1
			if x_v < float(cols) * 0.5:
				mitad_izq += 1
			else:
				mitad_der += 1
		var filas_vacias := 0
		for r in range(rows):
			if por_fila[r] == 0:
				filas_vacias += 1
		assert_eq(filas_vacias, 0, "No debe haber filas vacías en el prefijo %.0f%% de la rejilla" % (frac * 100.0))
		var ratio_mitades: float = float(mini(mitad_izq, mitad_der)) / float(maxi(1, maxi(mitad_izq, mitad_der)))
		assert_true(ratio_mitades >= 0.60, "Las mitades deben estar equilibradas en prefijo %.0f%% (izq=%d, der=%d)" % [frac * 100.0, mitad_izq, mitad_der])

	# 2. Factor de densidad efectivo (no doble-multiplica en runtime con GraphicsConfigManager)
	if not Engine.is_editor_hint():
		gfx.establecer_perfil(gfx.Perfil.ULTRA)
		assert_true(is_equal_approx(gen._obtener_factor_densidad_efectivo(), 1.0), "ULTRA debe devolver densidad 1.0")
		gfx.establecer_perfil(gfx.Perfil.MEDIO)
		assert_true(is_equal_approx(gen._obtener_factor_densidad_efectivo(), 0.65), "MEDIO debe devolver densidad 0.65")
		gfx.establecer_perfil(gfx.Perfil.BAJO)
		assert_true(is_equal_approx(gen._obtener_factor_densidad_efectivo(), 0.35), "BAJO debe devolver densidad 0.35")

	# 3. Flores distribuidas en dos zonas lejanas conservan ambas zonas al 35% y 100%
	var transforms_flores: Array[Transform3D] = []
	for i in range(400):
		var x_pos: float = float(i % 20) * 0.5
		var z_pos: float = float(int(i / 20)) * 0.5
		transforms_flores.append(Transform3D(Basis(), Vector3(x_pos, 0.0, z_pos)))
	for i in range(400):
		var x_pos: float = 50.0 + float(i % 20) * 0.5
		var z_pos: float = float(int(i / 20)) * 0.5
		transforms_flores.append(Transform3D(Basis(), Vector3(x_pos, 0.0, z_pos)))

	gen.habilitar_flores = true
	gen.proporcion_flores = 0.25
	gen._construir_flores(transforms_flores)

	var total_zona_a_100 := 0
	var total_zona_b_100 := 0
	var total_zona_a_35 := 0
	var total_zona_b_35 := 0
	for mm_n in gen.obtener_multimeshes_flores():
		if not is_instance_valid(mm_n) or mm_n.multimesh == null or mm_n.multimesh.instance_count <= 0:
			continue
		var mm := mm_n.multimesh
		var n_tot: int = mm.instance_count
		var n_35: int = clampi(int(round(float(n_tot) * 0.35)), 1, n_tot)
		for i in range(n_tot):
			var ox: float = mm.get_instance_transform(i).origin.x
			if ox < 25.0:
				total_zona_a_100 += 1
				if i < n_35:
					total_zona_a_35 += 1
			elif ox > 40.0:
				total_zona_b_100 += 1
				if i < n_35:
					total_zona_b_35 += 1

	assert_true(total_zona_a_100 > 0 and total_zona_b_100 > 0, "Debe haber flores en ambas zonas al 100%% (A=%d, B=%d)" % [total_zona_a_100, total_zona_b_100])
	assert_true(total_zona_a_35 > 0 and total_zona_b_35 > 0, "Debe conservar flores en ambas zonas al 35%% (A=%d, B=%d)" % [total_zona_a_35, total_zona_b_35])

	gfx.establecer_perfil(perfil_orig)
	gfx.establecer_escala_render(escala_orig, false)
	gfx.establecer_limite_fps(fps_orig)

func test_fondo_menu_subviewports_alineacion_movil() -> void:
	var fondo_scn := ResourceLoader.load("res://scenes/ui/fondo_menu_3d.tscn", "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	assert_ne(fondo_scn, null, "fondo_menu_3d.tscn debe cargar")
	var fondo := track(fondo_scn.instantiate()) as Control
	assert_ne(fondo, null, "fondo_menu_3d.tscn debe instanciar")
	if fondo == null:
		return
	var scr_f := fondo.get_script() as GDScript
	if scr_f != null:
		var src_f := FileAccess.get_file_as_string("res://scripts/ui/fondo_menu_3d.gd")
		if not src_f.is_empty() and scr_f.source_code != src_f:
			scr_f.source_code = src_f
			scr_f.reload(true)
	var vp_v := fondo.get_node_or_null("ViewportVivo") as SubViewport
	var vp_f := fondo.get_node_or_null("ViewportFantasma") as SubViewport
	assert_ne(vp_v, null, "Debe existir ViewportVivo")
	assert_ne(vp_f, null, "Debe existir ViewportFantasma")
	if vp_v and vp_f:
		assert_eq(vp_v.msaa_3d, Viewport.MSAA_DISABLED, "ViewportVivo debe iniciar con msaa_3d=0 en escena")
		assert_eq(vp_f.msaa_3d, Viewport.MSAA_DISABLED, "ViewportFantasma debe iniciar con msaa_3d=0 en escena")
	for v_in in [1521, 702, 1560, 720, 641, 361]:
		var alineado: int = FondoMenu3D._alinear_multiplo_8(v_in, 360, 3840)
		assert_eq(alineado % 8, 0, "Tamaño alineado debe ser múltiplo de 8 (%d -> %d)" % [v_in, alineado])
		assert_true(alineado >= 360 and alineado <= 3840, "Tamaño alineado dentro de rango (%d)" % alineado)
