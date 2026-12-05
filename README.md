# VPS Browser

Firefox работает на VPS. Claude видит исходящий IP сервера. С компьютера ты управляешь окном через SSH.

## Установка на VPS одной командой

Подключись к VPS по SSH и вставь эту команду **в терминал сервера**, где видишь приглашение вроде `root@vm:~#`.

```bash
curl -fsSL https://raw.githubusercontent.com/wseinsshop-alt/VPS-Browser/main/install.sh -o install-vps-browser.sh && bash install-vps-browser.sh
```

Дождись строки **«Готово»**. На Ubuntu и Debian с systemd скрипт поставит Docker, если он нужен. На другом Linux подойдёт уже установленный Docker Engine 28+ с локальным сокетом. Повторный запуск подхватывает существующий Firefox и его профиль.

## Как открыть Firefox после установки

1. **На VPS** введи `exit`, чтобы вернуться к приглашению `PS C:\…>` на своём компьютере.
2. **В PowerShell на компьютере** вставь напечатанную команду, которая начинается с `ssh.exe`. Если установщик указал `SERVER_IP` или внутренний адрес, подставь тот адрес, по которому входил на VPS.
3. **В браузере на компьютере** открой адрес из инструкции, обычно `http://127.0.0.1:15800`. Оставь PowerShell открытым.

В адресной строке удалённого Firefox набери `api.ipify.org` и проверь IP. Затем там же открой `claude.ai` и пройди вход.

## Если связь прервалась

- **Во время установки Docker** пакеты продолжают ставиться на VPS. Подключись к серверу и повтори команду установки.
- **Во время работы с Firefox** повтори команду `ssh.exe` в PowerShell и обнови вкладку. Для постоянного исходящего IP закрепи адрес у хостера.

Профиль хранится в Docker-томе `vps-browser-profile`. Журнал Firefox доступен на VPS командой `sudo docker logs --tail 60 vps-browser`.

Для Firefox используется контейнер [jlesage/firefox](https://github.com/jlesage/docker-firefox). Привязка порта к loopback рассчитана на [Docker Engine 28 и новее](https://docs.docker.com/engine/network/port-publishing/).
