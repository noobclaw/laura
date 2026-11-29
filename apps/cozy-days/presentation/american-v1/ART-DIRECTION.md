# Cozy Days visual direction — approved 2026-11-29

The user approved the bright eight-room style board on 2026-11-29. This is the project's own art direction, not an imported competitor specification. The selected Cozy Days logo and homepage are the brand reference.

## Required visual language

- Bright American family interiors: clean cream surfaces, sage/mint storage, restrained coral and navy accents, rounded contemporary furniture. Match the homepage’s tactile, softly lit stylized realism; avoid making every material look like featureless plastic. Avoid distressed wood, sepia wash, heavy gold frames and brown/yellow cast.
- Quiet pale neutral-oak/ivory gameplay floors with low-contrast grain and broad subtle seams. Preserve a visible room context above the board; furniture must not appear under selectable floor items. Check the floor continuation for seams, flat-color gaps and duplicated furniture.
- Sculpted, rounded collectible objects with readable thickness, upper-left key light, soft ambient occlusion, and coherent material transitions. Book covers/pages, fabric/plush and molded plastic must look different at gameplay scale.
- Large simple silhouettes and broad color blocks. Each selectable token depicts one object. Avoid clusters embedded into one sprite, tiny lettering, logos, noisy microtexture, blur, bloom and exaggerated sharpen halos.
- Individually generated transparent sources with native detail; runtime long edge 768 px for this HD family, aspect ratio preserved, tight crop plus safe transparent padding. Do not enlarge a low-resolution old sprite and call it HD.
- Board, request examples, tray and flying objects share the exact asset path. Every replacement gets regenerated alpha-grid geometry and all-stage regression; never retain stale hit masks.
- HUD, tray, tools, modals, album, achievements, events and ranking use the same fresh ivory/mint/sky/coral material palette. Preserve the available playfield, safe areas, 44 px primary touch actions and Arabic layout behavior.
- Accepted direct deliveries show a short green check at the destination. Tray storage, blocked selections and misses do not show the check. Reduce-motion settings keep a short static confirmation instead of motion.

## Two acceptance rounds

1. Source/export checks: dimensions, native-source resolution, transparent alpha, manifest checksums, alpha masks, complete semantic mapping, stage counts/rewards/values/save regression and all 160 valid solution replays. Preserve original QA solutions and store derived visual-refresh solutions separately.
2. Actual built game: inspect at phone dimensions against the real floor; click correct and non-request objects, observe flight/check/landing, test screen changes and reduced motion, check long/RTL text and graphics metrics. Desktop viewport results do not establish iPhone performance, audio interruption behavior or native Game Center behavior.

Record failures and untested items. A style-board approval is not a claim that every asset has been remade or that a TestFlight build contains local changes.

## Scope of the first HD pass

Seventeen item categories and all eight room backgrounds have been newly generated. The complete item families used in reviewed stages 1 and 8 now use these HD exports. The other item categories retain the previous family and still need HD/style review; do not label all 425 entries complete. The previously deferred six-item atlas is not included.

Generation uses built-in image_gen; prompts, original generated files, normalized exports and technical reports are under `polish-20261129/`. Source images/prompts and QA evidence are excluded from native runtime packaging.

## Follow-up from the homepage comparison

The user identified a remaining quality gap in stage 8: low-resolution legacy items and uniform floor lighting still flatten the result. Prioritize full category coverage in each reviewed scene, believable ceramic/canvas/paper/plastic surfaces, and restrained directional floor light. Bright colors alone do not satisfy the material-quality gate. The first six HD categories are a first pass, not an approved endpoint for the whole game.

## Natural room composition after build 174

Furniture must occupy a believable rear or side zone and leave navigable floor space. Do not insert a large central prop and push all conflicting items into a dense lower strip. Surface placements require room-appropriate objects and actual support contact. Leave a surface empty rather than filling it with unrelated items. Inspect the whole phone frame and all room families; isolated attractive prop art is insufficient.
