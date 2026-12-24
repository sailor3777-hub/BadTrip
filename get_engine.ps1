# Скачивает движок Godot с официальной страницы в папку engine. Запускается сам из PLAY.bat.
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { } # чтобы русские буквы читались в любом окне
$ProgressPreference = 'SilentlyContinue' # с полоской загрузка в PowerShell 5 идёт во много раз медленнее
$url = 'https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip'
$sha512 = '77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a'
$dir = Join-Path $PSScriptRoot 'engine'
$zip = Join-Path $dir 'godot.zip'
try {
	[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
	New-Item -ItemType Directory -Force $dir | Out-Null
	Write-Host 'Первый запуск: скачиваю движок Godot, 70 МБ. Это нужно один раз...'
	Invoke-WebRequest $url -OutFile $zip -UseBasicParsing
	if ((Get-FileHash $zip -Algorithm SHA512).Hash -ne $sha512) { throw 'Файл скачался с ошибкой, контрольная сумма не совпала.' }
	Write-Host 'Распаковываю...'
	Expand-Archive $zip $dir -Force
	Write-Host 'Готово, запускаю игру.'
} catch {
	Write-Host "Не получилось: $($_.Exception.Message)" -ForegroundColor Red
	Write-Host 'Проверь интернет и запусти PLAY.bat ещё раз.'
	exit 1
} finally {
	if (Test-Path $zip) { Remove-Item $zip -Force }
}
