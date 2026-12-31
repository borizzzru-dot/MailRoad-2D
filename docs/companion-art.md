# Питомцы • Mail Road 2D

`assets/companions.png` — оригинальный атлас для Mail Road. Генерация из корня проекта:
`node tools/generate_companions.mjs` (Node.js 22.15+). Зависимостей нет.
Три окраса с разной формой ушей, мордочки и хвоста. У каждого 48 кадров
64×56 с общим основанием (32,49): покой 0–15, бег 16–31, прыжок 32–37,
пригибание 38–42, реакция на касание 43–47.

`assets/pet_bark.wav` — запись [Tiny Dog Bark](https://freesound.org/people/qubodup/sounds/813120/)
(qubodup, 22 июня 2025, [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)),
исходная запись «Dog Shih Tzu Bark Single 06.wav» — Glitchedtones, CC0.
Использован HQ-вариант, моно PCM, 32 кГц, мягкие края, снижение уровня.
Громкость подчиняется настройке «Эффекты», в забеге лай тише, чем в меню.
