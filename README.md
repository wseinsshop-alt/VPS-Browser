# VPS Browser

**Firefox на твоём VPS. Управление с компьютера по SSH.**

```text
Твой компьютер ── SSH ──► Firefox на VPS ── HTTPS ──► Claude
```

Claude и страница входа открываются внутри Firefox на сервере. Сайты видят внешний IP VPS. При обрыве SSH пропадает управление окном. После подключения открывается тот же Firefox с твоим профилем.

## Установка на VPS

Нужен Linux VPS с SSH-доступом. На **Ubuntu или Debian с systemd** установщик поставит Docker Engine из официального репозитория, если его ещё нет. На другом Linux можно использовать уже работающий Docker Engine **28+** с локальным сокетом `/var/run/docker.sock`. Для установки Docker нужен root или sudo. Для загрузки установщика нужен curl.

Подключись к VPS по SSH и вставь эту команду **в терминал сервера**.

```bash
curl -fsSL https://raw.githubusercontent.com/wseinsshop-alt/VPS-Browser/main/install.sh -o install-vps-browser.sh && bash install-vps-browser.sh
```

Установщик запускает Firefox в Docker, проверяет его готовность и печатает команду подключения. Окно доступно на `127.0.0.1:15800` VPS. Для доступа с компьютера нужен SSH-туннель.

## Подключение с Windows

Открой PowerShell **на своём компьютере**. Вставь команду, которую напечатал установщик, или подставь SSH-логин и IP вместо `user@SERVER_IP`.

```powershell
ssh -NT -o ExitOnForwardFailure=yes -o ServerAliveInterval=20 -L 127.0.0.1:15800:127.0.0.1:15800 user@SERVER_IP
```

Оставь окно PowerShell открытым. В браузере на компьютере открой [окно удалённого Firefox](http://127.0.0.1:15800).

1. **В адресной строке удалённого Firefox** набери `api.ipify.org` и проверь внешний IP VPS.
2. Открой `claude.ai` в том же окне и пройди вход. Ссылку из письма или из CloudCLI скопируй в адресную строку удалённого Firefox.

Если SSH оборвётся, повтори команду и обнови окно удалённого Firefox. Для постоянного адреса проверь у хостера, что **исходящий IP VPS закреплён**.

### Автоматическое переподключение

Скрипт для Windows держит открытым SSH-туннель и повторяет подключение после обрыва. Для режима `-Reconnect` сначала подключись к VPS обычной командой SSH, проверь ключ сервера и настрой вход по SSH-ключу без запроса пароля. Затем запусти в PowerShell.

```powershell
Invoke-WebRequest -UseBasicParsing https://raw.githubusercontent.com/wseinsshop-alt/VPS-Browser/main/connect.ps1 -OutFile .\connect.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\connect.ps1 -Destination user@SERVER_IP -Reconnect
```

## Порты и профиль

| Если нужно | Что сделать |
| --- | --- |
| Использовать SSH-порт, отличный от 22 | Добавь `-p НОМЕР` к `ssh` или `-SshPort НОМЕР` к `connect.ps1`. |
| Выбрать другой порт на VPS при установке | На VPS запусти `bash install-vps-browser.sh --port 15810`. Установщик напечатает команду с выбранным портом. Для `connect.ps1` укажи `-RemotePort 15810`. |
| Освободить порт на компьютере для туннеля | Выбери другой локальный порт, например `-LocalPort 15811` в `connect.ps1`. Открывай адрес с этим портом. |
| Снова запустить Firefox | На VPS повтори установку. Установщик подхватит существующий контейнер, профиль и порт. |
| Посмотреть журнал | На VPS запусти `sudo docker logs --tail 60 vps-browser`. |

Профиль Firefox хранится в Docker-томе `vps-browser-profile`. Контейнер запускается после перезагрузки VPS, если он был запущен до неё. После перезагрузки снова подключи SSH-туннель.

Для Firefox используется контейнер [jlesage/firefox](https://github.com/jlesage/docker-firefox). Привязка порта к loopback рассчитана на [Docker Engine 28 и новее](https://docs.docker.com/engine/network/port-publishing/).
