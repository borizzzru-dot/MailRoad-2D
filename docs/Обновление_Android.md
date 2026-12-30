# Обновления Mail Road для Android

## Встроенное управление

Сцена `res://addons/mailroad_updater/update_panel.tscn` — компактный русскоязычный VBoxContainer (проверен в реальном Godot 4.8 при ширине 320 px, высота 128 px). Добавьте её в раздел настроек. Проверка, загрузка, отмена и обновление запускаются только по инициативе игрока. Для ПК кнопка открывает страницу релизов по ручному нажатию; установка на ПК автоматически не производится.

1. «Проверить» — поиск последнего стабильного релиза.
2. «Скачать» — загрузка в закрытый кэш приложения с ограничением размера.
3. После проверки размера, SHA-256, точного имени пакета, версии и подписи — «Установить».
4. Android 8+ может потребовать индивидуального разрешения установки из этого приложения: отдельная кнопка открывает системные настройки. После возвращения снова нажмите «Установить».
5. Пользователь обязательно подтверждает обновление в системном установщике. Защита Play Protect не изменяется и не отключается.

Обновления принимаются только для `com.example.mailroad` с единственной постоянной подписью v13, которая уже входит в APK проекта. Подмена APK, версии, пакета, источника, контрольной суммы или подписи блокирует установку. Старые/неизвестные версии не устанавливаются. Android дополнительно проверяет APK при установке. На Android API 36 используется явная платформенная проверка подписи с минимальной схемой v2. На API 24–35 применяется PackageManager с запросом сертификатов архива и проверка подписи системным установщиком.

## Сборка Godot 4.8

1. Установить официальные шаблоны экспорта Godot 4.8 stable.
2. В `project.godot` добавить:
   ```ini
   [editor_plugins]
   enabled=PackedStringArray("res://addons/mailroad_updater/plugin.cfg")
   ```
   Если плагины уже есть, дописать значение в существующий массив.
3. В редакторе **Проект → Установить шаблон сборки Android**. Для командной строки Godot 4.8 используйте `godot --headless --path <проект> --install-android-build-template --export-release Android <output.apk>`.
4. В Android preset включить `gradle_build/use_gradle_build=true`; сохранить ID `com.example.mailroad`, versionCode 15 и versionName `15.0`, архитектуры arm64-v8a/x86_64 по проекту. Плагин декларирует INTERNET и REQUEST_INSTALL_PACKAGES в собственном манифесте; хранилище не требует внешних файловых разрешений.
5. JDK 17; SDK compile/target 36, minSdk 24, build-tools 36.1.0, Gradle wrapper 8.14.5, AGP 8.13.2 — настройки официального Android шаблона Godot 4.8. Java-модуль не содержит C/C++ или других native-библиотек. Для официального проекта Godot может требоваться NDK 29.0.14206865.
6. Собрать release APK и подписать **исходным постоянным ключом v13**; ключи, пароли, SDK и промежуточные файлы не публиковать. Проверить подпись apksigner. При включении Gradle-экспорта проверить итоговый AndroidManifest и наличие классов MailRoadUpdater в DEX.

Готовая AAR лежит в `addons/mailroad_updater/MailRoadUpdater.aar`. Исходники Java и обычная Gradle-конфигурация модуля — `tools/mailroad_updater`. Для воспроизводимой сборки без загрузки Gradle-плагина достаточно JDK и официальной Godot AAR:
```sh
export JAVA_HOME=/path/to/full-jdk-17
export ANDROID_HOME=/path/to/android-sdk
export GODOT_AAR=/path/to/android/build/libs/release/godot-lib.template_release.aar
bash tools/mailroad_updater/build_aar.sh
```
Можно также извлечь classes.jar из Godot AAR, выставить `GODOT_CLASSES_JAR` и выполнить `gradle -p tools/mailroad_updater assembleRelease`. Затем заменить AAR в addon. Ресурсы Android в модуле отсутствуют, только манифест и Java-классы.

## Формат стабильного релиза GitHub

Репозиторий https://github.com/borizzzru-dot/MailRoad-2D . Стабильные теги: `v14.0`, `v15.0`, `v16.0`, … — целое число совпадает с versionCode; versionName является строкой с суффиксом `.0`. Это соответствует прежним версиям v13 и согласованной схеме обновлений проекта.

После подписания APK использовать генератор метаданных:
```sh
python3 tools/mailroad_updater/make_release_metadata.py dist/MailRoad-v15.0.apk --build-tools "$ANDROID_HOME/build-tools/36.1.0"
```
Он проверяет пакет, versionName/Code, сертификат и APK v2, вычисляет SHA-256 и размер. К стабильному релизу прикрепляются:
* `MailRoad-v15.0.apk` (проверенный подписанный файл)
* `MailRoad-v15.0.json` (schema 1, packageName, tag, versionName, versionCode, apk, size, sha256, signerSha256)
* `MailRoad-v15.0.sha256` (для ручной проверки)

Проверка SHA-256 каждого файла сопоставляется также с официальным GitHub Releases API digest. Обязательно убедитесь, что оба основных файла готовы и опубликованы одновременно в стабильном релизе. Если репозиторий пуст, draft/prerelease, либо файлы неполны, игра не устанавливает ничего. Смена домена, нестандартный редирект, версия с неправильной метаинформацией и сторонняя подпись отклоняются.

## Проверка и ограничения

- Java исходники скомпилированы полным Temurin JDK17 по официальным Godot 4.8 release classes.jar и Android SDK36 android.jar; получена AAR.
- 32 модульных проверки чистой политики прошли (`tests/PolicyTest.java` внутри tools).
- Godot 4.8 импорт редактора и `tests/updater_panel_smoke.gd` прошли; desktop fallback выводится, минимальная высота 128 px при ширине 320.
- Модуль не устанавливает приложение сам. Требуется фактическая проверка подписанного Android APK на устройстве: видимость singleton, отсутствие обновлений для текущего релиза, затем обновление на следующую версию с тем же сертификатом. Окончательная сборка проекта и проверка DEX/манифеста проводятся совместно с игрой.

## Проверенные официальные материалы

- [Godot: Android plugins v2](https://docs.godotengine.org/en/stable/tutorials/platform/android/android_plugin.html): регистрация библиотеки, аннотация UsedByGodot, экспорт через EditorExportPlugin.
- [Godot: EditorExportPlugin](https://docs.godotengine.org/en/stable/classes/class_editorexportplugin.html): _get_android_libraries и поддержка Gradle export.
- [Android PackageManager](https://developer.android.com/reference/android/content/pm/PackageManager): чтение метаданных, GET_SIGNING_CERTIFICATES, canRequestPackageInstalls, getVerifiedSigningInfo API36.
- [Android SigningInfo](https://developer.android.com/reference/android/content/pm/SigningInfo): текущий набор сертификатов подписантов.
- [GitHub Releases API](https://docs.github.com/en/rest/releases/releases): stable latest-release, draft/prerelease, список asset.
- [GitHub Release Assets API](https://docs.github.com/en/rest/releases/assets): имя, состояние, размер, digest и URL скачивания.
