extends SceneTree
var checks: Array = []
var failure: int = 0

func check(label: String, passed: bool) -> void:
 checks.append({"name":label,"status":"passed" if passed else "failed"})
 if not passed: failure+=1

func settle(count: int = 8) -> void:
 for i in count: await process_frame
 RenderingServer.force_draw()

func _initialize() -> void:
 call_deferred("run_checks")

func visible_marks(view: Control) -> bool:
 for slot in view.logic.origin.field.size():
  if not view.logic.exposed(slot): continue
  var polygon: PackedVector2Array=view.tabletop.polygon(slot)
  for u in [.16,.52]:
   for v in [.24,.70]:
    var target: Vector2=polygon[0]+(polygon[1]-polygon[0])*u+(polygon[3]-polygon[0])*v
    if view.tabletop.hit(target)!=slot: return false
 return true

func run_checks() -> void:
 var path: String = "user://isolated-render-validation.json"
 if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
 var view=load("res://main.tscn").instantiate()
 view.auto_home=false
 view.save_path=path
 view.profile.music=false
 view.profile.sound=false
 view.profile.lesson_seen=true
 root.add_child(view)
 await settle()
 var output: String=ProjectSettings.globalize_path("res://qa/results/")
 check("rendering-subviewports-do-not-consume-parent-clicks",view.tabletop.gui_disable_input)
 for shape in 4:
  view._begin(shape*10)
  await settle()
  var targets_ok: bool=true
  for slot in view.logic.origin.field.size():
   if view.logic.exposed(slot):
    var polygon: PackedVector2Array=view.tabletop.polygon(slot)
    var target: Vector2=polygon[0]*.60+polygon[1]*.15+polygon[3]*.25
    targets_ok=targets_ok and view.tabletop.hit(target)==slot
  check("layout-%d-visible-rank-hit-polygons"%shape,targets_ok)
  check("layout-%d-rank-and-suit-area-remains-visible"%shape,visible_marks(view))
  var clear_of_piles: bool=true
  for slot in view.tabletop.cards:
   for vertex in view.tabletop.polygon(slot):
    clear_of_piles=clear_of_piles and vertex.y<view._draw_rect().position.y-8
  check("layout-%d-does-not-touch-draw-pile"%shape,clear_of_piles)
  var image: Image=root.get_texture().get_image()
  var saved: int=image.save_png(output+"screen-layout-%d.png"%shape)
  check("layout-%d-render-image"%shape,saved==OK and image.get_width()>0)
 for density in [1.0,2.0]:
  view.tabletop.configure(view.view_height,720*density)
  for shape in 4:
   view._begin(shape*10)
   await settle()
   check("density-%d-layout-%d-projects-same-hit-targets"%[int(density),shape],visible_marks(view) and is_equal_approx(view.tabletop.render_scale,density))
 view.tabletop.configure(view.view_height,720)
 view._begin(0)
 await settle()
 root.get_texture().get_image().save_png(output+"screen-board.png")
 var original: Dictionary=view.logic.archive().duplicate(true)
 view._help()
 await settle()
 check("guide-notice-does-not-cover-base-or-objective",not view.notice_label.get_rect().intersects(view._base_rect()) and not view.goal_label.visible and not view.status_label.visible)
 root.get_texture().get_image().save_png(output+"screen-lesson-zh.png")
 view._language()
 await settle()
 root.get_texture().get_image().save_png(output+"screen-lesson-en.png")
 var guide_inputs: Array=[1,2,3,0,-1,4,5]
 for phase in 7:
  var target_rect: Rect2=view.tile_rects[view._lesson_target()] if view._lesson_target()>=0 else view._draw_rect()
  check("guide-step-%d-bubble-clear-of-target"%phase,not view.guide_rect.intersects(target_rect) and view.guide_label.get_combined_minimum_size().y<=view.guide_rect.size.y-16)
  var not_covering: bool=true
  for slot in view.tabletop.cards:
   not_covering=not_covering and not view.guide_rect.intersects(view.tile_rects[slot])
  check("guide-step-%d-bubble-clear-of-all-board-cards"%phase,not_covering)
  check("guide-step-%d-tail-is-valid"%phase,not Geometry2D.triangulate_polygon(view._guide_tail()).is_empty())
  root.get_texture().get_image().save_png(output+"screen-guide-step-%d.png"%phase)
  if guide_inputs[phase]<0: view._draw_card()
  else: view._pick(guide_inputs[phase])
  await settle(25)
 root.get_texture().get_image().save_png(output+"screen-guide-finish.png")
 view._finish_lesson()
 await settle()
 check("render-tutorial-preserves-round",view.logic.archive()==original)
 view._language()
 root.size=Vector2i(390,844)
 await settle(12)
 check("narrow-card-pile-stays-in-bounds",view._draw_rect().end.y<view.view_height)
 var no_cast_shadows: bool=true
 for node in view.tabletop.world.find_children("*","MeshInstance3D",true,false):
  no_cast_shadows=no_cast_shadows and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 for node in view.tabletop.world.find_children("*","DirectionalLight3D",true,false):
  no_cast_shadows=no_cast_shadows and not node.shadow_enabled
 check("all-card-and-light-cast-shadows-disabled",no_cast_shadows)
 check("no-card-shadow-plane",view.tabletop.world.find_children("CardShadow","",true,false).is_empty())
 check("no-sea-panel-overlay",not view.get_children().any(func(child): return child is Panel))
 root.get_texture().get_image().save_png(output+"screen-narrow-zh.png")
 for shape in 4:
  view._begin(shape*10)
  await settle()
  check("phone-layout-%d-visible-ranks-and-suits"%shape,visible_marks(view))
  root.get_texture().get_image().save_png(output+"screen-phone-layout-%d.png"%shape)
 view._begin(0)
 view._language()
 await settle()
 root.get_texture().get_image().save_png(output+"screen-narrow-en.png")
 view._help()
 await settle()
 root.get_texture().get_image().save_png(output+"screen-phone-guide-en.png")
 view._language()
 await settle()
 root.get_texture().get_image().save_png(output+"screen-phone-guide-zh.png")
 view._finish_lesson()
 await settle()
 var report: Dictionary={"date":"2026-11-29","version":"0.4.1","engine":Engine.get_version_info().string,"checks":checks,"count":checks.size(),"failures":failure,"scope":"Real renderer screenshots and projected visible-rank hit tests for all 4 layouts; Chinese/English tutorial and 390x844 content-window capture. These are engine-driven visual QA, not player input or physical-phone tests."}
 var file:=FileAccess.open(output+"screen-render-report.json",FileAccess.WRITE)
 file.store_string(JSON.stringify(report,"  "))
 print(JSON.stringify({"count":checks.size(),"failures":failure}))
 view.queue_free()
 await process_frame
 quit(1 if failure else 0)
