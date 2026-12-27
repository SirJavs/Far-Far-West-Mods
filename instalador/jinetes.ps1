# Instala y actualiza el mod Los Cuatro Jinetes para Far Far West.
#
#   -Instalar  prepara el juego, instala el mod y crea el acceso directo del escritorio
#   -Jugar     busca una versión nueva, la instala, avisa y abre el juego
#   -Quitar    retira el mod y desactiva UE4SS
#
# Solo descarga los archivos que aparecen en publicado.json, dentro del repositorio de SirJavs,
# y comprueba la huella de cada uno antes de tocar nada.

param([switch]$Instalar, [switch]$Jugar, [switch]$Quitar)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.IO.Compression.FileSystem

$Origen = 'https://raw.githubusercontent.com/SirJavs/Far-Far-West-Mods'
$AppId = '3124540'
$Titulo = 'Los Cuatro Jinetes'
$Base = Join-Path $env:LOCALAPPDATA 'CuatroJinetes'
$Estado = Join-Path $Base 'instalado.json'
$Registro = Join-Path $Base 'registro.txt'
$Exe = 'FarFarWest-Win64-Shipping'
$Dentro = 'FarFarWest\Binaries\Win64'

# UE4SS con el que se ha probado el mod
$HuellaUE4SS = 'c273e7228687b647226fd63d7ca65888d313ece6be18996ec1320d00a5efe1f8'
$PaginaUE4SS = 'https://www.nexusmods.com/farfarwest/mods/2?tab=files'
$PaginaArreglo = 'https://www.nexusmods.com/farfarwest/mods/133?tab=files'

New-Item -ItemType Directory -Force -Path $Base | Out-Null

# ---------------------------------------------------------------- Utilidades

function Anotar([string]$texto) {
    $linea = '{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $texto
    Add-Content -LiteralPath $Registro -Value $linea -Encoding UTF8
}

function Avisar([string]$texto) {
    $ventana = New-Object System.Windows.Forms.Form
    $ventana.TopMost = $true
    [void][System.Windows.Forms.MessageBox]::Show($ventana, $texto, $Titulo)
    $ventana.Dispose()
}

function Juego-Abierto { return $null -ne (Get-Process -Name $Exe -ErrorAction SilentlyContinue) }

function Leer-Estado {
    if (-not (Test-Path -LiteralPath $Estado)) { return $null }
    try { return [IO.File]::ReadAllText($Estado) | ConvertFrom-Json } catch { return $null }
}

# Carpeta del juego (la que contiene FarFarWest\Binaries\Win64)
function Buscar-Juego {
    $previo = Leer-Estado
    $sitios = @()
    if ($previo -and $previo.juego) { $sitios += $previo.juego }
    $steam = (Get-ItemProperty -Path 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if ($steam) {
        $steam = $steam.Replace('/', '\')
        $sitios += (Join-Path $steam 'steamapps\common\FarFarWest')
        $lista = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $lista) {
            foreach ($m in [regex]::Matches([IO.File]::ReadAllText($lista), '"path"\s+"([^"]+)"')) {
                $sitios += (Join-Path $m.Groups[1].Value.Replace('\\', '\') 'steamapps\common\FarFarWest')
            }
        }
    }
    foreach ($s in $sitios) {
        if (Test-Path -LiteralPath (Join-Path $s "$Dentro\$Exe.exe")) { return $s }
    }
    return $null
}

# ---------------------------------------------------------------- Mod

# Convierte una ruta del repositorio en su sitio en este PC. Rechaza cualquier otra cosa.
function Destino([string]$ruta, [string]$juego) {
    if ($ruta -notmatch '^[A-Za-z0-9_./-]+$' -or $ruta.Contains('..')) { throw "Ruta no permitida: $ruta" }
    if ($ruta -eq 'instalador/jinetes.ps1') { return (Join-Path $Base 'jinetes.ps1') }
    if ($ruta.StartsWith('mods/CuatroJinetes/')) {
        $resto = $ruta.Substring('mods/'.Length).Replace('/', '\')
        return (Join-Path $juego "$Dentro\ue4ss\Mods\$resto")
    }
    throw "Ruta no permitida: $ruta"
}

function Descargar([string]$ruta, [string]$destino) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destino) | Out-Null
    Invoke-WebRequest -Uri "$Origen/$ruta" -OutFile $destino -UseBasicParsing -TimeoutSec 20
}

# Instala la última versión si hace falta. Devuelve la información de la versión nueva, o $null.
function Actualizar([string]$juego) {
    $temporal = Join-Path $Base 'descarga'
    if (Test-Path -LiteralPath $temporal) { Remove-Item -LiteralPath $temporal -Recurse -Force }
    $ficha = Join-Path $temporal 'publicado.json'
    Descargar ('main/publicado.json?t=' + (Get-Date).Ticks) $ficha
    $nuevo = [IO.File]::ReadAllText($ficha) | ConvertFrom-Json
    if ($nuevo.version -notmatch '^\d+\.\d+\.\d+$' -or $nuevo.commit -notmatch '^[0-9a-f]{40}$') { throw 'publicado.json no es válido' }

    $previo = Leer-Estado
    $falta = $false
    foreach ($a in $nuevo.archivos) {
        if (-not (Test-Path -LiteralPath (Destino $a.ruta $juego))) { $falta = $true }
    }
    if ($previo -and $previo.version -eq $nuevo.version -and -not $falta) { return $null }

    # Primero se descarga y se comprueba todo; solo después se copia
    foreach ($a in $nuevo.archivos) {
        $local = Join-Path $temporal $a.ruta.Replace('/', '\')
        Descargar "$($nuevo.commit)/$($a.ruta)" $local
        if ((Get-FileHash -LiteralPath $local -Algorithm SHA256).Hash -ne $a.sha256) { throw "Descarga dañada: $($a.ruta)" }
    }
    $rutas = @()
    foreach ($a in $nuevo.archivos) {
        $final = Destino $a.ruta $juego
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $final) | Out-Null
        Copy-Item -LiteralPath (Join-Path $temporal $a.ruta.Replace('/', '\')) -Destination $final -Force
        $rutas += $a.ruta
    }
    # Archivos del mod que ya no existen en la versión nueva
    if ($previo) {
        foreach ($r in $previo.archivos) {
            if ($rutas -notcontains $r) {
                $viejo = Destino $r $juego
                if (Test-Path -LiteralPath $viejo) { Remove-Item -LiteralPath $viejo -Force }
            }
        }
    }
    $datos = @{ version = $nuevo.version; juego = $juego; archivos = $rutas }
    [IO.File]::WriteAllText($Estado, ($datos | ConvertTo-Json))
    Remove-Item -LiteralPath $temporal -Recurse -Force
    Anotar "Instalada la versión $($nuevo.version)"
    return $nuevo
}

# ---------------------------------------------------------------- UE4SS

# Busca en Descargas, en el escritorio y junto a este instalador un .zip que contenga ese archivo
function Buscar-Zip([string]$contiene, [string]$sin) {
    $carpetas = @($PSScriptRoot, [Environment]::GetFolderPath('Desktop'))
    $descargas = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads')
    if ($descargas) { $carpetas += $descargas.Self.Path }
    foreach ($c in $carpetas) {
        if (-not $c) { continue }
        foreach ($z in (Get-ChildItem -LiteralPath $c -Filter '*.zip' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)) {
            try { $zip = [IO.Compression.ZipFile]::OpenRead($z.FullName) } catch { continue }
            $nombres = @($zip.Entries | ForEach-Object { $_.FullName.Replace('\', '/') })
            $zip.Dispose()
            if (($nombres -contains $contiene) -and (-not $sin -or $nombres -notcontains $sin)) { return $z.FullName }
        }
    }
    return $null
}

function Pedir-Zip([string]$contiene, [string]$sin, [string]$que, [string]$pagina) {
    while ($true) {
        $z = Buscar-Zip $contiene $sin
        if ($z) { Write-Host "  Encontrado: $(Split-Path -Leaf $z)"; return $z }
        Write-Host ''
        Write-Host "  Falta: $que" -ForegroundColor Yellow
        Write-Host "  Se abre su página de Nexus Mods. Descárgalo a mano (necesitas una cuenta gratuita),"
        Write-Host "  déjalo en Descargas sin descomprimir y vuelve aquí."
        Start-Process $pagina
        [void](Read-Host '  Pulsa Intro cuando se haya descargado')
    }
}

# Extrae solo las entradas que cumplan el patrón, siempre dentro de la carpeta indicada
function Extraer([string]$zipRuta, [string]$carpeta, [string]$patron) {
    $raiz = [IO.Path]::GetFullPath($carpeta).TrimEnd('\') + '\'
    $zip = [IO.Compression.ZipFile]::OpenRead($zipRuta)
    try {
        foreach ($e in $zip.Entries) {
            $n = $e.FullName.Replace('\', '/')
            if ($n.EndsWith('/') -or $n -notmatch $patron) { continue }
            $final = [IO.Path]::GetFullPath((Join-Path $raiz $n.Replace('/', '\')))
            if (-not $final.StartsWith($raiz, [StringComparison]::OrdinalIgnoreCase)) { throw "Archivo sospechoso en el zip: $n" }
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $final) | Out-Null
            [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $final, $true)
        }
    } finally { $zip.Dispose() }
}

function Preparar-UE4SS([string]$juego) {
    $win = Join-Path $juego $Dentro
    $dll = Join-Path $win 'ue4ss\UE4SS.dll'
    if ((Test-Path -LiteralPath $dll) -and (Test-Path -LiteralPath (Join-Path $win 'dwmapi.dll'))) {
        Write-Host '  UE4SS ya está instalado.'
    } else {
        $z = Pedir-Zip 'ue4ss/UE4SS.dll' '' 'UE4SS for FarFarWest' $PaginaUE4SS
        Extraer $z $win '^(dwmapi\.dll|ue4ss/.+)$'
        Write-Host '  UE4SS instalado.'
    }
    if ((Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash -ne $HuellaUE4SS) {
        Write-Host '  AVISO: tu versión de UE4SS no es la misma con la que se ha probado el mod.' -ForegroundColor Yellow
    }

    if (Test-Path -LiteralPath (Join-Path $win 'ue4ss\UE4SS_Signatures\StaticConstructObject.lua')) {
        Write-Host '  El arreglo de UE4SS ya está instalado.'
    } else {
        $z = Pedir-Zip 'FarFarWest/Binaries/Win64/ue4ss/UE4SS_Signatures/StaticConstructObject.lua' '' 'UE4SS Fishmas Hotfix' $PaginaArreglo
        Extraer $z $juego '^FarFarWest/Binaries/Win64/ue4ss/UE4SS_Signatures/[A-Za-z_]+\.lua$'
        Write-Host '  Arreglo instalado.'
    }

    # Lo pide el propio arreglo
    $ini = Join-Path $win 'ue4ss\UE4SS-settings.ini'
    $texto = [IO.File]::ReadAllText($ini)
    $cambiado = [regex]::Replace($texto, '(?m)^HookProcessInternal\s*=\s*1', 'HookProcessInternal = 0')
    $cambiado = [regex]::Replace($cambiado, '(?m)^HookProcessLocalScriptFunction\s*=\s*0', 'HookProcessLocalScriptFunction = 1')
    if ($cambiado -ne $texto) { [IO.File]::WriteAllText($ini, $cambiado) }
}

# ---------------------------------------------------------------- Órdenes

function Crear-Acceso([string]$juego) {
    $acceso = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Far Far West con jinetes.lnk'))
    $acceso.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $acceso.Arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $Base 'jinetes.ps1') + '" -Jugar'
    $acceso.WorkingDirectory = $Base
    $acceso.IconLocation = (Join-Path $juego "$Dentro\$Exe.exe") + ',0'
    $acceso.Description = 'Busca actualizaciones del mod y abre Far Far West'
    $acceso.Save()
}

function Orden-Instalar {
    Write-Host ''
    Write-Host '  LOS CUATRO JINETES - instalador' -ForegroundColor Cyan
    Write-Host ''
    if (Juego-Abierto) { throw 'Far Far West está abierto. Ciérralo y vuelve a empezar.' }

    $juego = Buscar-Juego
    while (-not $juego) {
        $r = (Read-Host '  No encuentro el juego. Pega la ruta de su carpeta (Steam > Administrar > Ver archivos locales)').Trim('"', ' ')
        if ($r -and (Test-Path -LiteralPath (Join-Path $r "$Dentro\$Exe.exe"))) { $juego = $r }
    }
    Write-Host "  Juego: $juego"

    $partidas = Join-Path $env:LOCALAPPDATA 'FarFarWest\Saved\SaveGames'
    if (Test-Path -LiteralPath $partidas) {
        $copia = Join-Path $Base ('copia_partidas_{0:yyyy-MM-dd_HHmmss}' -f (Get-Date))
        Copy-Item -LiteralPath $partidas -Destination $copia -Recurse
        Write-Host "  Copia de tus partidas: $copia"
    }

    Preparar-UE4SS $juego
    Write-Host '  Descargando el mod...'
    $nuevo = Actualizar $juego
    if ($nuevo) { Write-Host "  Mod instalado: versión $($nuevo.version)" } else { Write-Host '  El mod ya estaba al día.' }
    Crear-Acceso $juego

    Write-Host ''
    Write-Host '  LISTO' -ForegroundColor Green
    Write-Host '  Abre siempre el juego con "Far Far West con jinetes", en el escritorio:'
    Write-Host '  busca actualizaciones, te avisa si hay una nueva y abre el juego.'
    Write-Host ''
}

function Orden-Jugar {
    if (Juego-Abierto) { Avisar 'Far Far West ya está abierto. Ciérralo para poder actualizar el mod.'; return }
    try {
        $juego = Buscar-Juego
        if (-not $juego) { throw 'No encuentro el juego. Ejecuta Instalar.bat otra vez.' }
        $antes = Leer-Estado
        $nuevo = Actualizar $juego
        if ($nuevo) {
            $texto = "El mod se ha actualizado a la versión $($nuevo.version)"
            if ($antes) { $texto += " (tenías la $($antes.version))" }
            $texto += ".`n`nNovedades:"
            foreach ($n in $nuevo.novedades) { $texto += "`n  - $n" }
            Avisar ($texto + "`n`nPulsa Aceptar para abrir el juego.")
        }
    } catch {
        # Sin conexión o con un fallo, se juega con la versión que haya
        Anotar "ERROR al actualizar: $($_.Exception.Message)"
        Avisar "No he podido buscar actualizaciones del mod:`n$($_.Exception.Message)`n`nSe abre el juego con la versión que tienes."
    }
    Start-Process "steam://rungameid/$AppId"
}

function Orden-Quitar {
    if (Juego-Abierto) { throw 'Far Far West está abierto. Ciérralo y vuelve a empezar.' }
    $juego = Buscar-Juego
    if (-not $juego) { throw 'No encuentro el juego.' }
    $win = Join-Path $juego $Dentro
    $previo = Leer-Estado
    if ($previo) {
        foreach ($r in $previo.archivos) {
            if ($r.StartsWith('mods/')) {
                $f = Destino $r $juego
                if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force }
            }
        }
        Remove-Item -LiteralPath $Estado -Force
    }
    $acceso = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Far Far West con jinetes.lnk'
    if (Test-Path -LiteralPath $acceso) { Remove-Item -LiteralPath $acceso -Force }
    Write-Host '  Mod retirado.'
    # UE4SS puede servir a otros mods: solo se desactiva si la persona quiere
    $dll = Join-Path $win 'dwmapi.dll'
    if ((Test-Path -LiteralPath $dll) -and ((Read-Host '  ¿Desactivar también UE4SS? Dejarían de funcionar otros mods que lo usen (s/n)') -eq 's')) {
        Move-Item -LiteralPath $dll -Destination "$dll.quitado" -Force
        Write-Host '  UE4SS desactivado.'
    }
}

try {
    if ($Instalar) { Orden-Instalar }
    elseif ($Quitar) { Orden-Quitar }
    elseif ($Jugar) { Orden-Jugar }
} catch {
    Anotar "ERROR: $($_.Exception.Message)"
    if ($Jugar) { Avisar $_.Exception.Message } else { Write-Host "  ERROR: $($_.Exception.Message)" -ForegroundColor Red }
}
if ($Instalar -or $Quitar) { [void](Read-Host '  Pulsa Intro para cerrar') }
