# Повторный синтез оригинальных реплик Mail Road 2D

`dialogue_v15.json` — утверждённые сценаристом 56 реплик с ручными ударениями,
интонационным заданием и длительностью артикуляции. Текст без знаков `+`
совпадает с субтитрами. В `render_dialogue.py` у каждой роли постоянный голос.
Для героини используется нативный русский тембр TeraTTSv2 ru_f1 с отдельными
партитурами темпа и пауз. У других персонажей — остальные нативные тембры
TeraTTSv2 и эмоционально управляемые голоса Dialogs-RU. Мы не имитируем конкретных известных людей.

Финальный состав ролей и список реплик, отобранных из teacher-сэмплера,
сохранены в `cast_v15.json`. Подробный манифест готовой озвучки включает
семена и хеши файлов, актёрскую разбивку и фактический сэмплер каждой реплики.

## Модели (не входят в приложение)

- Dialogs-RU VITS2, авторы Ilya Shigabeev и Ilia Latyshev (Langswap):
  https://huggingface.co/frappuccino/dialogs-ru-vits2/tree/72b3253b8e3dabc75fcaf1efcce1b83c2b4c52bb
  Скачайте исходные `*.py`, `text/*.py`, `config.json`,
  `averaged_G_615000.pth` в отдельный каталог. Для загрузки весов используется
  PyTorch `weights_only=True`; checkpoint SHA-256 проверяется. Не используйте
  непроверенные модели или исполняемый код. Лицензия OpenRAIL:
  https://huggingface.co/datasets/langswap/dialogs-ru-emotional-conversations/blob/main/LICENSE.md
- TeraTTSv2 by TeraSpace:
  https://huggingface.co/TeraSpace/TeraTTSv2/tree/4c3bf2eb99c148cb657af10bd3bf717befb714c8
  В отдельном каталоге нужны `teratts.py`, `teratts_ruaccent.py`,
  `unicode_indexer.json`, `models/{duration_predictor,text_encoder,sampler_distilled_cfg3_8step,vocoder}.onnx`,
  `styles/ru_{f1,f2,m1,m5}/*.npy`. Для выбранных повторных дублей нужен
  `models/sampler_teacher_8step.onnx`. Автоматическая расстановка ударений отключена:
  в репликах разметка ручная. Тексты обеих лицензий в `assets/voices`.
- Для независимого распознавания: Vosk small ru 0.22:
  https://alphacephei.com/vosk/models/vosk-model-small-ru-0.22.zip

Python 3.12, FFmpeg (libvorbis), torch+cpu 2.8.0, numpy 1.26.4,
scipy 1.17.1, librosa 0.11.0, vosk 0.3.45, onnxruntime 1.32.0,
transformers 4.57.6, num2words 0.5.14. Код моделей применяется на стороне
разработки; он не включён в приложение. Установка собственной среды,
не требующей аккаунта/платного API:

```sh
python -m venv .voice-venv
. .voice-venv/bin/activate
pip install --index-url https://download.pytorch.org/whl/cpu torch==2.8.0+cpu
pip install numpy==1.26.4 scipy==1.17.1 librosa==0.11.0 vosk==0.3.45 \
  onnxruntime==1.32.0 transformers==4.57.6 num2words==0.5.14
python tools/voice/render_dialogue.py \
  --dialogs /path/to/dialogs --tera /path/to/teratts --asr /path/to/vosk-model-small-ru-0.22 \
  --output /tmp/mailroad-voice-render --threads 3
```

Стандартный импорт `assets/voices/*.ogg` в Godot 4.8. Убедитесь, что
`NOTICE.txt` и `LICENSE-*.txt` доступны каждому получателю при распространении
сгенерированных записей. Скопируйте проверенные OGG и `manifest.json` в
`assets/voices/`, сохранив файлы лицензий. Синтез и отбор могут различаться
между версиями пакетов или архитектурами CPU; новый хеш честно записывается.

Для выбранных teacher-дублей используйте `--tera-model teacher --only` с
ID из `cast_v15.json` и отдельным `--output`, затем совместите только
согласованные дубли (`merge_voice_refinements.py`).
Для повторной независимой проверки неоднозначных файлов применяется
`verify_uncertain_whisper.py` с локальным CTranslate2 Whisper-small
(`Systran/faster-whisper-small`, revision `536b0662742c02347bc0e980a01041f333bce120`,
`faster-whisper==1.2.1`). Передавайте локальную модель и OGG-файлы; аудио
никуда не отправляется.

## Реакции в меню (v16)

Файл `menu_dialogue_v16.json` содержит семь реплик зон касания и две резервные
реплики, с ручными ударениями и паузами. Рендерер `render_menu_dialogue.py`
использует только TeraTTSv2 distilled / `ru_f1` того же закреплённого релиза,
что и сюжет, PyTorch не требует. Передайте каталог той же модели,
`--asr` с Vosk и `--out`; исходные 56 OGG не меняются.

```sh
python tools/voice/render_menu_dialogue.py --tera /path/to/teratts \
 --asr /path/to/vosk-model-small-ru-0.22 --out /tmp/mailroad-menu-voice --threads 3
```

Проверка готовых реплик: `python tools/voice/verify_menu_voice_pack.py`.

## Реакции и города v17

`menu_dialogue_v17.json` включает 21 реакцию семи зон, две резервные
реплики, три предупреждения при потере сердца и четыре реплики проигрыша.
Исправлено ручное ударение `нел+овко`. Рендерер принимает `--version 17`,
`--lines` и `--manifest`; для воспроизведения выбранных дублей используются
семена и коэффициенты из манифеста. Существующие правильные записи
сохранены, а новая подборка подтверждена независимым Vosk на декодированном OGG.

Сюжетные записи Москвы и Йошкар-Олы в `dialogue_russian_cities_v17.json`
озвучиваются прежними ru_f1 (Сакура) и ru_f2 (начальница почты);
`render_menu_dialogue.py --lines ... --manifest cities_manifest.json --version 17`
поддерживает эти два тембра. Данные моделей не включаются в игру. Проверки
`verify_menu_voice_pack.py` и `verify_voice_pack.py` сверяют точные
тексты, записи, голоса, контрольные суммы, формат и громкость.
