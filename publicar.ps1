# publicar.ps1 - publica una version nueva del buscador para que la app de tus amigos se actualice sola.
# Uso: doble clic en "Publicar actualizacion.bat" (o: powershell -File publicar.ps1 -Notes "que cambio")
# Pasos: sube el numero de version, firma el indice con tu clave privada, rearma el zip y sube todo a GitHub.
param([string]$Notes, [switch]$NoPush)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $here
$keyFile = Join-Path $env:LOCALAPPDATA 'l4d2-finder\update-key.xml'
if (-not (Test-Path $keyFile)) { throw "No encuentro la clave para firmar ($keyFile). Sin ella tus amigos rechazan las actualizaciones." }
$files = @('finder.ps1', 'ui.ps1', 'vpk.ps1', 'lobbies.ps1')   # los que viajan firmados en la actualización
$zipFiles = $files + 'Queue 4 Dead.bat', 'LICENSE'                   # el .bat solo va en el zip (la app lo crea sola al actualizarse)

# Direccion de GitHub (sale del repositorio)
$remote = (git remote get-url origin 2>$null)
if (-not $remote) { throw 'Este repositorio no tiene GitHub configurado (git remote add origin ...).' }
if ($remote -notmatch 'github\.com[:/]([^/]+)/([^/.]+?)(\.git)?$') { throw "No reconozco la direccion de GitHub: $remote" }
$base = "https://raw.githubusercontent.com/$($Matches[1])/$($Matches[2])/main"

if ($null -eq $Notes -or $PSBoundParameters.Count -eq 0) { $Notes = Read-Host 'Qué cambió en esta versión (una línea, opcional)' }

# 1) Subir la version (y dejar anotada la direccion de GitHub)
$finder = Join-Path $here 'finder.ps1'
$t = [IO.File]::ReadAllText($finder)
if ($t -notmatch '(?m)^\$AppVersion = (\d+)') { throw 'No encuentro $AppVersion en finder.ps1' }
$ver = [int]$Matches[1] + 1
$t = [regex]::Replace($t, '(?m)^\$AppVersion = \d+', "`$AppVersion = $ver")
$t = [regex]::Replace($t, "(?m)^\`$updateBase = '[^']*'", "`$updateBase = '$base'")
[IO.File]::WriteAllText($finder, $t, (New-Object Text.UTF8Encoding($true)))

# 2) Indice con la huella de cada archivo, firmado
$sha = [Security.Cryptography.SHA256]::Create()
$hashes = [ordered]@{}
foreach ($f in $files) { $hashes[$f] = -join ($sha.ComputeHash([IO.File]::ReadAllBytes((Join-Path $here $f))) | ForEach-Object { $_.ToString('x2') }) }
$man = [ordered]@{ version = $ver; notes = "$Notes"; date = (Get-Date -Format 'yyyy-MM-dd HH:mm'); files = $hashes }
$manBytes = (New-Object Text.UTF8Encoding($false)).GetBytes(($man | ConvertTo-Json -Depth 3))
[IO.File]::WriteAllBytes((Join-Path $here 'update.json'), $manBytes)
$rsa = New-Object Security.Cryptography.RSACryptoServiceProvider
$rsa.FromXmlString([IO.File]::ReadAllText($keyFile))
[IO.File]::WriteAllText((Join-Path $here 'update.sig'), [Convert]::ToBase64String($rsa.SignData($manBytes, 'SHA256')))

# 3) Zip para pasarle a amigos nuevos (sin tu configuracion)
Remove-Item (Join-Path $here 'buscador-para-amigos.zip') -ErrorAction SilentlyContinue   # nombre viejo
Compress-Archive -Path $zipFiles -DestinationPath (Join-Path $here 'queue-4-dead.zip') -Force

# 4) Subir a GitHub
git add -- $zipFiles update.json update.sig .gitignore .gitattributes publicar.ps1 'Publicar actualizacion.bat' .github/FUNDING.yml
git commit -q -m "Version $ver$(if ($Notes) { ": $Notes" })"
if (-not $NoPush) { git push -q origin main; if ($LASTEXITCODE) { throw 'No se pudo subir a GitHub (git push fallo).' } }

# 5) Release de GitHub con el zip nuevo: el link fijo de descarga (releases/latest/download/queue-4-dead.zip)
# siempre baja la ultima version. Queda un solo release a la vista (los anteriores se borran, sus tags quedan)
# y el titulo no lleva numero de version.
if (-not $NoPush) {
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
        Write-Host 'Aviso: no encuentro gh (GitHub CLI), el release de descarga quedo sin actualizar.' -ForegroundColor Yellow
    } else {
        $notes = @'
**Download `queue-4-dead.zip` below**, extract it anywhere and double-click `Queue 4 Dead.bat`. You need Windows 10 or 11, Steam open and Left 4 Dead 2 installed. The app updates itself from then on.

Queue 4 Dead is in Early Access: ready to use, and still improving. Found a bug or missing something? Tell me in [Issues](https://github.com/EzChe1997/l4d2-better-server-browser/issues).

---

**Bajá `queue-4-dead.zip` acá abajo**, descomprimilo donde quieras y hacé doble clic en `Queue 4 Dead.bat`. Necesitás Windows 10 u 11, Steam abierto y Left 4 Dead 2 instalado. Desde ahí la app se actualiza sola.

Queue 4 Dead está en acceso anticipado: ya se puede usar y la sigo mejorando. ¿Encontraste un error o te falta algo? Contámelo en [Issues](https://github.com/EzChe1997/l4d2-better-server-browser/issues).
'@
        $notesFile = Join-Path $env:TEMP 'q4d-release-notes.md'
        [IO.File]::WriteAllText($notesFile, $notes, (New-Object Text.UTF8Encoding($false)))
        $old = @(gh release list --limit 50 --json tagName --jq '.[].tagName' 2>$null)
        gh release create "v$ver" (Join-Path $here 'queue-4-dead.zip') --target main --latest --title 'Queue 4 Dead — Early Access' --notes-file $notesFile
        if ($LASTEXITCODE) {
            Write-Host 'Aviso: no se pudo crear el release de descarga (la actualizacion automatica si quedo publicada).' -ForegroundColor Yellow
        } else {
            foreach ($t in $old) { if ($t -and $t -ne "v$ver") { gh release delete $t --yes 2>$null | Out-Null } }
        }
        Remove-Item $notesFile -ErrorAction SilentlyContinue
    }
}
Write-Host ''
Write-Host "Listo: versión $ver publicada. Tus amigos la reciben la próxima vez que abran la app." -ForegroundColor Green
