#!/usr/bin/env bash
set -Eeuo pipefail

container_name='vps-browser'
profile_volume='vps-browser-profile'
image='jlesage/firefox:latest'
owner_label='io.github.wseinsshop-alt.vps-browser'
docker_install_unit='vps-browser-docker-install.service'
port=15800
custom_port=false
from_windows=false
docker_cmd=(env -u DOCKER_HOST -u DOCKER_CONTEXT docker -H unix:///var/run/docker.sock)

accent='' success='' reset=''
if [[ -t 1 && -z ${NO_COLOR+x} && ${TERM:-dumb} != dumb ]]; then
    accent=$'\033[1;36m'
    success=$'\033[1;32m'
    reset=$'\033[0m'
fi

section() { printf '\n%s%s%s\n' "$accent" "$1" "$reset"; }
fail() { printf '\nОшибка. %s\n' "$1" >&2; exit 1; }

as_root() {
    if (( EUID == 0 )); then
        "$@"
    else
        command -v sudo >/dev/null || fail 'Для установки Docker нужен root или sudo.'
        sudo "$@"
    fi
}

usage() {
    cat <<'HELP'
VPS BROWSER  /  Установка Firefox на VPS

  bash install.sh                 порт 15800 или порт существующего контейнера
  bash install.sh --port 15810    другой порт для новой установки
  bash install.sh --help          эта справка
HELP
}

while (( $# )); do
    case "$1" in
        --port)
            [[ ${2:-} =~ ^[0-9]{1,5}$ ]] || fail 'Укажи номер порта после --port.'
            port=$((10#$2))
            (( port >= 1024 && port <= 65535 )) || fail 'Порт должен быть в диапазоне 1024–65535.'
            custom_port=true
            shift 2
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        --from-windows)
            from_windows=true
            shift
            ;;
        *)
            fail "Неизвестный параметр $1. Используй --help."
            ;;
    esac
done

install_docker() {
    local ID='' VERSION_CODENAME='' UBUNTU_CODENAME='' codename architecture docker_key
    [[ -r /etc/os-release ]] || fail 'На этом VPS нужен установленный Docker Engine 28 или новее.'
    # shellcheck disable=SC1091
    source /etc/os-release
    case "$ID" in
        ubuntu) codename=${UBUNTU_CODENAME:-$VERSION_CODENAME} ;;
        debian) codename=$VERSION_CODENAME ;;
        *) fail 'Автоустановка Docker доступна на Ubuntu и Debian. Для этой ОС установи Docker Engine 28 или новее.' ;;
    esac
    [[ $codename =~ ^[a-z0-9]+$ ]] || fail 'Не удалось определить выпуск Ubuntu или Debian.'

    section 'Установка Docker Engine'
    as_root apt-get update
    as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ca-certificates curl

    if ! apt-cache policy docker-ce | awk '$1 == "Candidate:" && $2 != "(none)" { found = 1 } END { exit !found }'; then
        architecture=$(dpkg --print-architecture)
        docker_key=$(curl --fail --silent --show-error --location --retry 2 --max-time 30 \
            "https://download.docker.com/linux/$ID/gpg") || fail 'Не удалось загрузить ключ репозитория Docker.'
        [[ $docker_key == *'-----BEGIN PGP PUBLIC KEY BLOCK-----'* ]] || fail 'Docker вернул неверный формат ключа.'
        as_root install -m 0755 -d /etc/apt/keyrings
        printf '%s\n' "$docker_key" | as_root tee /etc/apt/keyrings/vps-browser-docker.asc >/dev/null
        as_root chmod 0644 /etc/apt/keyrings/vps-browser-docker.asc
        as_root tee /etc/apt/sources.list.d/vps-browser-docker.sources >/dev/null <<SOURCE
Types: deb
URIs: https://download.docker.com/linux/$ID
Suites: $codename
Components: stable
Architectures: $architecture
Signed-By: /etc/apt/keyrings/vps-browser-docker.asc
SOURCE
        as_root apt-get update
    fi

    printf 'Устанавливаю пакеты Docker. Если SSH оборвётся, этот этап продолжится на VPS.\n'
    as_root systemd-run --unit="$docker_install_unit" --collect --wait --quiet \
        --property=Type=exec --property=RuntimeMaxSec=15min \
        /usr/bin/env DEBIAN_FRONTEND=noninteractive /usr/bin/apt-get -o DPkg::Lock::Timeout=120 \
        install -y --no-remove --no-install-recommends docker-ce docker-ce-cli containerd.io ||
        fail 'APT не установил Docker. Посмотри журнал sudo journalctl -u vps-browser-docker-install -n 60 и повтори запуск.'
    as_root systemctl enable --now docker
}

get_docker_version() {
    "${docker_cmd[@]}" version --format '{{.Server.Version}}'
}

section 'VPS BROWSER  /  Установщик'
printf 'Удалённый Firefox через SSH\n'
[[ $(uname -s) == Linux ]] || fail 'Запусти этот установщик по SSH на Linux VPS.'

if systemctl is-active --quiet "$docker_install_unit" 2>/dev/null; then
    section 'Жду завершения установки Docker'
    while systemctl is-active --quiet "$docker_install_unit"; do
        sleep 2
    done
fi

if ! command -v docker >/dev/null; then
    install_docker
fi

section 'Проверка Docker'
if ! version=$(get_docker_version 2>/dev/null); then
    if (( EUID != 0 )); then
        command -v sudo >/dev/null || fail 'Для доступа к Docker запусти установщик от root или через sudo.'
        sudo -v
        docker_cmd=(sudo "${docker_cmd[@]}")
    fi
    if ! version=$(get_docker_version 2>/dev/null); then
        as_root systemctl start docker || fail 'Не удалось запустить локальный Docker через systemd.'
        version=$(get_docker_version) || fail 'Локальный Docker недоступен.'
    fi
fi
if [[ ! $version =~ ^([0-9]+)\. ]] || (( ${BASH_REMATCH[1]} < 28 )); then
    fail "Нужен Docker Engine 28 или новее для закрытого порта на 127.0.0.1. Сейчас установлен $version."
fi
printf 'Docker Engine %s\n' "$version"
command -v curl >/dev/null || fail 'Установи curl для проверки готовности Firefox и запусти установщик снова.'

section 'Запуск Firefox'
if label=$("${docker_cmd[@]}" container inspect --format "{{index .Config.Labels \"$owner_label\"}}" "$container_name" 2>/dev/null); then
    [[ $label == 'true' ]] || fail "Имя контейнера $container_name уже занято. Выбери другое имя для существующего контейнера и повтори запуск."
    binding=$("${docker_cmd[@]}" container inspect --format \
        '{{range index .HostConfig.PortBindings "5800/tcp"}}{{.HostIp}}:{{.HostPort}}{{end}}' "$container_name")
    [[ $binding =~ ^127\.0\.0\.1:([0-9]+)$ ]] || fail 'У существующего контейнера изменена привязка порта. Проверь его настройки в Docker.'
    current_port=${BASH_REMATCH[1]}
    if $custom_port && [[ $port != "$current_port" ]]; then
        fail "Firefox уже настроен на порт $current_port. Запусти установщик без --port, чтобы использовать его."
    fi
    port=$current_port
    if [[ $("${docker_cmd[@]}" container inspect --format '{{.State.Running}}' "$container_name") != true ]]; then
        "${docker_cmd[@]}" start "$container_name" >/dev/null
    fi
    printf 'Использую существующий контейнер и профиль.\n'
else
    id=$("${docker_cmd[@]}" create \
        --name "$container_name" --label "$owner_label=true" \
        --restart unless-stopped --shm-size 512m \
        --publish "127.0.0.1:$port:5800" \
        --mount "type=volume,source=$profile_volume,target=/config" \
        "$image") || fail 'Не удалось создать контейнер Firefox. Проверь сообщение Docker выше.'
    if ! "${docker_cmd[@]}" start "$id" >/dev/null; then
        "${docker_cmd[@]}" container rm "$id" >/dev/null
        fail "Firefox не запустился. Если порт $port занят, повтори установку с --port 15810."
    fi
fi

for (( attempt = 1; attempt <= 60; attempt++ )); do
    if curl --noproxy '*' --fail --silent --max-time 2 "http://127.0.0.1:$port/" >/dev/null &&
        "${docker_cmd[@]}" exec "$container_name" pidof firefox >/dev/null 2>&1; then
        break
    fi
    sleep 1
done
(( attempt <= 60 )) || fail 'Firefox не вышел в готовность. Посмотри журнал командой sudo docker logs --tail 60 vps-browser и повтори установку.'

printf '\n%sГотово%s  /  Firefox слушает 127.0.0.1:%s на VPS\n' "$success" "$reset" "$port"
if $from_windows; then
    exit 0
fi

login=${SUDO_USER:-$(id -un)}
[[ $login =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]*$ ]] || login='SSH_USER'
read -r _ _ ssh_host ssh_port <<< "${SSH_CONNECTION:-}"
if [[ ! $ssh_host =~ ^[0-9A-Fa-f:.]+$ || $ssh_host == 127.* || $ssh_host == ::1 ]]; then
    ssh_host=SERVER_IP
fi
[[ $ssh_port =~ ^[0-9]+$ ]] || ssh_port=22

section '1. На VPS выйди из SSH'
printf '  exit\n'

section '2. В PowerShell на компьютере (PS C:\\...>)'
if [[ $ssh_host == SERVER_IP ]]; then
    printf 'Подставь адрес своего VPS вместо SERVER_IP.\n'
else
    printf 'Если для входа по SSH ты использовал другой адрес, подставь его в конце команды.\n'
fi
printf '\n  ssh.exe -NT -o ExitOnForwardFailure=yes -o ServerAliveInterval=20 -p %s -L 127.0.0.1:%s:127.0.0.1:%s %s@%s\n' \
    "$ssh_port" "$port" "$port" "$login" "$ssh_host"

section '3. На компьютере открой браузер'
printf '  http://127.0.0.1:%s\n\n' "$port"
printf 'Оставь окно PowerShell открытым.\n'
printf 'Внутри удалённого Firefox набери api.ipify.org и проверь внешний IP VPS.\n'
printf 'Потом в том же окне открой claude.ai и пройди вход.\n'
