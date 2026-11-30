# App Store: страница приложения

Тексты для App Store Connect на двух языках (SPEC D12, D19). Лимиты Apple: название и подзаголовок — 30 символов, промотекст — 170, ключевые слова — 100 байт (кириллица — 2 байта на букву, через запятую без пробелов, без слов из названия и подзаголовка), описание — 4000. Все тексты в лимитах.

## Общее

| Поле | Значение |
|---|---|
| Основная категория | Health & Fitness / Здоровье и фитнес |
| Дополнительная категория | Sports / Спорт |
| Возрастной рейтинг | 4+ (все ответы анкеты — «нет») |
| Цена | Бесплатно |
| Приватность | Data Not Collected (D11) |
| Privacy Policy URL | https://personan1.github.io/SetLoop/privacy/ |
| Support URL | https://personan1.github.io/SetLoop/support/ |
| Marketing URL | https://personan1.github.io/SetLoop/ |
| Страница в App Store | https://apps.apple.com/ru/app/setloop-timer/id6837319745 |
| Copyright | 2026 Aleksandr Vasilev (написание — как в аккаунте разработчика) |

## Русский

**Название:** SetLoop

**Подзаголовок:** Интервальный таймер тренировок

**Промотекст** (можно менять без ревью):

Соберите таймер для тренировки любой сложности: блоки, сеты, любые сочетания. Звуки, голос и таймер на экране блокировки. Бесплатно и без рекламы.

**Ключевые слова:**

табата,кроссфит,хиит,бокс,раунды,сеты,отдых,фитнес,зал

**Описание:**

SetLoop — интервальный таймер для тренировки любой сложности. Соберите её из блоков и сетов — вся структура видна сразу на цветной полосе.

ВОЗМОЖНОСТИ
• Шаги: подготовка, работа, отдых, заминка — у каждого свой цвет.
• Блоки с повторами, например 20 секунд работы и 10 отдыха ×8.
• Сеты с отдыхом между ними.
• Готовые таймеры: табата и другие.
• До старта видно общее время, работу и отдых.

ВО ВРЕМЯ ТРЕНИРОВКИ
• Крупный отсчёт, видно издалека.
• Звуки, голос и вибрация перед сменой шага.
• Таймер на экране блокировки и в Dynamic Island, с паузой и пропуском.
• История всех тренировок.

НАСТРОЙКИ
• Звуки, голос, вибрация.
• Сигналы в беззвучном режиме.
• Пауза при звонке, экран не гаснет.
• Цвета шагов, светлая и тёмная тема.
• Синхронизация через iCloud: таймеры, история и настройки на всех ваших iPhone.

Бесплатно, без рекламы и регистрации. Данные хранятся на вашем iPhone и в вашем iCloud.

**Что нового в 1.2** (поле «Что нового»):

• Синхронизация iCloud. Таймеры, история тренировок и настройки теперь одинаковые на всех ваших устройствах с одной учётной записью iCloud. Ничего включать не нужно; статус — в Настройках → iCloud.

Вопросы и идеи: t.me/setnewloop

## English

**Name:** SetLoop

**Subtitle:** Interval Workout Timer

**Promotional text:**

Build a timer for any workout: blocks, sets, any combination. Sounds, voice and a timer on the Lock Screen. Free, no ads.

**Keywords:**

hiit,tabata,crossfit,emom,circuit,round,boxing,rest,sets,reps,gym,fitness,exercise,training

**Description:**

SetLoop is an interval timer for any workout. Build it from blocks and sets — the whole structure is visible at a glance as one colored strip.

FEATURES
• Steps: prepare, work, rest, cooldown — each with its own color.
• Blocks with repeats, e.g. 20 seconds of work and 10 of rest ×8.
• Sets with rest between them.
• Ready-made timers: Tabata and more.
• Total time, work and rest shown before you start.

DURING THE WORKOUT
• Large countdown, readable from afar.
• Sounds, voice and vibration before each step change.
• Timer on the Lock Screen and in the Dynamic Island, with pause and skip.
• History of every workout.

SETTINGS
• Sounds, voice, vibration.
• Signals in Silent mode.
• Pause on calls, keep the screen on.
• Step colors, light and dark theme.
• iCloud sync: timers, history and settings on all your iPhones.

Free, no ads, no sign-up. Your data stays on your iPhone and in your iCloud.

**What's New in 1.2:**

• iCloud sync. Timers, workout history and settings are now the same on all your devices signed in to one iCloud account. Nothing to turn on; see the status in Settings → iCloud.

Questions and ideas: t.me/setnewloop

## Notes for App Review

English, в поле App Review Information → Notes:

> SetLoop needs no account or sign-in. Data stays on the device and, if the user is signed in to iCloud, syncs through the user's private CloudKit database (timers, history, settings). Nothing is sent to the developer.
>
> How to test:
> 1. Tap the play button next to "Tabata 20/10" (an example timer). The workout screen opens and the step sounds start.
> 2. Lock the phone. The current step and a countdown appear on the Lock Screen (Live Activity) and in the Dynamic Island. The step sounds keep playing while locked.
> 3. On the Lock Screen, tap Pause, then Resume, then Skip: the workout follows. Unlock to see the same state in the app.
> 4. Tap Finish to see the summary and save the workout to History.
> 5. Siri / Shortcuts: say "Start Tabata 20/10 in SetLoop", or use the "Start Timer" action in the Shortcuts app. "Pause SetLoop" and "Resume SetLoop" control a running workout.
>
> Background audio: the audio background mode plays step sounds and voice prompts while the screen is locked during a workout; without it the cues stop when the phone locks. The audio session is active only during a workout and ends when it finishes. Music from other apps keeps playing and is only lowered briefly around each cue.
> If a call, Siri or an alarm interrupts the workout, it pauses (can be turned off in Settings).

## Скриншоты

Готовые снимки 6.9″ (1320×2868, PNG без прозрачности) лежат в `docs/appstore/en/` и `docs/appstore/ru/`. Для слота «iPhone с Dynamic Island (средний дисплей)» те же кадры лежат в `docs/appstore/en-upload/` и `docs/appstore/ru-upload/` (1206×2622, PNG без прозрачности). Шапка: `docs/appstore/header-3840x1646.png` (3840×1646), уменьшенный просмотр — `docs/appstore/header-preview.jpg`. Загружать в этом порядке:

1. `1-list.png` — список таймеров: каждый таймер — цветная полоса.
2. `2-overview.png` — обзор таймера: структура и итоги до старта.
3. `3-editor.png` — редактор: блоки, циклы, сеты.
4. `4-workout.png` — тренировка: крупный отсчёт.
5. `5-lock.png` — Live Activity на экране блокировки.

Сняты в симуляторе iPhone 18 Pro Max (iOS 27), время в статус-баре 9:41, язык системы совпадает с языком снимков. С версии 1.1 для пересъёмки запускать приложение с аргументом `-hideTips`, чтобы подсказки (SPEC D23) не попали в кадр.
