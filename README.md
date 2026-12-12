<p align="center"><img src="assets/logo-256.png" width="160" alt="KeepAwake"></p>
<h1 align="center">KeepAwake</h1>
<p align="center"><b>Mac не засыпает даже с закрытой крышкой.</b><br>Один клик в строке меню.</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%2B-black?logo=apple" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Swift-SwiftUI-F05138?logo=swift&logoColor=white" alt="Swift">
  <img src="https://img.shields.io/badge/Universal-Apple%20Silicon%20%2B%20Intel-6E56CF" alt="Universal">
  <img src="https://img.shields.io/badge/size-tiny-2EB8A0" alt="tiny">
</p>

<p align="center">
  <a href="#как-пользоваться">Как пользоваться</a> ·
  <a href="#безопасность">Безопасность</a> ·
  <a href="#сборка">Сборка</a> ·
  <a href="#удаление">Удаление</a>
</p>

<p align="center"><img src="assets/screenshot-on.png" width="720"></p>

## Возможности

| | |
|---|---|
| 🌙 **Один клик** | Включил — Mac не спит. Выключил — всё как обычно. |
| 💻 **Закрытая крышка** | Claude Code, сборки, загрузки и SSH работают дальше. |
| 🔋 **Защита батареи** | Сам выключается на 10% от батареи. |
| 🔐 **Узкие права** | sudoers разрешает только `pmset disablesleep 0/1`. |
| 🚀 **При входе** | Опционально запускается вместе с системой. |

## Зачем

Закрытая крышка усыпляет Mac принудительно: `caffeinate` и большинство «анти-сон» приложений тут не помогают.
KeepAwake включает системный переключатель `pmset disablesleep`, поэтому Claude Code, сборки, загрузки и SSH-сессии продолжают работать с закрытой крышкой.

## Как пользоваться

1. Нажми на луну в строке меню.
2. Нажми **«Не давать спать»**. В первый раз macOS один раз спросит пароль.
3. Переключатель **«Гасить подсветку клавиатуры»** (включён по умолчанию) выключает подсветку, пока KeepAwake работает, а потом возвращает прежнюю яркость. На Mac без подсветки его нет.
4. Закрой крышку. Чтобы вернуть обычный режим, нажми кнопку ещё раз или выйди из приложения.

## Безопасность

- **Один пароль, один раз.** KeepAwake ставит узкое правило в `/etc/sudoers.d/keepawake`. Оно разрешает только две команды: `pmset -a disablesleep 1` и `pmset -a disablesleep 0`. Правило проверяется через `visudo` перед установкой.
- **Защита батареи.** От батареи на 10% KeepAwake выключается сам.
- **Выход = обычный сон.** Выход из приложения, перезагрузка и выход из системы возвращают обычный режим.
- Не клади работающий Mac с закрытой крышкой в рюкзак: он продолжает греться.

## Если что-то не так

Нажми значок 💬 внизу окна или «Сообщить о проблеме» под ошибкой. Откроется новый issue на GitHub, в котором уже указаны версия macOS, тип процессора, состояние приложения и текст ошибки. Останется описать, что случилось.

## Сборка

Нужны только Command Line Tools (`xcode-select --install`), Xcode не требуется.

```bash
./build.sh      # → build/KeepAwake.app, .zip, .dmg (universal)
./setup.sh      # собрать, поставить в /Applications и создать приватный GitHub-репозиторий
```

GitHub Actions собирает приложение на каждый push. Тег `v*` выпускает релиз с `.dmg` и `.zip`.

## Удаление

```bash
sudo pmset -a disablesleep 0
sudo rm /etc/sudoers.d/keepawake
rm -rf /Applications/KeepAwake.app
```

<p align="center"><img src="assets/screenshot-off.png" width="720"></p>
