# HD hide-and-seek maps · 2026-12-13

Original metric layouts and additional geometry in tools/hd. Prebuilt JS packs support file:// playback.

- House (62 GLBs) and additional props in Street use [Kenney](https://kenney.nl/assets) [CC0](https://creativecommons.org/publicdomain/zero/1.0/) assets from the [pinned source](https://github.com/shorepine/kenney/tree/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d), including Furniture Kit and Food Kit. Palette, scale, arrangement and geometry adapted. See the per-map entries in plans.js.
- Market uses VanillaArt Low-Poly Medieval Market (SHA256 d48e3ca4e6864dd26c671257512b8783a2f0a174d85d4e92db8ae84c9ec18a2d) and Gigel3d RPG Poly Pack - Lite (b7ae302ea6d4f4abaf4774fb17adb59c5d8aa013b8a9b55a3db1905b2e9c330e).
- Street uses ithappy Cartoon City FREE and Marcelo Barrio Toony Tiny City Demo from the local Unity cache. All four Unity packages remain subject to their respective publisher terms. No standalone redistribution rights implied. Source packages excluded.

## Archived scene credits

# Unity Demo environment conversions · 2026-12-13

The four retired maps use the scene layouts, meshes and color textures below.
These local conversions are subject to the publishers' terms. The older CC0
notice below applies only to the archived Kenney assets. No redistribution
permission for individual models or atlases is implied.

* [Cartoon City FREE](https://assetstore.unity.com/packages/slug/328170) by ithappy, Built-In Demonstration.unity.
  Package SHA-256 `684adc9464e42e0ca69cbfcefd896ca2913251ea92b938bdbd9fd75401144aa7`.
* [POLY STYLE - Platformer Starter Pack](https://assetstore.unity.com/packages/slug/284167) by Batata Studio, URP DemoScene.unity.
  Package SHA-256 `58f25a6a5008136676a51900791f2926ef1ddc98f1e3b9a9ce4f8d1b30db9320`.
* [Toony Tiny City Demo](https://assetstore.unity.com/packages/slug/176087) by Marcelo Barrio, Demo_Scene.unity.
  Package SHA-256 `f82a5b4fe05617f36e84fa93713b8adee8395c7c5fdfd157a454b53d879258d3`.
* [Unity-Atrio-Demo](https://github.com/Unity-Technologies/Unity-Atrio-Demo), Assets/Scenes/Atrio.unity.
  Git tree `6700475f4f5b2bb85e1b3c4aa7a5e3ad8b09e925`. [Original license](https://github.com/Unity-Technologies/Unity-Atrio-Demo/blob/main/LICENSE) follows.

Atrio © 2026 Unity Technologies

Licensed under the Unity Companion License for Unity-dependent projects (see https://unity.com/legal/licenses/unity-companion-license).

Unless expressly provided otherwise, the Software under this license is made available strictly on an “AS IS” BASIS WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED. Please review the license for details on these and other terms and conditions.

The offline importer uses Unity Editor to resolve prefabs and FBX assets,
then batches the meshes, mirrors X, simplifies Atrio, and packs the base
textures into WebP atlases. Gameplay collision, navigation and lighting
are game adaptations. Check the applicable licenses before distribution.

---

## Archived map credits

# Courtyard, islands and town · 2026-12-13

[Kenney](https://kenney.nl/assets), [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
[Source snapshot](https://github.com/shorepine/kenney/tree/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d).
GLB positions and palette samples are quantized with the City baker, recolored and
batched at runtime. [City and shared assets](cartoon_city/ATTRIBUTION.md).
No Unity project files included. Rebuild with Python 3.10+, NumPy, Pillow and curl
using `python3 -B tools/build_world_packs.py /tmp/cats4` from web/.
Source downloads and SHA-256 hashes follow.

- [car/Textures/colormap.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/car/Textures/colormap.png)  `f3622a03a20c6696065cae9cbe391351be873508af190c2ebd1d420c055787a5`
- [car/firetruck.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/car/firetruck.glb)  `c0c0a22809316536468da7e9c7f57b8ec1a8e387ec3a1cde032976c6d8a6c7a4`
- [castle/Textures/colormap.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/castle/Textures/colormap.png)  `66fd49be148f32e88f6c8cace67120250d1943a7856601158ad0ff24651db0b0`
- [castle/flag-banner-long.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/castle/flag-banner-long.glb)  `e6a4433f5770b9fc31bf67d72424a877d5c010486d5b7373ce7af900566827e4`
- [castle/stairs-stone.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/castle/stairs-stone.glb)  `ec21b1d65c04ba6384734c31ac542bb4015541e652c411796fd7bcf292e6413c`
- [castle/tower-square-base.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/castle/tower-square-base.glb)  `996887e98957eeea2ba7b5d14f0d17877c91e4e99e1c5b8ee57d87b7f7c9d5e8`
- [castle/tower-square-mid-windows.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/castle/tower-square-mid-windows.glb)  `68c186f978135ba77969cdbee502a1c0d9d8f40bd01e8aa33b7cc6859a2ba766`
- [castle/tower-square-top-roof-high.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/castle/tower-square-top-roof-high.glb)  `b9345255366bc88744eea5469dddb4dedf2c70f33075b0fde53144ca251e25ea`
- [city-suburban/Textures/colormap.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/city-suburban/Textures/colormap.png)  `9b5de86078c25ef02351a80d35ff3c978693a1044565b73eedd9ae9b5b80665d`
- [city-suburban/building-type-a.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/city-suburban/building-type-a.glb)  `49f32e20b9dcd24b1c8f6d6488807b8c8cb684cbb595bfb0bb36ad903e470faa`
- [city-suburban/building-type-c.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/city-suburban/building-type-c.glb)  `86a69f30f1a09461283e158514945ae5cc9d56357b0ddc83a9a3f0eecd113591`
- [city-suburban/building-type-e.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/city-suburban/building-type-e.glb)  `9ec43994c8c332b1ae5b058d8b9646255831fd91047c1a35b1fc1ecae4c082fc`
- [city-suburban/building-type-h.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/city-suburban/building-type-h.glb)  `b8b8eb7a50f85fa20b4862723e133157f553d69a0daad39b850ddbd2099ebb84`
- [city-suburban/building-type-j.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/city-suburban/building-type-j.glb)  `fbdce9cb6bb6cf60a861bab36a896403aff604afbf2cb2b86676ae6f49fa2de3`
- [city-suburban/building-type-k.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/city-suburban/building-type-k.glb)  `c1b819a526bbcf9663bc40c98e22337cded7fff7c50c14679132d5d98d75f583`
- [city-suburban/building-type-m.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/city-suburban/building-type-m.glb)  `36d31f4e45498f6229805b6a7a1577ef00230daeea4c6a4469481e9d5a0fdb7c`
- [city-suburban/building-type-p.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/city-suburban/building-type-p.glb)  `561b2eff15bd2bfe2799a8a049cafc70a1c7bfb6e35f3b2a4d95c8f4f376458c`
- [city-suburban/building-type-r.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/city-suburban/building-type-r.glb)  `9b76ee3b9061b680ca14fd8cc838d1d5ca91b959e02833254f15d9236b8b20b7`
- [city-suburban/fence-low.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/city-suburban/fence-low.glb)  `fe0272d73820bb4c8db3bed408a28cbd5c042da1373142bd13122a1ac9d1a168`
- [city-suburban/path-stones-long.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/city-suburban/path-stones-long.glb)  `cbd73ca5746f2290f44a2e1fc6f0759076c2c5fcdb3cb3f1e3acd74d5751d114`
- [fantasy-town/Textures/colormap.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/Textures/colormap.png)  `4aac939dc33195e35caf8c382ee3cb170054da763577f22d3c22692ec6afccdf`
- [fantasy-town/balcony-wall-fence.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/balcony-wall-fence.glb)  `16c43dfd257121fb93767e973b0fde09672502ca85383028c916e48126c049bc`
- [fantasy-town/chimney.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/chimney.glb)  `a15cdbd13860092f6d793e5b785043eb90a49cdaa725bb71df9fd154ca68dac6`
- [fantasy-town/fence.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/fence.glb)  `92261b9419108d84f3db0def5eadeffa783032029897562b1f512e4a7570ef48`
- [fantasy-town/fountain-round-detail.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/fountain-round-detail.glb)  `05cdd740e3175c2d3208d4cb6630a279a9b4cbc48393b28c92e3e40cca2a5d6b`
- [fantasy-town/fountain-round.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/fountain-round.glb)  `8d19741e2cca6cbdce114b950b4aa12af625979bbc17b2910ef2366834af5565`
- [fantasy-town/hedge-curved.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/hedge-curved.glb)  `60e7a954c1dc308193f8330d624e59d8bd2f688d1d7c5b0c1da608eb5cd431c2`
- [fantasy-town/hedge.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/hedge.glb)  `12001b57dbd3ccaddd217c49e541620137d3e835d873ce0bcedc0e01180a08a9`
- [fantasy-town/lantern.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/lantern.glb)  `f270637e3083d6e84a30626ee05df2b09597a642985a7f5c3e4ab5bb1c7a8d55`
- [fantasy-town/pillar-stone.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/pillar-stone.glb)  `1eda742ccbc67ead6edead25c687f55d8671b88786b9e23c08ae7982bccb4b7c`
- [fantasy-town/roof.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/roof.glb)  `8f245dfc04b8e76b2833081462f7530c2aea9114a703161c1d9a4a975927347d`
- [fantasy-town/stairs-wide-stone.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/stairs-wide-stone.glb)  `b28dae600de5c1759993dd363e18eebb40db6db544d94f7f56fb8829bc7f38be`
- [fantasy-town/stall-green.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/stall-green.glb)  `2da2f7b31cde5d943d7c08c457bbb39797ef0a607921fde0b8455f338ce40205`
- [fantasy-town/stall-red.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/stall-red.glb)  `aa20a630f417032c46aaefbc779fd2b3355b451bf05d31acc36fd664146866b1`
- [fantasy-town/tree-high-round.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/tree-high-round.glb)  `7f372e338cbf5514a41e8d2afda81acd67277a4c5ad4e6e35a9acfa4a6e3bc4b`
- [fantasy-town/wall-arch-top-detail.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/wall-arch-top-detail.glb)  `24457e03e5dff3e074a79f9789953dd7fbb93bbd89254cdb751ddf4363a9a6de`
- [fantasy-town/wall-arch.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/wall-arch.glb)  `18076d2770925a570c10708c2726e92f99226a940beb8435b21dfb71e20adcf9`
- [fantasy-town/wall-detail-horizontal.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/wall-detail-horizontal.glb)  `ff7607024a93d3e7256dc4975afb038e9299a08bdfb40a544fcabe40c9be29e4`
- [fantasy-town/wall-doorway-round.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/wall-doorway-round.glb)  `773ccde0f2b39d7fa61e5093fc4f11b137732a5becbe278c9dae03917895fe98`
- [fantasy-town/wall-window-shutters.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town/wall-window-shutters.glb)  `58a641a03fc4a5a225663969cc257fcf4f2fc63c199b4aca16b612142ff9eed0`
- [furniture/lampWall.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/furniture/lampWall.glb)  `a9679ecd3be05731846f22ade97c37069598ca7a06dd9319f50230e63a1ea83c`
- [furniture/plantSmall1.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/furniture/plantSmall1.glb)  `2b9c022feb47be857b2c4fdc29f36522766ba9b70c578c31d7c05d71b4377d15`
- [furniture/plantSmall2.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/furniture/plantSmall2.glb)  `d7c8ff42c66dd4f9238a73570549813d1ca6c5f6f661d7af9cb764c4fce314b9`
- [furniture/plantSmall3.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/furniture/plantSmall3.glb)  `1aa38b1b22bd19fa4f9f3abd8c4cbf50da2d6fa721cf1f9aa4d80bb89b1bef94`
- [furniture/pottedPlant.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/furniture/pottedPlant.glb)  `5b760eda2766f75fda36b2c5df652a1662f82981ef64cd8fa7fe7bcd386b3a15`
- [graveyard/Textures/colormap.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/graveyard/Textures/colormap.png)  `a94b4dc4f77a4b8aec96bde94f63912a1ce12aa98eec2c1e9a37c89e20a5f091`
- [graveyard/column-large.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/graveyard/column-large.glb)  `1665820bc039aced692d15cb763dc73ca6c67515044b9d2106134e2951a33fd2`
- [graveyard/lantern-glass.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/graveyard/lantern-glass.glb)  `7abd3637f191da06255cc9215c7801e7f4a4ed7a88dcce0f63dbc2bff1e6f5e5`
- [nature/cliff_blockCave_rock.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/cliff_blockCave_rock.glb)  `2c373a596840a4f3bffa1aba7a93d7da9d2aa1dded54f7a9966e4e4b3fce7d43`
- [nature/cliff_rock.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/cliff_rock.glb)  `64b555b394b4312938ccd389862d5c01beb3fc417100aa41bb1e5e96a9889de0`
- [nature/flower_purpleA.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/flower_purpleA.glb)  `f6fc34c96a03420a74fe36d4c2d0ec88f15204fcad99cd1416c3c4ecb22e48c4`
- [nature/flower_redB.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/flower_redB.glb)  `1ed430a4ee2be9e86649e1ce22ec23162814a3f8c2ad133117315db19293fc16`
- [nature/flower_yellowA.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/flower_yellowA.glb)  `8a3b08cd2ca411c21f9c581d5bda651d78b13c50cba45ad8fa0389398ead6d1d`
- [nature/mushroom_red.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/mushroom_red.glb)  `843e2de43dce78920a5675a67bac4b72f500e6220315e713fe08381642cfc571`
- [nature/mushroom_redGroup.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/mushroom_redGroup.glb)  `29f02df0589dd2b09e8d2aff6a4662394dac5cfcf1fec701640dcbd6127e0802`
- [nature/plant_bushDetailed.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/plant_bushDetailed.glb)  `2e0487020d68ccf664435db9d829c78ae00e6d2785ee3ec10b9f89cc70a10406`
- [nature/plant_flatTall.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/plant_flatTall.glb)  `b192523736f32754788de4dc7a5dcf30a58322b260ec8969120c91432a10b633`
- [nature/rock_largeA.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/rock_largeA.glb)  `6dd15390fd96501dcd1454765a17ba61dbbd8d47705dfe5149c8dd92b353ce25`
- [nature/rock_largeC.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/rock_largeC.glb)  `23aee8b727adeaf260207af3e0615dc69aa766c6d87de1d44cbc8c2711d74dd1`
- [nature/rock_largeE.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/rock_largeE.glb)  `8207ce8100b7c756e55e67bee030edadeb332d7d72220027b5818f1987039def`
- [nature/tree_palmBend.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/tree_palmBend.glb)  `8af9dae16ce3c03183f9457996ebdd135167199514e8f4f944ee2bd82828d5c9`
- [nature/tree_pineRoundC.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/nature/tree_pineRoundC.glb)  `29080a4935bae6b4ab29066f22c99c58f88b23ce4e2f79b4dcbb5e76de73f69d`
- [platformer/Textures/colormap.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/Textures/colormap.png)  `439dfcac935cfd75dc16f28333a4c8284fffcc4b24f857c61cfb4c8a964a15bd`
- [platformer/barrel.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/barrel.glb)  `a65835b830699e58810f4f9afdd54ddff9537fd6d23f6f2bd3af1a59bbdff149`
- [platformer/block-grass-large-slope.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/block-grass-large-slope.glb)  `87f36ed8616e4a37f94334f4afe79d9e88e36da78e546eafcab27c4eab89f095`
- [platformer/block-grass-low-large.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/block-grass-low-large.glb)  `4203a59a4c62879c8cffc9470601fde480ebafa77ee51fc4fc10fb73591849d7`
- [platformer/block-grass-overhang-hexagon.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/block-grass-overhang-hexagon.glb)  `c181a9b82e62841b42436b7774fb8b81dc7e54a63c14a2e0f1a0b3de0e59780f`
- [platformer/block-grass-overhang-large.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/block-grass-overhang-large.glb)  `2b53ac75c18eb8dc4c36de725685d3373fc50ed6eec8fa65a72c4ea7ec8199e9`
- [platformer/coin-gold.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/coin-gold.glb)  `cf2179e57721b943d88283d38678c4b1b8422e9a4dd44f631acfb35007c223a8`
- [platformer/crate-strong.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/crate-strong.glb)  `287aee4d599c4097cf7d386b47bad8b9c141b30633447d7905883ddee64340a0`
- [platformer/crate.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/crate.glb)  `5eb6b633b71d7459c7ef9b0bf6e138a719175e107d4d52faca8fc7d0a059a45a`
- [platformer/fence-rope.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/fence-rope.glb)  `589a777cd88bd301dfc86de01fa7821ebbd4c6aff82f3c59e2c09076506ccd37`
- [platformer/fence-straight.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/fence-straight.glb)  `008d1895b4ac463bb7438d7ba4b34d66548cdb547130b228cc3526e575291f0a`
- [platformer/flag.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/flag.glb)  `41dc8355080ed9f73adeefa7befaec44b6956ba1353c23bc9ff73d97a53fc143`
- [platformer/flowers.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/flowers.glb)  `c4d459bf014a534a79a6763e59d9c548902600fe0e0e025654bd58a979139be6`
- [platformer/grass.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/grass.glb)  `601ae2a507f4bccbe93c08433479c07ccaea0fcd8a3769264505a9cfeec4baa5`
- [platformer/jewel.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/jewel.glb)  `cec20d8ae2678c292b3885aaee468ba39d165a7e2043af5ba8102b6cd974c2c3`
- [platformer/mushrooms.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/mushrooms.glb)  `81971dad14f9947d70897f1f76d7b3e723b7ee3737a32274ed8cc0355ea55c66`
- [platformer/platform-fortified.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/platform-fortified.glb)  `5ac8247c4b572d42dbc8bcdf7e7c5835f0988131b49d18a435d91ad7cb1e521d`
- [platformer/platform-ramp.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/platform-ramp.glb)  `5989b271dfb32d44acb6d896df17fbad2009e3fcbb5f4171ef1f1f38f59d5b33`
- [platformer/platform.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/platform.glb)  `59edd84481a20b91587dfb35afef7b3e5b2f20081e6af4fc641a51655d7db2c8`
- [platformer/sign.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/sign.glb)  `657a32a0d4585ffc1d85ccdf83bc6615890b9d4ec37d190248692ad3ae25c1b1`
- [platformer/spring.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/spring.glb)  `c43a2165319ebcf1d33c44ce401a78d79a5380d0888168d88fb1fc6abd089480`
- [platformer/stones.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/stones.glb)  `0468bd937ffe5a7bcaa4cddb08e4660533df4c2079e885da2c3d32df07ff77d6`
- [platformer/tree-pine.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/tree-pine.glb)  `520ddf910ae7904871fc906169d5e76364d5ff643a92cb983563c1a24d995ebb`
- [platformer/tree.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/platformer/tree.glb)  `632eb83a4359afd110594ea6f69db4db0c9512c79ae2c88741cf68e527253e41`
- [retro-urban/Textures/dirt.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/retro-urban/Textures/dirt.png)  `ffba913266008f95b2ab329683a30726d1d4aadaf7aec80aa98e7375aea3f255`
- [retro-urban/Textures/metal.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/retro-urban/Textures/metal.png)  `3893724d52a5788341345e16319fb8f5f7182d588b5d5b2babf577176ca3d701`
- [retro-urban/Textures/planks.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/retro-urban/Textures/planks.png)  `1da26c7f5094b1164b22b7b8c63baf1a824ef9845ab0f6bef0ee6d59f31a6a0f`
- [retro-urban/Textures/roof.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/retro-urban/Textures/roof.png)  `50a09bac9a57a1732af6b6e4de0192efaba3627a997e0b1dc5fc1c1c6369acd6`
- [retro-urban/Textures/tiles.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/retro-urban/Textures/tiles.png)  `6bb08a68e1bc92d9bb4ad6427e71dcd4abb71bdf10f1add5f8c47e25c7f8b313`
- [retro-urban/Textures/treeA.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/retro-urban/Textures/treeA.png)  `8445833d6aef70e984bc8beae80389f407fe7caf556d4909da965e8919e36b0a`
- [retro-urban/Textures/truck_alien.png](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/retro-urban/Textures/truck_alien.png)  `950f4dcefecb6cd848d3f01ddd08bdef2b4948966c80980a70db71d05e01790c`
- [retro-urban/detail-awning-wide.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/retro-urban/detail-awning-wide.glb)  `77ea699e4d3c668d909e549e236766feaa8c4d3438ef66234a5d81b46fef5821`
- [retro-urban/detail-bench.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/retro-urban/detail-bench.glb)  `ccf6f0a95b04db1720c9a7040404ca0d676a0f850815aee90de5edc33b96c47c`
- [retro-urban/tree-park-large.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/retro-urban/tree-park-large.glb)  `ef15a84309719f770da2efc0de42052882274e132ccc2ed72c254d7fe51678cd`
- [retro-urban/truck-green.glb](https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/retro-urban/truck-green.glb)  `a322288e2dbdc56b126751951451cf5d3014f5b04232fa66e84b74d1a941f9f4`
