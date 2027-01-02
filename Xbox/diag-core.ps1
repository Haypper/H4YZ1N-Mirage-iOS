$ErrorActionPreference = 'Continue'
$raiz = Split-Path -Parent $PSScriptRoot
Set-Location $raiz
$msbuild = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -requires Microsoft.Component.MSBuild -find MSBuild\**\Bin\MSBuild.exe | Select-Object -First 1
"msbuild=$msbuild" | Set-Content diag-xbox.txt
& $msbuild Xbox/H4MiragemXbox/H4MiragemXbox.csproj /restore /t:Build /p:Configuration=Release /p:Platform=x64 /p:AppxBundle=Never /p:UapAppxPackageBuildMode=SideloadOnly /p:GenerateAppxPackageOnBuild=true /p:PackageCertificatePassword=h4miragem /p:H4DiagInner=1 /v:m > diag-log.txt 2>&1
"exit=$LASTEXITCODE" | Add-Content diag-xbox.txt
Get-Content diag-log.txt -Tail 80 | Add-Content diag-xbox.txt
git config user.email diag@h4.local
git config user.name diag
git add diag-xbox.txt
git commit -m diag-build-log
git push origin HEAD:refs/heads/diag-xbox-log --force
