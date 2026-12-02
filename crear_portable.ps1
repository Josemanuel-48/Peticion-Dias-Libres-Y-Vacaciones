# Genera dist\Vacaciones (carpeta portable) y dist\Vacaciones.zip.
# No necesita instalar nada en el PC de destino ni permisos de administrador.
# Uso:  powershell -ExecutionPolicy Bypass -File .\crear_portable.ps1

$ErrorActionPreference = "Stop"
$PyVersion = "3.14.10"
$PyTag     = "314"

$Raiz    = $PSScriptRoot
$Dist    = Join-Path $Raiz "dist"
$Destino = Join-Path $Dist "Vacaciones"
$PyDir   = Join-Path $Destino "python"
$AppDir  = Join-Path $Destino "app"
$Cache   = Join-Path $Dist "_descargas"

if (Test-Path $Destino) { Remove-Item -Recurse -Force $Destino }
New-Item -ItemType Directory -Force $PyDir, $AppDir, $Cache | Out-Null

# 1) Python portable oficial (embeddable) de python.org
$Zip = Join-Path $Cache "python-$PyVersion-embed-amd64.zip"
if (-not (Test-Path $Zip)) {
    Invoke-WebRequest -UseBasicParsing -OutFile $Zip `
        "https://www.python.org/ftp/python/$PyVersion/python-$PyVersion-embed-amd64.zip"
}
Expand-Archive $Zip -DestinationPath $PyDir

# Rutas que ve el Python portable: su libreria, sus paquetes y la carpeta app.
Set-Content -Encoding ascii (Join-Path $PyDir "python$PyTag._pth") @"
python$PyTag.zip
.
Lib\site-packages
..\app
"@

# 2) Dependencias (Flask + waitress) para Windows 64 bits y esta version de Python
python -m pip install --disable-pip-version-check --quiet `
    --target (Join-Path $PyDir "Lib\site-packages") `
    --platform win_amd64 --python-version $PyTag --implementation cp `
    --only-binary=:all: -r (Join-Path $Raiz "requirements.txt")

# 3) La aplicacion (sin base de datos: el jefe empieza con una vacia)
Copy-Item (Join-Path $Raiz "app.py"), (Join-Path $Raiz "database.py"), `
          (Join-Path $Raiz "iniciar_portable.py") $AppDir
Copy-Item -Recurse (Join-Path $Raiz "templates"), (Join-Path $Raiz "static") $AppDir

# 4) Lanzador y LEEME
Set-Content -Encoding ascii (Join-Path $Destino "Abrir vacaciones.bat") @"
@echo off
title Peticion de vacaciones - NO cierres esta ventana mientras la usas
cd /d "%~dp0"
rem Copia de seguridad adicional (opcional): pon aqui una carpeta tuya, p. ej. de OneDrive.
rem set COPIA_EXTRA=C:\Users\TU_USUARIO\OneDrive\Copias vacaciones
"python\python.exe" "app\iniciar_portable.py"
if errorlevel 1 pause
"@

Set-Content -Encoding utf8 (Join-Path $Destino "LEEME.txt") @"
PETICION DE VACACIONES - version portable
=========================================

Abrir
  Doble clic en "Abrir vacaciones.bat". Se abre el navegador solo
  (direccion: http://127.0.0.1:5050). Se queda una ventana negra abierta:
  no la cierres mientras uses la aplicacion. Para salir, cierrala.

Primer uso
  Entra con tu matricula y tu seccion. Usa siempre las mismas: las
  peticiones se guardan asociadas a ellas.

Donde estan los datos
  app\vacaciones.db  (se crea sola la primera vez).
  Cada dia que se abre se guarda una copia en la carpeta "copias"
  (se conservan las ultimas 30).

Copia fuera del PC (recomendado)
  Edita "Abrir vacaciones.bat" (clic derecho > Editar), quita el "rem" de la
  linea "set COPIA_EXTRA=..." y pon una carpeta de OneDrive o de red tuya.

Seguridad
  La aplicacion solo funciona en este PC: nadie de la red puede entrar.
  No hace falta instalar nada ni permisos de administrador.

Mover a otro PC
  Copia la carpeta completa "Vacaciones" (incluye tus datos).
"@

# 5) Zip para pasarla por correo, USB o carpeta compartida
$ZipFinal = Join-Path $Dist "Vacaciones.zip"
if (Test-Path $ZipFinal) { Remove-Item -Force $ZipFinal }
Compress-Archive -Path $Destino -DestinationPath $ZipFinal
Write-Host "Listo: $Destino"
Write-Host "Zip:   $ZipFinal"
