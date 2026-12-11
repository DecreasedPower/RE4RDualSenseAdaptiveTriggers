# Resident Evil 4 Remake — DualSense Adaptive Triggers

A REFramework Lua mod for the Windows version of Resident Evil 4 Remake. It enables weapon-specific L2 and R2 resistance on a wired DualSense using the game's own adaptive trigger profiles and firing logic.

[Инструкция на русском](#инструкция-на-русском)

## Requirements

- Resident Evil 4 Remake on Windows, tested on Steam build `22377325`.
- [REFramework for RE4](https://github.com/praydog/REFramework/releases).
- A DualSense connected via USB and detected directly by the game. If the game sees it as an Xbox controller, try disabling Steam Input for RE4 in **Steam → Library → Resident Evil 4 → Properties → Controller**.

## Install and use

1. Close the game.
2. Download [`RE4_DualSensePrototype.lua`](RE4_DualSensePrototype.lua) using **Download raw file** on GitHub.
3. Copy it to `reframework/autorun/` inside the game folder (the folder containing `re4.exe`).
4. Start the game. The mod starts **off** each session. Press **F10** to toggle it, or open REFramework (**Insert** by default) and select **Script Generated UI → RE4 DualSense → Adaptive weapon triggers (F10)**.

Close the REFramework menu before testing. The mod clears trigger resistance while the menu is open or the game is paused.

To uninstall, turn the mod off, close the game, and remove `reframework/autorun/RE4_DualSensePrototype.lua`.

## Compatibility and scope

- Tested alongside an existing REFramework (`dcbe163`, TDB 71) and the RE4 DLSS mod. Installation adds only the Lua file. **F8** still reloads DLSS settings; this mod uses **F10**.
- A handgun, shotgun, and rifle were tested in gameplay, including weapon switching and pause. All 13 referenced weapon profile assets matched between the tested PC and PS5 builds and were exercised on a USB bench; this does not establish identical controller behavior on PS5.
- The mod handles adaptive weapon triggers only. It does not add DualSense HD haptics.

If the triggers have no effect, check the USB connection and Steam Input setting, then look for `[RE4-DualSense/Prototype]` in `re2_framework_log.txt` in the game folder. In a bug report, include the game build, REFramework version, and the weapon and game mode you tested.

## Инструкция на русском

Мод включает сопротивление L2 и R2 в Resident Evil 4 Remake на Windows, используя штатные профили оружия и игровую логику выстрела. Проверено на Steam build `22377325` с DualSense по USB.

1. Установи [REFramework для RE4](https://github.com/praydog/REFramework/releases), если его ещё нет. Закрой игру.
2. Скачай [`RE4_DualSensePrototype.lua`](RE4_DualSensePrototype.lua) кнопкой **Download raw file** и положи в `reframework/autorun/` в папке с `re4.exe`.
3. При каждом запуске мод **выключен**. Переключатель — **F10** или **Insert → Script Generated UI → RE4 DualSense → Adaptive weapon triggers (F10)**. Закрой меню после включения: в меню REFramework и на паузе сопротивление сбрасывается.

Если игра видит DualSense как геймпад Xbox, попробуй отключить Steam Input для RE4 в свойствах игры. Запись о загрузке мода ищи по `[RE4-DualSense/Prototype]` в `re2_framework_log.txt`.

Совместная работа с REFramework и DLSS проверена. **F8** по-прежнему перечитывает настройки DLSS. В игре проверены пистолет, дробовик и винтовка; HD-вибрации в моде нет.

Для удаления выключи мод, закрой игру и удали только `reframework/autorun/RE4_DualSensePrototype.lua`.
