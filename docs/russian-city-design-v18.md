# Russian city landscape revision

19 reference image results were inspected (18 distinct photographs; 1 repeated). References are visual research only; no photo data is included in generated terrain. The game remains an artistic side-scrolling route, not a survey or literal navigation map.

Moscow references:
- https://kreml.ru/ru/science/unesco — Kremlin and river panorama, Spasskaya silhouette, wall battlements and green spires.
- Getty Images editorial / iStock results: Red Square panorama, Kremlin waterfront, cathedral and Spasskaya detail, October square panorama, February winter detail.
- https://www.gettyimages.com/

Yoshkar-Ola references:
- https://lifeglobe.net/entry/16619 — riverside panoramas, bridge, tall clock tower and gold domes.
- https://www.tutu.ru/geo/rossiya/yoshkar-ola/article/sights/ — aerial photo locating the Kremlin, cathedral and river.
- https://to-kazan.ru/blog/yoshkar-ola/naberezhnaya-bryugge-v-yoshkar-ole — roof shapes and varied facade colors.
- https://vlesah.com/stories/kapitalisticheskiy-romantizm-svoboda-kotoraya-zakonchilas — facade rhythm.
- https://bolshayastrana.com/dostoprimechatelnosti/marij-ehl/naberezhnaya-bryugge-766 — two details of gables, green roofs and arched arcade.
- https://www.etovidel.net/sights/sviatye-na-fasade-ministerstv/ — white cornices and stepped brickwork.
- https://www.sputnik8.com/ru/yoshkar-ola/sights/naberezhnaya-bryugge — Annunciation cathedral and waterfront dusk.
- Getty Images two Bruges quay panoramas.

Rebuild via `python tools/generate_russian_cities_v18.py`. The new disjoint building lot composition removes unintended facade/window occlusion; the low skyline avoids fictitious hills behind flat riverside cities. Shoreline/reflection bands do not touch the route itself. All eight blocks retain the original 480px tile width and 160px scenery height, the original road and no embedded developer names.

Regression test: `python tools/check_russian_cities_v18.py`.
