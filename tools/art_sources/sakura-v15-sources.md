# Источники новых анимаций Сакуры

Использован встроенный генератор изображений. Референс: персонаж из
пользовательского проекта Mail Road 2D v14, файл `assets/sakura/sakura_right.png`
(лист в масштабе 50%). Три отдельных новых листа с ключевыми позами
обработаны локально; игровой atlas содержит только выбранные,
выровненные изображения и промежуточные кадры.

Основные условия запросов генерации:

1. **sakura-v15-emotion-keys.png** — Expansion sprite sheet for the exact
   pixel-art anime postwoman in reference. Preserve the adult heroine's red
   ponytail, blue eyes, navy peaked cap with gold badge, navy postal uniform
   with gold trim, pleated skirt and opaque shorts, white gloves, knee socks,
   black shoes and brown satchel. Eight completely separate right-facing
   full-body sprites, four low duck poses in the first row; hurt/recoil,
   recovery, proud happy smile and joyful raised fist in the second.
   Crisp original-style shaded pixel art, genuine transparent alpha,
   no labels, scenery, ground shadows or cropped limbs.
2. **sakura-v15-crouch-keys.png** — Eight sequential low duck-run poses,
   based on the first generated reference, 4 columns × 2 rows. Constant
   low height around 55–60% of the normal standing pose. Contact,
   compression, passing and reaching each foot in alternate phases.
   Knees bent, torso low, satchel naturally swinging, feet baseline
   consistent, distinctive costume and ponytail retained, transparent alpha.
3. **sakura-v15-expression-keys.png** — Four emotional full-body
   sprites in a 2 × 2 grid, reference-matched adult character:
   concern/listening, determined relief, proud celebration, joyful wave
   with laughter. Same outfit and proportions, transparent background,
   separate sprites without props/labels.

Все исходные листы используются как материалы проекта, а не как
дополнительные игровые текстуры. Ключевые кадры движения из v14
сохраняются. Интерполяция создаёт новые промежуточные формы,
но не заменяет позы простым повторением или полупрозрачным
наложением исходников.
