"""Publica una version del mod para los que usan el instalador.

    python3 herramientas/publicar.py 1.2.0 "Novedad uno" "Novedad dos"

Hace dos commits: el de la version y el de publicado.json, que apunta al primero.
Despues hay que hacer git push. Sin este paso, los demas no reciben nada.
"""
import hashlib, json, pathlib, re, subprocess, sys

RAIZ = pathlib.Path(__file__).resolve().parent.parent

def git(*a):
    return subprocess.run(["git", *a], cwd=RAIZ, check=True, capture_output=True).stdout

version, novedades = sys.argv[1], sys.argv[2:]
assert re.fullmatch(r"\d+\.\d+\.\d+", version), "La version debe ser como 1.2.0"
assert novedades, "Escribe al menos una novedad"
ficha = RAIZ / "publicado.json"
if ficha.exists():
    previa = json.loads(ficha.read_text("utf-8"))["version"]
    assert tuple(map(int, version.split("."))) > tuple(map(int, previa.split("."))), f"Ya se publico la {previa}"

(RAIZ / "mods/CuatroJinetes/version.txt").write_text(version + "\n", "utf-8")
git("add", "-A")
git("commit", "-m", f"Version {version}")
commit = git("rev-parse", "HEAD").decode().strip()
rutas = git("ls-tree", "-r", "--name-only", commit, "mods/CuatroJinetes").decode().split() + ["instalador/jinetes.ps1"]
archivos = [{"ruta": r, "sha256": hashlib.sha256(git("show", f"{commit}:{r}")).hexdigest()} for r in rutas]
ficha.write_text(json.dumps({"version": version, "commit": commit, "novedades": novedades, "archivos": archivos},
                            ensure_ascii=False, indent=2) + "\n", "utf-8")
git("add", "publicado.json")
git("commit", "-m", f"Publica la version {version}")
print(f"Lista la {version}: {len(archivos)} archivos. Falta git push.")
