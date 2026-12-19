[CmdletBinding()]
param(
    [string]$Python = "py",
    [string]$Name = "sdks",
    [switch]$Clean
)

$ErrorActionPreference = "Stop"

$Tools = Split-Path -Parent $MyInvocation.MyCommand.Path
$Root = Split-Path -Parent $Tools
Set-Location $Root

function Stop-Build([string]$Message) {
    Write-Host "СБОРКА ОСТАНОВЛЕНА: $Message" -ForegroundColor Red
    exit 1
}

if ($PSVersionTable.PSVersion.Major -lt 5) { Stop-Build "требуется PowerShell 5 или новее" }
if (-not $IsWindows -and $env:OS -ne "Windows_NT") { Stop-Build "сборка exe выполняется на Windows 11" }

$Required = @("app\server.py", "adapters\schema.sql", "ui\index.html", "ui\app.js", "core", "web")
foreach ($item in $Required) {
    if (-not (Test-Path (Join-Path $Root $item))) { Stop-Build "нет обязательного пути: $item" }
}

if ($Clean) {
    foreach ($item in @("var\build", "var\$Name.spec", "dist\$Name.exe")) {
        $target = Join-Path $Root $item
        if (Test-Path $target) { Remove-Item $target -Recurse -Force }
    }
    Write-Host "предыдущие артефакты удалены"
}

$Venv = Join-Path $Root "var\venv-build"
$Vpy = Join-Path $Venv "Scripts\python.exe"

if (-not (Test-Path $Vpy)) {
    New-Item -ItemType Directory -Force -Path (Join-Path $Root "var") | Out-Null
    if ($Python -eq "py") { & py -3.12 -m venv $Venv } else { & $Python -m venv $Venv }
    if ($LASTEXITCODE -ne 0) { Stop-Build "не удалось создать виртуальное окружение" }
}

& $Vpy -m pip install --upgrade pip pyinstaller
if ($LASTEXITCODE -ne 0) { Stop-Build "не удалось установить PyInstaller" }

$UiData = "ui;ui"
$SchemaData = "adapters\schema.sql;adapters"

& $Vpy -m PyInstaller `
    --onefile `
    --name $Name `
    --distpath dist `
    --workpath var\build `
    --specpath var `
    --add-data $UiData `
    --add-data $SchemaData `
    --hidden-import sqlite3 `
    --noconfirm `
    app\server.py

if ($LASTEXITCODE -ne 0) { Stop-Build "PyInstaller завершился с ошибкой" }

$Exe = Join-Path $Root "dist\$Name.exe"
if (-not (Test-Path $Exe)) { Stop-Build "исполняемый файл не появился в dist" }

$Size = [math]::Round((Get-Item $Exe).Length / 1MB, 2)
Write-Host ""
Write-Host "готово: $Exe" -ForegroundColor Green
Write-Host "размер: $Size МБ"
Write-Host "запуск двойным кликом: сервер поднимается только на 127.0.0.1, наружу не публикуется"
Write-Host "данные стенда вымышленные, файл базы хранится рядом с профилем пользователя"