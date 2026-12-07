# Сторонние ассеты окружения

Модели хранятся в `Art/3D/Environment/`. Готовые к размещению сцены находятся в `Scenes/Environment/`. Пути в таблицах ниже указаны относительно `Art/3D/Environment/`.

## Модели

| Ассет и оригинал | Автор | Лицензия | Локальный путь | Адаптация |
| --- | --- | --- | --- | --- |
| [City Kit (Suburban)](https://kenney.nl/assets/city-kit-suburban) | Kenney | CC0 1.0 | `Village/Buildings/building-type-{a,j}.glb`, `Village/Fences/fence-low.glb`, `Village/Props/planter.glb`, `Shared/Roads/path-stones-messy.glb` | Общая текстура палитры, масштаб и коллизии в сценах Godot |
| [City Kit (Roads)](https://kenney.nl/assets/city-kit-roads) | Kenney | CC0 1.0 | `Village/Props/dumpster.glb`, `Park/Lighting/light-curved.glb`, `Shared/Roads/road-straight.glb` | Общая текстура палитры, масштаб в сценах Godot, коллизия контейнера |
| [Nature Kit](https://kenney.nl/assets/nature-kit) | Kenney | CC0 1.0 | `Village/Props/{log_stack,crop_pumpkin}.glb`, `Shared/Vegetation/Bushes/plant_bush{Detailed,Large}.glb`, `Shared/Vegetation/Grass/grass_large.glb`, `Shared/Rocks/rock_smallA.glb` | Масштаб, приглушённые оттенки кустов и травы, коллизия поленницы |
| [Stylized Nature MegaKit, бесплатная версия](https://quaternius.com/packs/stylizednaturemegakit.html) | Quaternius | CC0 1.0 | `Shared/Vegetation/Grass/{Fern_1,Mushroom_Laetiporus}.gltf`, `Shared/Vegetation/Trees/DeadTree_3.gltf`, `Shared/Rocks/Rock_Medium_2.gltf` | Пути к общим текстурам, текстуры до 1K, осенняя тонировка папоротника, простые формы для ствола и валуна |
| [Ultimate Stylized Nature](https://quaternius.com/packs/ultimatestylizednature.html) | Quaternius | CC0 1.0 | `Shared/Vegetation/Bushes/Bush_{Large,Small}.gltf` | Общая текстура, приглушённая окраска |
| [Autumn Trees](https://vinish.dev/free-3d-models/autumn-trees) | Vinish.Dev | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | `Shared/Vegetation/Trees/{scarlet-oak,golden-birch,sweetgum-in-autumn}.glb` | Масштаб, поворот, простые коллизии стволов в сценах Godot |
| [Postal Van](https://vinish.dev/free-3d-models/delivery-and-postal-vehicles#postal-van) | Vinish.Dev | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | `Village/Vehicles/postal-van.glb` | Приглушение цветов материала, упрощённая коллизия кузова |
| [3D Park Pack](https://chewbaccagames.itch.io/3d-park-pack) | Chewbacca Games | CC BY, версия в оригинале не указана | `Park/Furniture/park-pack-bench.glb`, `Park/Props/park-pack-bin.glb`, `Park/Lighting/park-pack-lantern.glb` | Лавка, урна и фонарь выделены из общего FBX, экспортированы в GLB, приведены к масштабу уровня и приглушены по цвету |
| [Free Vegetation Asset Pack](https://opengameart.org/content/free-vegetation-asset-pack) | rubberduck | CC0 1.0 | `Shared/Vegetation/Trees/weathered-stump.glb` | Пень LOD 1 извлечён из Blender, триангулирован и экспортирован в GLB с исходной UV-развёрткой и текстурой до 1K. Pivot перенесён к основанию |

Палитры Kenney размещены в `Shared/Textures/Kenney/`, текстуры Quaternius — в `Shared/Textures/Quaternius/`. Лавка с планками, декоративная урна, игровой фонарь, балансир и генератор опавших листьев созданы средствами Godot для Lost Purr.

## Материалы и свет

У текстур Poly Haven использованы карты albedo, roughness и OpenGL normal в разрешении 1K. Материалы для повторного использования лежат в `Shared/Materials/`. Для Terrain3D шероховатость Stony Dirt Path упакована в альфа-канал albedo.

| Ассет и оригинал | Автор | Лицензия | Локальный путь |
| --- | --- | --- | --- |
| [Forest Floor](https://polyhaven.com/a/forest_floor) | eye-candy.xyz | CC0 1.0 | `Shared/Textures/forest_floor/` |
| [Leaves Forest Ground](https://polyhaven.com/a/leaves_forest_ground) | Dimitrios Savva, Dario Barresi | CC0 1.0 | `Shared/Textures/leaves_forest_ground/` |
| [Stony Dirt Path](https://polyhaven.com/a/stony_dirt_path) | eye-candy.xyz | CC0 1.0 | `Shared/Textures/stony_dirt_path/` |
| [Gravel Floor](https://polyhaven.com/a/gravel_floor) | Matterfield, Jenelle van Heerden | CC0 1.0 | `Shared/Textures/gravel_floor/` |
| [Cobblestone 01](https://polyhaven.com/a/cobblestone_01) | Rob Tuytel | CC0 1.0 | `Shared/Textures/cobblestone_01/` |
| [Worn Asphalt](https://polyhaven.com/a/worn_asphalt) | Amal Kumar | CC0 1.0 | `Shared/Textures/worn_asphalt/` |
| [Autumn Crossing](https://polyhaven.com/a/autumn_crossing) | Greg Zaal | CC0 1.0 | `Shared/HDRI/autumn_crossing.hdr` |

## Источники, оставшиеся вне библиотеки

API загрузки Sketchfab вернул HTTP 401 для каждой модели ниже. Метаданные этих моделей доступны, лицензия указана как Creative Commons Attribution.

| Модель | Автор |
| --- | --- |
| [Low-poly Brick House](https://sketchfab.com/3d-models/low-poly-brick-house-ea82ea891829493aadeea889cd473e89) | Vitalii.Sandula |
| [Rural Brick House with Barn and Chicken Coop](https://sketchfab.com/3d-models/rural-brick-house-with-barn-and-chicken-coop-4708a315b2ff42d08c55c6f5d5ca7c21) | Vitalii.Sandula |
| [Low Poly Wooden Fence](https://sketchfab.com/3d-models/low-poly-wooden-fence-bd590dd5ea604253a04c1bdafb5ccc71) | oconop23 |
| [Low Poly Broken Wooden Fence](https://sketchfab.com/3d-models/low-poly-broken-wooden-fence-rustic-barrier-0709db1da4c7467d8f13273cc56c56ba) | marishka1611 |
| [European Delivery Van](https://sketchfab.com/3d-models/european-delivery-van-0b2f1ad95a79419f9a092420024d329c) | Evan Hiltz |
| [Classic Park Bench](https://sketchfab.com/3d-models/classic-park-bench-low-poly-01a5b64427984632bb44242da3813bb1) | Berk Gedik |
| [Various Low-Poly Street Lights](https://sketchfab.com/3d-models/various-low-poly-street-lights-1173b0c4d9b0400bbeaafbee0e94ca59) | KMB3D |

[Low Poly Playground & Park Pack](https://reodesuxz.itch.io/low-poly-playground-park-pack) от reodesuxz скачан для проверки условий. Лицензия в архиве разрешает коммерческое использование в проектах и запрещает распространение исходных и изменённых файлов в составе библиотеки ассетов. Для библиотеки создан балансир Godot.
