extends SceneTree

const View = preload("res://code/bay_view.gd")
const Locale = preload("res://code/bay_locale.gd")
var checks: Array = []
var failures: int = 0
var directory: String

func _initialize() -> void:
	call_deferred("run_checks")

func check(label: String, passed: bool) -> void:
	checks.append({"name":label,"status":"passed" if passed else "failed"})
	if not passed:
		failures+=1
		print("FAILED ",label)

func settle() -> void:
	for i in 5: await process_frame
	RenderingServer.force_draw()

func labels(node: Node, tag: String) -> bool:
	var fits: bool = true
	if node is Label and node.has_meta("intended_area"):
		var area: Rect2 = node.get_meta("intended_area")
		if area.size.x>0 and area.size.y>0 and node.is_visible_in_tree():
			if node.get_combined_minimum_size().y > area.size.y+1:
				print("OVERFLOW ",tag," ",node.text," ",node.get_combined_minimum_size()," vs ",area.size)
				fits=false
	if node is Button and node.is_visible_in_tree() and node.get("face_font")!=null:
		var pixels: int = node.get_theme_font_size("font_size")
		var caption: String = node.caption
		while pixels>18 and node.face_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x>node.size.x-12: pixels-=1
		if node.face_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x>node.size.x-10:
			print("BUTTON_OVERFLOW ",tag," ",caption," ",node.size)
			fits=false
	for child in node.get_children():
		if not child.is_queued_for_deletion(): fits=labels(child,tag) and fits
	return fits

func shot(name: String) -> void:
	root.get_texture().get_image().save_png(directory+name+".png")

func run_checks() -> void:
	print("BEGIN_LOCALIZATION")
	set_auto_accept_quit(false)
	root.close_requested.connect(func(): print("IGNORED_WINDOW_CLOSE_DURING_QA"))
	directory=ProjectSettings.globalize_path("res://qa/results/localization/")
	DirAccess.make_dir_recursive_absolute(directory)
	var path: String="user://isolated-localization-store.json"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	root.size=Vector2i(540,960)
	var view=load("res://main.tscn").instantiate()
	view.save_path=path
	view.auto_home=false
	view.profile.lesson_seen=true
	view.profile.music=false
	view.profile.sound=false
	view.profile.motion=false
	root.add_child(view)
	await settle()
	check("ten-explicit-locales",Locale.choices().size()==10 and view.words.size()==10)
	check("locale-fallback-and-region",Locale.normalize("fr_CA")=="fr" and Locale.normalize("zh-Hant")=="zh_TW" and Locale.normalize("pt-PT")=="pt_BR" and Locale.normalize("xx")=="en")
	check("legacy-profile-gets-free-shell-default",view.shell_active and view.tabletop.back_art.resource_path.ends_with("card-back-shell.png"))
	view._pick(int(view.logic.available()[0]))
	var round_before: Dictionary=JSON.parse_string(JSON.stringify(view.logic.archive()))
	var harbor_before: Dictionary=view.harbor.archive().duplicate(true)
	var expected: Array=view.words.en.keys()
	var products: Array=view.commerce.catalog()
	check("catalog-has-no-price-or-purchasable-items",products.size()==5 and products.all(func(product): return not product.available and product.localized_price=="") and not view.commerce.settings.payments_enabled)
	check("unknown-product-cannot-grant",view.commerce.purchase("unknown").status=="unknown_product" and view.commerce.purchase("unknown").entitlements.is_empty())
	check("known-placeholder-cannot-grant",view.commerce.purchase("garden_theme").status=="not_configured" and view.commerce.purchase("garden_theme").entitlements.is_empty())
	for option in Locale.choices():
		var code: String=option.id
		print("LOCALE ",code)
		var complete: bool=view.words[code].size()==expected.size()
		var glyphs: bool=true
		for key in expected:
			complete=complete and view.words[code].has(key) and not str(view.words[code].get(key,"")).is_empty()
			var value: String=str(view.words[code].get(key,""))
			for letter in value:
				if letter.unicode_at(0)>31 and not Locale.face(code).has_char(letter.unicode_at(0)):
					glyphs=false
					print("MISSING_GLYPH ",code," ",letter)
		check(code+"-all-ui-keys-present",complete)
		check(code+"-bundled-glyph-coverage",glyphs)
		view._select_language(code)
		await settle()
		check(code+"-settings-fit",labels(view.modal,code+"-settings"))
		view._language()
		await settle()
		check(code+"-language-picker-fit-and-focus",labels(view.modal,code+"-picker") and root.gui_get_focus_owner()!=null)
		if code=="zh": shot("language-picker")
		view._harbor_resume()
		await settle()
		check(code+"-board-fit",labels(view.painted,code+"-board"))
		view._map()
		await settle()
		check(code+"-map-fit",labels(view.modal,code+"-map"))
		view._free_menu()
		await settle()
		check(code+"-free-layouts-fit",labels(view.modal,code+"-free"))
		for screen_size in [Vector2i(540,960),Vector2i(390,844)]:
			root.size=screen_size
			await settle()
			for mode in ["home","collection","shop"]:
				view._open_harbor_screen(mode)
				await settle()
				check(code+"-"+mode+"-%d-text-fit"%screen_size.x,labels(view.modal,code+mode))
				check(code+"-"+mode+"-%d-focus"%screen_size.x,root.gui_get_focus_owner()!=null)
				if mode=="shop":
					check(code+"-%d-buy-disabled"%screen_size.x,not view.modal.controls.has("purchase") and not view.modal.controls.has("looks"))
					view.modal.controls.restore.pressed.emit()
					await settle()
					check(code+"-%d-restore-honest"%screen_size.x,view.modal.restore_label.text==view.s("r4_restore_unavailable"))
					check(code+"-%d-restore-label-fit"%screen_size.x,labels(view.modal,code+"-restore"))
				shot(code+"-"+mode+"-%d"%screen_size.x)
		view._help()
		for action in [1,2,3,0,-1,4,5]:
			await settle()
			check(code+"-guide-%d-fit"%view.lesson_step,labels(view.painted,code+"-guide"))
			if action<0: view._draw_card()
			else: view._pick(action)
		await settle()
		check(code+"-tutorial-summary-fit",labels(view.modal,code+"-summary"))
		view._finish_lesson()
		view._close()
		await settle()
		check(code+"-navigation-keeps-round-and-stars",JSON.parse_string(JSON.stringify(view.logic.archive()))==round_before and view.harbor.archive()==harbor_before)
	view._set_card_back(false)
	view._select_language("ko")
	view._save()
	view.queue_free()
	await settle()
	view=load("res://main.tscn").instantiate()
	view.save_path=path
	view.auto_home=false
	root.add_child(view)
	await settle()
	check("restart-restores-language-and-free-compass",view.profile.language=="ko" and not view.shell_active and view.tabletop.back_art.resource_path.ends_with("card-back-compass.png"))
	check("restart-preserves-all-moves-and-stars",JSON.parse_string(JSON.stringify(view.logic.archive()))==round_before and view.harbor.archive()==harbor_before)
	view._set_card_back(true)
	view._save()
	var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	check("shell-selection-saved-without-paid-rights",saved.preferences.card_back=="shell" and not saved.preferences.has("purchases") and not saved.preferences.has("entitlements"))
	var report: Dictionary={"version":"0.4.2","date":"2026-11-29","count":checks.size(),"failures":failures,"checks":checks,"scope":"Real Godot GL renderer at 540x960 and 390x844 desktop windows, ten locale resource/glyph/layout checks, full guided sequence, safe navigation/save persistence, unavailable purchase/restore. Not native phone, paid transaction, or native-language human review."}
	var file:=FileAccess.open(directory+"report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	view.queue_free()
	await process_frame
	quit(1 if failures else 0)
