$ErrorActionPreference='Stop'
flutter build windows --release
if ($LASTEXITCODE) {throw "Compilazione fallita"}
$runtime=Get-ChildItem 'C:\Program Files\Microsoft Visual Studio\*\*\VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT' -Directory|Sort-Object FullName -Descending|Select-Object -First 1
if ($runtime) {Copy-Item "$($runtime.FullName)\*.dll" build/windows/x64/runner/Release}
& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" scripts/setup.iss
if ($LASTEXITCODE) {throw "Installazione non generata"}
