# VPS Browser

**Firefox на твоём VPS. Управление с компьютера по SSH.**

```text
Твой компьютер ── SSH ──► Firefox на VPS ── HTTPS ──► Claude
```

Claude и страница входа открываются внутри Firefox на сервере. Сайты видят внешний IP VPS. При обрыве SSH пропадает управление окном. После подключения открывается тот же Firefox с твоим профилем.

## Запуск с Windows

1. [Скачай ZIP](https://github.com/wseinsshop-alt/VPS-Browser/archive/refs/heads/main.zip), распакуй и дважды нажми **`VPS-Browser.cmd`**. Запускай файл на своём компьютере.
2. Введи IP своего VPS. Для SSH-логина, отличного от `root`, введи `пользователь@IP`. Если SSH работает на порту 22, нажми **Enter** на вопрос о порте.
3. Введи SSH-пароль в этом же окне, если он потребуется. Когда Firefox будет готов, вкладка откроется автоматически. Оставь окно установщика открытым.

Если Firefox уже установлен, скрипт подключится к существующему контейнеру с твоим профилем. В адресной строке **удалённого Firefox** набери `api.ipify.org`, проверь внешний IP VPS и открой `claude.ai` в том же окне. Ссылку входа из письма или CloudCLI тоже вставляй туда.

При обрыве связи снова запусти `VPS-Browser.cmd`. Для постоянного адреса проверь у хостера, что исходящий IP VPS закреплён.

## Установка из SSH на VPS

Нужен Linux VPS с SSH. На **Ubuntu или Debian с systemd** установщик поставит Docker Engine при необходимости. На другом Linux нужен Docker Engine **28+** с локальным сокетом `/var/run/docker.sock`.

В терминале VPS запусти установщик.

```bash
curl -fsSL https://raw.githubusercontent.com/wseinsshop-alt/VPS-Browser/main/install.sh -o install-vps-browser.sh && bash install-vps-browser.sh
```

Для ручного подключения после установки введи `exit` в приглашении `root@vm:~#`. Когда вернёшься к **`PS C:\…>`**, запусти напечатанную установщиком команду SSH и открой локальный адрес из инструкции. Windows-запуск выше выполняет эти шаги сам.

## Порты и профиль

| Если нужно | Что сделать |
| --- | --- |
| Подключиться к Firefox на другом порту | Из PowerShell в распакованной папке запусти `.\VPS-Browser.cmd -RemotePort 15810` с портом твоего Firefox. |
| Включить автопереподключение по SSH-ключу | Сначала настрой вход по ключу и подключись один раз, чтобы проверить ключ сервера. Затем запусти из PowerShell `.\VPS-Browser.cmd -Reconnect`. |
| Снова запустить Firefox | На VPS повтори установку. Установщик подхватит существующий контейнер, профиль и порт. |
| Посмотреть журнал | На VPS запусти `sudo docker logs --tail 60 vps-browser`. |

Профиль Firefox хранится в Docker-томе `vps-browser-profile`. Контейнер запускается после перезагрузки VPS, если он был запущен до неё. После перезагрузки снова подключи SSH-туннель.

Для Firefox используется контейнер [jlesage/firefox](https://github.com/jlesage/docker-firefox). Привязка порта к loopback рассчитана на [Docker Engine 28 и новее](https://docs.docker.com/engine/network/port-publishing/).
