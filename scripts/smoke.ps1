$ErrorActionPreference='Stop'
if ($env:GITHUB_ACTIONS -ne 'true'){throw 'Solo runner temporaneo'}
$dir=Join-Path $env:RUNNER_TEMP 'ProvaPercorsi'
$setup=Start-Process -FilePath '.\dist\Percorsi-Windows-Setup.exe' -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /DIR=`"$dir`"" -WindowStyle Hidden -Wait -PassThru
if ($setup.ExitCode -ne 0){throw 'Installer fallito'}
$app=Start-Process -FilePath "$dir\percorsi.exe" -WindowStyle Hidden -PassThru
try {
 Start-Sleep -Seconds 14
 $app.Refresh()
 if ($app.HasExited){throw "Uscita imprevista $($app.ExitCode)"}
 $db=Get-ChildItem -LiteralPath $env:APPDATA -Filter registro.sqlite -Recurse -ErrorAction SilentlyContinue|Select-Object -First 1
 if (!$db -or $db.Length -lt 512){throw 'SQLite non inizializzato'}
 Write-Output 'Avvio confermato, registro SQLite inizializzato'
} finally {
 if(!$app.HasExited){Stop-Process -Id $app.Id}
}
