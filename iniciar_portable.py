"""Arranque de la version portable de la aplicacion de vacaciones.

- Atiende solo en este PC (127.0.0.1): nadie de la red puede entrar.
- Crea una clave de sesion propia la primera vez y la reutiliza.
- Hace una copia de seguridad diaria de vacaciones.db en la carpeta ``copias``
  (y en COPIA_EXTRA si esa variable apunta a otra carpeta, p. ej. OneDrive).
- Abre el navegador automaticamente.
"""
import os
import secrets
import socket
import sqlite3
import sys
import threading
import webbrowser
from datetime import date
from pathlib import Path

CARPETA = Path(__file__).resolve().parent
PUERTO = 5050
URL = f"http://127.0.0.1:{PUERTO}/"
BASE_DATOS = CARPETA / "vacaciones.db"
COPIAS_A_GUARDAR = 30


def puerto_ocupado() -> bool:
    """Indica si la aplicacion ya esta abierta (o el puerto lo usa otra)."""
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        return s.connect_ex(("127.0.0.1", PUERTO)) == 0


def clave_sesion() -> str:
    fichero = CARPETA / ".clave_sesion"
    if not fichero.exists():
        fichero.write_text(secrets.token_hex(32), encoding="ascii")
    return fichero.read_text(encoding="ascii").strip()


def copiar_base_datos(destino_dir: Path) -> None:
    """Copia segura (API de copia de SQLite) con una copia por dia."""
    destino_dir.mkdir(parents=True, exist_ok=True)
    destino = destino_dir / f"vacaciones_{date.today().isoformat()}.db"
    origen = sqlite3.connect(BASE_DATOS)
    copia = sqlite3.connect(destino)
    try:
        origen.backup(copia)
    finally:
        copia.close()
        origen.close()
    antiguas = sorted(destino_dir.glob("vacaciones_*.db"))[:-COPIAS_A_GUARDAR]
    for fichero in antiguas:
        fichero.unlink()


def copias_de_seguridad() -> None:
    if not BASE_DATOS.exists():
        return
    # En la carpeta portable las copias van junto al .bat; en el proyecto, dentro.
    raiz = CARPETA.parent if (CARPETA.parent / "python").is_dir() else CARPETA
    destinos = [raiz / "copias"]
    extra = os.environ.get("COPIA_EXTRA", "").strip().strip('"')
    if extra:
        destinos.append(Path(extra))
    for destino in destinos:
        try:
            copiar_base_datos(destino)
        except Exception as error:  # una copia fallida no debe impedir abrir la app
            print(f"Aviso: no se pudo hacer la copia en {destino}: {error}")


def main() -> None:
    if puerto_ocupado():
        print("La aplicacion ya estaba abierta; abriendo el navegador.")
        webbrowser.open(URL)
        return

    os.environ.setdefault("FLASK_SECRET_KEY", clave_sesion())
    copias_de_seguridad()

    sys.path.insert(0, str(CARPETA))
    import app  # noqa: E402  (crea/actualiza la base de datos al importarse)
    from waitress import serve

    print("=" * 60)
    print(" Peticion de vacaciones")
    print(f" Abierta en el navegador: {URL}")
    print(" NO cierres esta ventana mientras uses la aplicacion.")
    print(" Para salir, cierra esta ventana.")
    print("=" * 60)
    threading.Timer(1.5, webbrowser.open, [URL]).start()
    serve(app.app, host="127.0.0.1", port=PUERTO, threads=4)


if __name__ == "__main__":
    main()
