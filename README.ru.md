<p align="center"><img src="assets/logo-256.png" width="150" alt="Логотип KeepAwake: открытый глаз с полумесяцем внутри"></p>
<h1 align="center">KeepAwake</h1>
<p align="center"><b>Mac не засыпает даже с закрытой крышкой.</b><br>Один клик в строке меню.</p>

<p align="center">
  <a href="https://github.com/danielkrinets/KeepAwake/releases/latest"><img src="https://img.shields.io/github/v/release/danielkrinets/KeepAwake?color=3B3F9E" alt="Последний релиз"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-black?logo=apple" alt="macOS 13 и новее">
  <img src="https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-universal-555" alt="Apple Silicon и Intel">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-555" alt="Лицензия MIT"></a>
</p>

<p align="center"><a href="README.md">English</a> · <b>Русский</b></p>

<p align="center"><a href="https://github.com/danielkrinets/KeepAwake/releases/latest/download/KeepAwake.dmg"><b>Скачать KeepAwake.dmg</b></a></p>

<p align="center">
  <img src="assets/screenshot-ru-light.png" width="300" alt="Окно KeepAwake, светлая тема">
  &nbsp;&nbsp;
  <img src="assets/screenshot-ru-dark.png" width="300" alt="Окно KeepAwake, тёмная тема">
</p>

## Зачем

Закрытая крышка усыпляет Mac принудительно, и `caffeinate` тут не помогает. KeepAwake включает системную настройку `pmset disablesleep`, поэтому сборки, загрузки, SSH-сессии и ИИ-агенты продолжают работать с закрытой крышкой.

## Возможности

| | |
|---|---|
| **Не давать спать** | Mac не засыпает ни с открытой, ни с закрытой крышкой. |
| **Не гасить экран** | Экран не выключается, пока тебя нет. |
| **Защита от выгорания** | Через 1–60 минут без действий (сколько выберешь) яркость всех экранов уходит на минимум. Тронь мышь или клавишу, и она вернётся. **«Затемнить сейчас»** делает это сразу. |
| **Подсветка клавиатуры** | Включает и выключает подсветку клавиш. |
| **Расписание** | Включает и выключает «Не давать спать» в заданное время по отмеченным дням. Спящий Mac оно не разбудит, и KeepAwake должен быть запущен. |
| **Защита батареи** | От батареи KeepAwake сам выключается на 10%. |
| **Открывать при входе** | Запускается вместе с Mac. |

## Установка

1. Скачай [KeepAwake.dmg](https://github.com/danielkrinets/KeepAwake/releases/latest/download/KeepAwake.dmg), открой его и перетащи KeepAwake в «Программы».
2. Запусти KeepAwake. Приложение не заверено Apple, поэтому macOS заблокирует первый запуск. Открой **Системные настройки → Конфиденциальность и безопасность** и нажми **«Всё равно открыть»**.
3. Нажми на луну в строке меню и выбери **«Не давать спать»**. macOS один раз спросит пароль.

## Как работает защита от выгорания

- **Встроенный экран и мониторы Apple:** настоящая подсветка уходит на самый низкий видимый уровень, а потом возвращается ровно к прежнему.
- **Другие мониторы:** большинство не даёт macOS менять их яркость, поэтому KeepAwake затемняет саму картинку на 92%. Настройка подсветки монитора не меняется.
- Защита работает, пока включено «Не давать спать», и ждёт, если другое приложение просит macOS не гасить экран. Обычно так делают видеоплееры и звонки.

## Безопасность

- Пароль нужен, чтобы поставить одно узкое правило `/etc/sudoers.d/keepawake`. Оно разрешает ровно две команды: `pmset -a disablesleep 1` и `pmset -a disablesleep 0`.
- KeepAwake ничего не собирает. **«Сообщить о баге»** открывает в браузере заполненную форму на GitHub, а отправлять её или нет, решаешь ты.
- Выход из приложения возвращает обычный сон.
- Не клади работающий Mac с закрытой крышкой в сумку: он продолжает греться.

## Сборка из исходников

Нужны Command Line Tools (`xcode-select --install`), Xcode не требуется.

```bash
./build.sh      # build/KeepAwake.app, .dmg и .zip
./install.sh    # собрать и установить в /Applications
```

## Удаление

Заверши KeepAwake и выполни:

```bash
sudo pmset -a disablesleep 0
sudo rm /etc/sudoers.d/keepawake
rm -rf /Applications/KeepAwake.app
```

## Ограничения

Подсветка клавиатуры и яркость встроенного экрана работают через закрытые компоненты macOS, потому что открытых у Apple нет. Обновление macOS может их сломать. Остальное продолжит работать.

## Автор

[Даниэль Кринец](https://github.com/danielkrinets). Нашли баг? [Сообщите о нём](https://github.com/danielkrinets/KeepAwake/issues/new/choose).

Лицензия [MIT](LICENSE)
