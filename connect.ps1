[CmdletBinding()]
param(
    [string] $Destination,
    [ValidateRange(1, 65535)]
    [int] $SshPort = 22,
    [ValidateRange(1024, 65535)]
    [int] $RemotePort = 15800,
    [ValidateRange(1024, 65535)]
    [int] $LocalPort = $RemotePort,
    [switch] $Install,
    [switch] $Reconnect
)

$ErrorActionPreference = 'Continue'
$ssh = Get-Command ssh.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $ssh) {
    throw 'Включи «Клиент OpenSSH» в дополнительных компонентах Windows.'
}

if ([string]::IsNullOrWhiteSpace($Destination)) {
    if ($Install) {
        $Destination = (Read-Host 'Адрес VPS (IP или пользователь@IP)').Trim()
        if ($Destination -and $Destination -notmatch '@') {
            $Destination = "root@$Destination"
        }
        if (-not $PSBoundParameters.ContainsKey('SshPort')) {
            $enteredPort = (Read-Host 'Порт SSH (Enter для 22)').Trim()
            if ($enteredPort) {
                if ($enteredPort -notmatch '^[0-9]{1,5}$' -or [int]$enteredPort -lt 1 -or [int]$enteredPort -gt 65535) {
                    throw 'Порт SSH должен быть числом от 1 до 65535.'
                }
                $SshPort = [int]$enteredPort
            }
        }
    } else {
        $Destination = Read-Host 'Введи SSH-адрес в формате пользователь@сервер'
    }
}
if ($Destination -notmatch '^(?:[a-z0-9_.-]+@)?(?:[a-z0-9][a-z0-9_.-]*|[0-9a-f]*:[0-9a-f:.]+)$') {
    throw 'Укажи SSH-адрес в формате пользователь@сервер или имя из конфигурации SSH.'
}

if ($Install -and -not $PSBoundParameters.ContainsKey('LocalPort')) {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
    try {
        $listener.Start()
        $LocalPort = $listener.LocalEndpoint.Port
    } finally {
        $listener.Stop()
    }
}

$localUrl = "http://127.0.0.1:$LocalPort/"
$forward = "127.0.0.1:${LocalPort}:127.0.0.1:${RemotePort}"
$sshArguments = @(
    '-p', $SshPort
    '-o', 'ExitOnForwardFailure=yes'
    '-o', 'ConnectTimeout=10'
    '-o', 'ServerAliveInterval=20'
    '-o', 'ServerAliveCountMax=3'
    '-L', $forward
)
if ($Reconnect) {
    $sshArguments += @('-o', 'BatchMode=yes')
}
$sshArguments += $Destination

Write-Host ''
Write-Host 'VPS BROWSER  /  Подключение' -ForegroundColor Cyan
Write-Host "Сервер   $Destination"
if ($Install) {
    Write-Host 'Введи пароль SSH в этом окне, если он потребуется.'
    Write-Host 'Когда Firefox будет готов, его окно откроется на компьютере.'
} else {
    Write-Host "Браузер  $localUrl"
    Write-Host 'Открой этот адрес после подключения SSH.'
}
Write-Host 'Оставь это окно открытым, пока пользуешься Firefox.'
if ($Reconnect) {
    Write-Host 'Переподключение включено. SSH использует ключ и ранее проверенный адрес сервера.'
}
Write-Host ''

$setupComplete = $false
if ($Install) {
    $installerPath = Join-Path $PSScriptRoot 'install.sh'
    if (Test-Path -LiteralPath $installerPath -PathType Leaf) {
        $installer = [System.IO.File]::ReadAllBytes($installerPath)
    } else {
        $download = Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -ErrorAction Stop -Uri 'https://raw.githubusercontent.com/wseinsshop-alt/VPS-Browser/main/install.sh'
        $installer = $download.RawContentStream.ToArray()
    }
    $payload = [Convert]::ToBase64String($installer)
    $bootstrap = 'tmp=$(mktemp /tmp/vps-browser.XXXXXXXX) || exit 1; trap ''rm -f -- $tmp'' EXIT; printf %s ''{0}'' | base64 -d > $tmp || exit 1; bash $tmp --port {1} --from-windows || exit $?; rm -f -- $tmp; trap - EXIT; printf ''\nVPS_BROWSER_READY\n''; exec sleep infinity' -f $payload, $RemotePort
}

do {
    if ($Install -and -not $setupComplete) {
        $previousEncoding = [Console]::OutputEncoding
        try {
            [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
            & $ssh.Source '-tt' @sshArguments $bootstrap | ForEach-Object {
                if ($_.Trim() -eq 'VPS_BROWSER_READY') {
                    $setupComplete = $true
                    Write-Host "Firefox готов. Адрес $localUrl" -ForegroundColor Green
                    Write-Host 'В удалённом Firefox открой api.ipify.org для проверки IP, затем claude.ai.'
                    try {
                        Start-Process $localUrl -ErrorAction Stop
                    } catch {
                        Write-Host "Открой $localUrl в браузере на компьютере."
                    }
                } else {
                    Write-Host $_
                }
            }
        } finally {
            [Console]::OutputEncoding = $previousEncoding
        }
    } else {
        & $ssh.Source '-N' '-T' @sshArguments
    }
    $exitCode = $LASTEXITCODE
    if (-not $Reconnect -or $exitCode -eq 0) {
        exit $exitCode
    }

    Write-Host 'Туннель закрыт. Повтор через 5 секунд.' -ForegroundColor Yellow
    Start-Sleep -Seconds 5
} while ($true)
