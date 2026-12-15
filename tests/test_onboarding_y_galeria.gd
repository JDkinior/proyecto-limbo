@tool
extends "res://addons/godot_ai/testing/test_suite.gd"

## ==============================================================================
## SUITE DE PRUEBAS: ONBOARDING, PERMISOS, GALERÍA ANDROID Y AUTO-DETECCIÓN GRÁFICA
## ==============================================================================

func suite_name() -> String:
	return "onboarding_y_galeria"

func _obtener_o_crear_gfx() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		var existente := tree.root.get_node_or_null("GraphicsConfigManager")
		if is_instance_valid(existente):
			return existente
		var script_gfx := load("res://scripts/core/graphics_config_manager.gd") as Script
		var inst := script_gfx.new() as Node
		inst.name = "GraphicsConfigManager_OnboardingTest"
		tree.root.add_child(inst)
		track(inst)
		return inst
	return null

func test_evaluar_perfil_por_hardware_movil_y_pc() -> void:
	var gfx := _obtener_o_crear_gfx()
	assert_ne(gfx, null, "GraphicsConfigManager debe existir")
	if gfx == null:
		return

	# Móvil gama baja
	var res_bajo: Dictionary = gfx.evaluar_perfil_por_hardware(true, "PowerVR Rogue GE8320", 4, 2048, 60.0)
	assert_eq(int(res_bajo["perfil"]), gfx.Perfil.BAJO, "Móvil con 2GB RAM y PowerVR GE8320 debe recomendar BAJO")
	assert_eq(int(res_bajo["fps"]), 60, "Móvil BAJO debe limitar FPS a 60")

	# Móvil gama media
	var res_medio: Dictionary = gfx.evaluar_perfil_por_hardware(true, "Adreno (TM) 618", 8, 4096, 90.0)
	assert_eq(int(res_medio["perfil"]), gfx.Perfil.MEDIO, "Móvil Adreno 618 / 4GB debe recomendar MEDIO")
	assert_eq(int(res_medio["fps"]), 60, "Móvil MEDIO debe recomendar 60 FPS para evitar thermal throttling")

	# Móvil gama alta
	var res_alto: Dictionary = gfx.evaluar_perfil_por_hardware(true, "Adreno (TM) 650", 8, 6144, 120.0)
	assert_eq(int(res_alto["perfil"]), gfx.Perfil.ALTO, "Móvil Adreno 650 / 6GB debe recomendar ALTO")
	assert_eq(int(res_alto["fps"]), 120, "Móvil ALTO a 120Hz debe recomendar 120 FPS")

	# Móvil flagship
	var res_ultra: Dictionary = gfx.evaluar_perfil_por_hardware(true, "Adreno (TM) 740", 8, 12288, 120.0)
	assert_eq(int(res_ultra["perfil"]), gfx.Perfil.ULTRA, "Móvil Adreno 740 / 12GB debe recomendar ULTRA")
	assert_eq(int(res_ultra["fps"]), 120, "Móvil ULTRA a 120Hz debe recomendar 120 FPS")

	# PC software renderer
	var res_sw: Dictionary = gfx.evaluar_perfil_por_hardware(false, "llvmpipe (LLVM 15.0.7, 256 bits)", 8, 16384, 60.0)
	assert_eq(int(res_sw["perfil"]), gfx.Perfil.BAJO, "Renderizador software debe recomendar BAJO")

	# PC integrada
	var res_igpu: Dictionary = gfx.evaluar_perfil_por_hardware(false, "Intel(R) UHD Graphics 630", 6, 8192, 60.0)
	assert_eq(int(res_igpu["perfil"]), gfx.Perfil.MEDIO, "PC con Intel UHD Graphics debe recomendar MEDIO")

	# PC RTX
	var res_rtx: Dictionary = gfx.evaluar_perfil_por_hardware(false, "NVIDIA GeForce RTX 3060", 12, 16384, 144.0)
	assert_eq(int(res_rtx["perfil"]), gfx.Perfil.ULTRA, "PC con RTX 3060 debe recomendar ULTRA")
	assert_eq(int(res_rtx["fps"]), 120, "PC ULTRA a 144Hz debe recomendar 120 FPS")

func test_persistencia_onboarding_temporal() -> void:
	var tmp_cfg := "user://test_onboarding_tmp.cfg"
	if FileAccess.file_exists(tmp_cfg):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_cfg))

	assert_false(MenuOnboardingCtrl.esta_onboarding_completado(tmp_cfg), "Onboarding sin archivo debe reportar false")
	MenuOnboardingCtrl.marcar_onboarding_completado(tmp_cfg)
	assert_true(MenuOnboardingCtrl.esta_onboarding_completado(tmp_cfg), "Onboarding marcado debe reportar true")
	MenuOnboardingCtrl.reiniciar_onboarding(tmp_cfg)
	assert_false(MenuOnboardingCtrl.esta_onboarding_completado(tmp_cfg), "Onboarding reiniciado debe reportar false")

	if FileAccess.file_exists(tmp_cfg):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_cfg))

func test_flujo_onboarding_en_menu_inicio() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var menu_scn := load("res://scenes/ui/menu_inicio.tscn") as PackedScene
	assert_ne(menu_scn, null, "menu_inicio.tscn debe cargar")
	if menu_scn == null:
		return

	var estaba_completado: bool = MenuOnboardingCtrl.esta_onboarding_completado()
	var menu := track(menu_scn.instantiate()) as Control
	if tree and tree.root:
		tree.root.add_child(menu)

	var onb := menu.get("onboarding_ctrl") as MenuOnboardingCtrl
	assert_ne(onb, null, "menu_inicio debe crear onboarding_ctrl")
	assert_ne(menu.get("panel_onboarding"), null, "menu_inicio debe crear panel_onboarding")

	onb.iniciar_recorrido()
	menu.mostrar_panel(menu.panel_onboarding)
	assert_true(menu.panel_onboarding.visible, "panel_onboarding debe ser visible al iniciar recorrido")
	assert_false(menu.panel_principal.visible, "panel_principal debe ocultarse durante onboarding")

	# Paso 1: validación de nombre vacío
	onb._input_nombre.text = "   "
	onb._on_siguiente_pressed()
	assert_eq(onb._paso_actual, 0, "No debe avanzar del paso 1 con nombre vacío")
	assert_true(onb._lbl_error_nombre.visible, "Debe mostrar error de nombre vacío")

	# Paso 1 -> Paso 2
	onb._input_nombre.text = "AlexTest"
	onb._on_siguiente_pressed()
	assert_eq(onb._paso_actual, 1, "Debe avanzar al paso 2 tras ingresar nombre válido")

	# Paso 2: alternar voz y avanzar a Paso 3
	onb._seleccionar_voz(true)
	assert_true(onb._voz_deseada, "Debe marcar voz deseada = true")
	onb._on_siguiente_pressed()
	assert_eq(onb._paso_actual, 2, "Debe avanzar al paso 3 (Gráficos)")

	# Paso 3: verificar que tiene perfil recomendado preseleccionado
	assert_true(onb._perfil_seleccionado >= 0 and onb._perfil_seleccionado <= 3, "Perfil gráfico debe estar preseleccionado")
	onb._seleccionar_perfil_grafico(1)
	assert_eq(onb._perfil_seleccionado, 1, "Debe permitir cambiar perfil a Medio")

	# Restaurar estado previo de onboarding para no alterar opciones del desarrollador si ya estaba completado
	if not estaba_completado:
		MenuOnboardingCtrl.reiniciar_onboarding()

func test_integracion_galeria_android_y_permisos() -> void:
	var java_txt := FileAccess.get_file_as_string("res://android/build/src/main/java/com/godot/game/LimboGalleryPlugin.java")
	assert_true(java_txt.contains("class LimboGalleryPlugin extends GodotPlugin"), "LimboGalleryPlugin debe extender GodotPlugin")
	assert_true(java_txt.contains("MediaStore.Images.Media.EXTERNAL_CONTENT_URI"), "LimboGalleryPlugin debe usar MediaStore para Android 10+")
	assert_true(java_txt.contains("saveImageToGallery"), "LimboGalleryPlugin debe exponer saveImageToGallery")

	var manifest_txt := FileAccess.get_file_as_string("res://android/build/src/main/AndroidManifest.xml")
	assert_true(manifest_txt.contains("android.permission.READ_MEDIA_IMAGES"), "AndroidManifest.xml debe incluir READ_MEDIA_IMAGES")
	assert_true(manifest_txt.contains("org.godotengine.plugin.v2.LimboGallery"), "AndroidManifest.xml debe registrar el plugin LimboGallery")

	var export_txt := FileAccess.get_file_as_string("res://export_presets.cfg")
	assert_true(export_txt.contains("permissions/read_media_images=true"), "export_presets.cfg debe habilitar read_media_images")
	assert_true(export_txt.contains("permissions/write_external_storage=true"), "export_presets.cfg debe habilitar write_external_storage")

	var foto_txt := FileAccess.get_file_as_string("res://scripts/ui/modo_foto.gd")
	assert_true(foto_txt.contains("Engine.has_singleton(\"LimboGallery\")"), "modo_foto.gd debe usar singleton LimboGallery en Android")
	assert_true(foto_txt.contains("saveImageToGallery"), "modo_foto.gd debe llamar a saveImageToGallery")
