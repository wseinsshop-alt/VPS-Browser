[CmdletBinding()]
param(
    [string] $Destination,
    [ValidateRange(1, 65535)]
    [int] $SshPort = 22,
    [ValidateRange(1024, 65535)]
    [int] $RemotePort = 15800,
    [ValidateRange(1024, 65535)]
    [int] $LocalPort = $RemotePort,
    [switch] $Reconnect
)

$ErrorActionPreference = 'Continue'
$ssh = Get-Command ssh.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $ssh) {
    throw 'Включи «Клиент OpenSSH» в дополнительных компонентах Windows.'
}

if ([string]::IsNullOrWhiteSpace($Destination)) {
    $Destination = Read-Host 'Введи SSH-адрес в формате пользователь@сервер'
}
if ($Destination -notmatch '^(?:[a-z0-9_.-]+@)?(?:[a-z0-9][a-z0-9_.-]*|[0-9a-f]*:[0-9a-f:.]+)$') {
    throw 'Укажи SSH-адрес в формате пользователь@сервер или имя из конфигурации SSH.'
}

$forward = "127.0.0.1:${LocalPort}:127.0.0.1:${RemotePort}"
$sshArguments = @(
    '-N'
    '-T'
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
Write-Host "Браузер  http://127.0.0.1:$LocalPort"
Write-Host 'Открой этот адрес, когда SSH подключится. Для выхода закрой окно или нажми Ctrl+C.'
if ($Reconnect) {
    Write-Host 'Переподключение включено. SSH использует ключ и ранее проверенный адрес сервера.'
}
Write-Host ''

do {
    & $ssh.Source @sshArguments
    $exitCode = $LASTEXITCODE
    if (-not $Reconnect -or $exitCode -eq 0) {
        exit $exitCode
    }

    Write-Host 'Туннель закрыт. Повтор через 5 секунд.' -ForegroundColor Yellow
    Start-Sleep -Seconds 5
} while ($true)
