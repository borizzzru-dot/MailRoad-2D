# Mail Road 2D — исследование и дизайн v14
**Дата проверки источников: 30.12.2026.** 47 различных страниц первичных источников успешно открыты и прочитаны через веб-поиск (не 47 различных сайтов). Два недоступных URL исключены из подсчёта; дубликаты, языковые и query-варианты не учитываются. Это руководство по проектированию, а не отчёт о том, что все рекомендации уже реализованы.

## Креативное направление
- 2D-раннер с сюжетным приключением: сохранить простое управление прыжком, скорость и знакомые анимации Сакуры из v13. Сделать 4 различимых маршрута: утренний жилой квартал, парк сакуры, дождливая набережная, вечерний вокзал. Для каждой зоны дать свой набор ориентиров, оттенков и препятствий, но не ухудшать чёткость читаемого игрового слоя.
- Доставка писем — смысл всех механик. Собирать конверты, доставлять их по контрольным точкам; марки и комбо — дополнительная награда. Завершение маршрута зависит от достигнутого финиша и доставок, а не только очков. Сердца/защита от единственного промаха, быстрое повторение, понятный отчёт после маршрута. Возможные режимы: сюжетный и бесконечный.
- Визуальный дизайн: фон дальних гор/неба, средний план зданий или зелени, ближайшие дорожные детали; атмосферные облака и лепестки, вечерние окна, дождь и блики на дороге. Фоновый параллакс 0.10–0.70 с плавным независимым движением облаков; передний план не должен мешать игроку видеть коллизии. Пиксельная палитра с разными цветовыми акцентами для 4 районов, тёплый свет, контрастный силуэт игровых объектов. Не использовать чужие игровые ресурсы; создавать оригинальные.
- Персонаж: взрослая молодая сотрудница почты Сакура. Мягкий сюжет, русский текст, диалоги с жителями. Анимации idle/run/jump должны соответствовать игровой физике; оживить глаза и облака; анимировать почтовые ящики и эффекты победы по возможности.
- Доступность: субтитры включены по умолчанию, имя говорящего и одно сообщение за раз. Выбор «Далее», возможность остановить/пропустить реплики; не требовать чтения в момент прыжка. Крупные кнопки, ясный русский интерфейс, реальная поддержка нескольких соотношений экрана, уменьшение погоды/движения камеры без изменения правил, раздельные громкости речи, эффектов и музыки.
- Сохранение: прогресс глав, лучшие результаты, настройки и доступные марки отдельно от краткосрочных объектов текущей сцены. Использовать user://, проверять версию схемы и безопасно переживать прерывание. Не уничтожать данные при обновлении.
- Android: тот же packageName, versionCode строго возрастающий, тот же ключ подписи. Кнопка «Проверить обновление» проверяет опубликованный стабильный релиз GitHub по HTTPS, показывает версию и размер, после согласия скачивает APK во внутреннее хранилище, проверяет размер/hash + package ID + версию + сертификат перед системным подтверждением установки. Никаких тихих установок, отключения защиты, паролей или ключей в публичном репозитории. Подтверждение разрешения на установку из источника — только штатные настройки Android, а Play Protect и системная проверка остаются включены. Если сети нет, игра по-прежнему работает.

## Оригинальная история «Письмо, которое ждало»
Взрослая Сакура начинает работу в тихом городе. Местный почтовый участок может закрыться, и жителям нужна её помощь. По дороге она находит старое письмо без марки, узнаёт почерк у садовника, пережидает дождь на набережной и успевает доставить письмо на вокзале. Получательница узнаёт, что старая подруга не забыла её. Жители собираются помочь своему почтовому отделению, и Сакура завершает день с новым смыслом в работе. Сюжет не заимствован из чужих произведений.

| ID | Глава / персонаж | Текст для озвучивания |
|---|---|---|
| c1_01 | Первый маршрут / Сакура | Я Сакура. Сегодня мой первый маршрут в этом городе! |
| c1_02 | Начальница почты | Добро пожаловать! Если мы успеем доставить письма, наш участок останется открытым. |
| c1_03 | Сакура | Тогда начнём. Ни одно письмо не останется без адресата. |
| c1_04 | Сакура | Все письма на месте. А что это за конверт без марки? |
| c2_01 | Сакуровый парк / Сакура | В парке пахнет весной. Кажется, адрес на старом конверте ведёт сюда. |
| c2_02 | Садовник | Помню этот почерк! Автор письма давно работал на набережной. |
| c2_03 | Сакура | Спасибо! Соберу открытки и отнесу их жителям. |
| c2_04 | Сакура | Следующая остановка — набережная! |
| c3_01 | Письмо под дождём / Сакура | Начался дождь. Главное — не промочить письма. |
| c3_02 | Смотритель | Да, это письмо ждали много лет. Его получатель у вечернего поезда. |
| c3_03 | Сакура | Значит, ещё не поздно. Я успею на вокзал! |
| c3_04 | Сакура | Дождь стихает. Осталось совсем немного. |
| c4_01 | Вечерний вокзал / Сакура | Последний адрес. Надеюсь, поезд ещё здесь. |
| c4_02 | Пассажирка | Это письмо от моей старой подруги! Я думала, она меня забыла. |
| c4_03 | Начальница почты | Жители решили помочь нашему участку. Благодаря тебе почта продолжит работать! |
| c4_04 | Сакура | Каждое письмо — маленькая история. Завтра будет новый маршрут! |

Реплики 01–03 — вступление, 04 — завершение главы. Допускается более гибкая привязка к контрольным точкам, если диалог не мешает игре. IDs остаются неизменными при переименованиях файлов; субтитры совпадают с озвучкой.

## 47 проверенных страниц и выводы

### Godot 4.8: 2D, игровой процесс и интерфейс
1. [Saving games](https://docs.godotengine.org/en/stable/tutorials/io/saving_games.html) — сохранять только стойкие игровые данные; конфигурацию можно отделить с помощью ConfigFile.
2. [Using InputEvent](https://docs.godotengine.org/en/stable/tutorials/inputs/inputevent.html) — InputMap позволяет одной игровой операции иметь сенсорный и клавиатурный ввод; GUI обрабатывает события первым.
3. [2D Parallax](https://docs.godotengine.org/en/stable/tutorials/2d/2d_parallax.html) — современный Parallax2D и различная scroll_scale дают эффект глубины. Проверить repeat_size и размеры текстур.
4. [Using TileMaps](https://docs.godotengine.org/en/stable/tutorials/2d/using_tilemaps.html) — TileMapLayer объединяет большое число элементов; использовать несколько слоёв и общие TileSet.
5. [Using TileSets](https://docs.godotengine.org/en/stable/tutorials/2d/using_tilesets.html) — атлас однотипных плиток и заранее заданные ориентиры коллизий.
6. [2D sprite animation](https://docs.godotengine.org/en/stable/tutorials/2d/2d_sprite_animation.html) — импортировать последовательность кадров, дать разную частоту анимациям.
7. [2D lights and shadows](https://docs.godotengine.org/en/stable/tutorials/2d/2d_lights_and_shadows.html) — фоновый CanvasModulate и локальные источники света, ограниченные по площади, добавляют глубину.
8. [ParticleProcessMaterial 2D](https://docs.godotengine.org/en/stable/tutorials/2d/particle_process_material_2d.html) — вариации времени жизни, скорости и формы частиц позволяют делать естественный дождь/лепестки.
9. [Multiple resolutions](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html) — базовая геометрия с масштабированием; пиксельная графика выигрывает от целочисленного scaling.
10. [Fixing jitter, stutter and input lag](https://docs.godotengine.org/en/stable/tutorials/rendering/jitter_stutter.html) — проверить постоянную скорость скролла, согласовать обновление камеры и персонажа.
11. [TouchScreenButton](https://docs.godotengine.org/en/stable/classes/class_touchscreenbutton.html) — игровая кнопка поддерживает multitouch, но позиционирование нужно обновлять под viewport.
12. [Size and anchors](https://docs.godotengine.org/en/stable/tutorials/ui/size_and_anchors.html) — привязать HUD и кнопку паузы к краям экрана, избегать фиксированного расчёта из 16:9.
13. [Using Containers](https://docs.godotengine.org/en/stable/tutorials/ui/gui_containers.html) — HBox/VBox/ScrollContainer помогают строить адаптивные меню.
14. [Internationalizing games](https://docs.godotengine.org/en/stable/tutorials/i18n/internationalizing_games.html) — локализовать интерфейс и ресурсы; русский шрифт должен содержать кириллицу.
15. [Audio buses](https://docs.godotengine.org/en/stable/tutorials/audio/audio_buses.html) — разделить речь, эффекты, музыку; не допускать клиппинга master bus.
16. [Idle and Physics Processing](https://docs.godotengine.org/en/stable/tutorials/scripting/idle_and_physics_processing.html) — физические действия на фиксированном тике, не привязанные к частоте экрана.
17. [Physics introduction](https://docs.godotengine.org/en/stable/tutorials/physics/physics_introduction.html) — отделять Area2D для сбора и обнаружения от тел/форм столкновения.
18. [Pausing games and process mode](https://docs.godotengine.org/en/stable/tutorials/scripting/pausing_games.html) — при паузе останавливать физику; меню и продолжение получают подходящий process mode.
19. [AnimationPlayer](https://docs.godotengine.org/en/stable/classes/class_animationplayer.html) — последовательная анимация сложных элементов UI/диалоговой сцены с заданными таймингами.
20. [Camera2D](https://docs.godotengine.org/en/stable/classes/class_camera2d.html) — использовать ограничения камеры и корректный реальный центр экрана при скролле.
21. [Exporting for Android](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) — выпуск на Android через официальный экспорт; в 4.8 доступна функция подготовки SDK.
22. [General optimization tips](https://docs.godotengine.org/en/stable/tutorials/performance/general_optimization.html) — измерять нагрузку до оптимизации; детали декора не должны быть лишними физическими объектами.
23. [Optimization using MultiMeshes](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html) — при множестве декоративных экземпляров можно батчить по областям, если профилирование покажет пользу. Страница отмечена как не полностью обновлённая для 4.8; не считать руководство доказательством совместимости без проверки.
24. [Godot Android plugins](https://docs.godotengine.org/en/stable/tutorials/platform/android/android_plugin.html) — современный plugin v2 предоставляет мост к Android API, Gradle и жизненному циклу приложения.
25. [Making HTTP requests](https://docs.godotengine.org/en/stable/tutorials/networking/http_request_class.html) — HTTPRequest загружает метаданные/ресурсы GitHub; Android-сборке для этого нужен INTERNET.

### Android и безопасное обновление
26. [Sign your app](https://developer.android.com/studio/publish/app-signing) — последующие APK подписываются совместимым сертификатом; ключ хранить отдельно и безопасно.
27. [PackageInstaller](https://developer.android.com/reference/android/content/pm/PackageInstaller) — системная установка/обновление APK, сессия установки и пользовательское подтверждение.
28. [PackageManager](https://developer.android.com/reference/android/content/pm/PackageManager#canRequestPackageInstalls()) — проверка разрешения на запрос установки APK и извлечение данных пакета.
29. [REQUEST_INSTALL_PACKAGES](https://developer.android.com/reference/android/Manifest.permission#REQUEST_INSTALL_PACKAGES) — разрешение связано с запросом установки другим приложением, не предоставляет автоматическое право на установку.
30. [FileProvider](https://developer.android.com/reference/androidx/core/content/FileProvider) — передавать строго ограниченный URI файла вместо сырого файлового пути.
31. [Make apps more accessible](https://developer.android.com/guide/topics/ui/accessibility/apps) — пригодность тач-элементов и визуальная доступность.
32. [GitHub Releases REST API](https://docs.github.com/en/rest/releases/releases#get-the-latest-release) — информация опубликованного релиза и адрес загрузки доступны без секретного токена на мобильном клиенте.
33. [GitHub Release assets](https://docs.github.com/en/rest/releases/assets#get-a-release-asset) — бинарная загрузка использует конкретный asset; возможен HTTPS redirect и нужно проверять конечный результат.

### Художественный процесс
34. [Aseprite Sprite sheets](https://aseprite.org/docs/sprite-sheet/) — сетка кадров, offsets, экспорт тегов; избегать горизонтального дрожания спрайта.
35. [Aseprite Onion Skinning](https://aseprite.org/docs/onion-skinning/) — соседние кадры помогают сохранить линии лица, форму и опору ног.
36. [Aseprite Color bar](https://aseprite.org/docs/color-bar) — рабочую палитру можно вести отдельно от RGB-рисунка.
37. [Aseprite Color mode](https://aseprite.org/docs/color-mode/) — RGBA и индексированный цвет имеют разное поведение прозрачности; тестировать альфа-канал.
38. [Aseprite Animation](https://aseprite.org/docs/animation/) — просматривать циклы, маркировать idle/run/jump отдельно.

### Подача истории и доступность
39. [Game Accessibility Guidelines — Basic](https://gameaccessibilityguidelines.com/basic/) — крупные статичные кнопки, короткие инструкции и возможность читать в своём темпе.
40. [Intermediate](https://gameaccessibilityguidelines.com/intermediate/) — простая повествовательная линия и напоминание о прогрессе.
41. [Customisable captions](https://gameaccessibilityguidelines.com/allow-subtitle-caption-presentation-to-be-customised/) — субтитры с именами говорящих и на читаемом фоне.
42. [Difficulty choices](https://gameaccessibilityguidelines.com/offer-a-wide-choice-of-difficulty-levels/) — режимы сложности должны предлагать разные уровни нагрузки, не порицая игрока.
43. [inklewriter Getting Started](https://www.inklestudios.com/inklewriter/getting-started/) — писать повествование короткими блоками, держать переходы/развилки явными.
44. [Writing interactive fiction with ink](https://www.inklestudios.com/ink/web-tutorial/) — диалоговые блоки и условия позволяют привязывать фрагменты к состоянию маршрута; для малого проекта не обязательно вводить сторонний runtime.
45. [XAG 117 — motion](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/117) — дать возможность уменьшить отвлекающую анимацию; стационарный текст на фоне, который можно остановить.
46. [XAG 101 — text display](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/101) — размер и интервал текста важны на мобильном экране.
47. [XAG 102 — contrast](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/102) — поддерживать контраст HUD, полос прогресса и элементов управления во всех погодных режимах.

Дополнительно открыта и проверена отдельная страница [XAG 107 — input](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/107), подтверждающая ценность простого ввода и альтернатив удержанию кнопок. В основной нумерации — 47; с дополнительной страницей — 48 уникальных доступных документов, включая одну страницу с предупреждением о неполной актуализации для 4.8. (Не утверждается, что было 48 различных доменов.)

