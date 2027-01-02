# H4 Miragem Xbox: exporta o jogo Godot (preset "Web Xbox", single-thread)
# pra Xbox/H4MiragemXbox/jogo/ antes do MSBuild empacotar o UWP.
# Chamado pelo target ExportarJogoWeb do csproj. Se o export ja existe
# (workflow novo exportou antes), nao refaz.
$ErrorActionPreference = "Stop"
Write-Host "::warning::build-web inicio (export Web Godot)"
trap { Write-Host "::error::build-web falhou: $($_.Exception.Message)"; exit 1 }
$raiz = Split-Path -Parent $PSScriptRoot
$jogo = Join-Path $PSScriptRoot "H4MiragemXbox\jogo"
if (Test-Path (Join-Path $jogo "index.wasm")) {
    Write-Host "jogo/index.wasm ja existe, export Web pulado."
    exit 0
}
$base = "https://github.com/godotengine/godot/releases/download/4.3-stable"
$tmp = Join-Path $env:TEMP "h4-godot-4.3"
New-Item -ItemType Directory -Force $tmp | Out-Null
if (-not (Test-Path (Join-Path $tmp "godot-editor"))) {
    Invoke-WebRequest "$base/Godot_v4.3-stable_win64.exe.zip" -OutFile (Join-Path $tmp "editor.zip")
    Expand-Archive (Join-Path $tmp "editor.zip") -DestinationPath (Join-Path $tmp "godot-editor") -Force
}
$destino = "$env:APPDATA\Godot\export_templates\4.3.stable"
if (-not (Test-Path (Join-Path $destino "web_nothreads_release.zip"))) {
    Invoke-WebRequest "$base/Godot_v4.3-stable_export_templates.tpz" -OutFile (Join-Path $tmp "templates.zip")
    Expand-Archive (Join-Path $tmp "templates.zip") -DestinationPath (Join-Path $tmp "godot-templates") -Force
    New-Item -ItemType Directory -Force $destino | Out-Null
    Copy-Item (Join-Path $tmp "godot-templates\templates\*") $destino -Recurse -Force
}
$godot = Get-ChildItem (Join-Path $tmp "godot-editor") -Filter "Godot_v4.3-stable_win64_console.exe" | Select-Object -First 1
if (-not $godot) { $godot = Get-ChildItem (Join-Path $tmp "godot-editor") -Filter "Godot_v4.3-stable_win64.exe" | Select-Object -First 1 }
if (-not $godot) { throw "executavel do Godot nao encontrado" }
New-Item -ItemType Directory -Force $jogo | Out-Null
# Importacao inicial dos assets (pode sair != 0 sem ser fatal)
& $godot.FullName --headless --path (Join-Path $raiz "godot") --import 2>&1 | Select-Object -Last 5 | Write-Host
$saida = Join-Path $jogo "index.html"
$logExport = & $godot.FullName --headless --path (Join-Path $raiz "godot") --export-release "Web Xbox" $saida 2>&1
$logExport | Select-Object -Last 30 | Write-Host
if ($LASTEXITCODE -ne 0) {
    $logExport | Select-Object -Last 10 | ForEach-Object { Write-Host "::error::godot export: $_" }
    exit $LASTEXITCODE
}
foreach ($ext in @("index.html", "index.js", "index.wasm", "index.pck")) {
    if (-not (Test-Path (Join-Path $jogo $ext))) { throw "export Web sem $ext" }
}
Write-Host "::warning::build-web export ok"
Get-ChildItem $jogo | Select-Object Name, Length
