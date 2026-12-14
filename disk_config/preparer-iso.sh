#!/usr/bin/bash
# Fabrique disk_config/iso.toml à partir de iso.toml.in : met l'écran de choix du disque
# (choix-disque.sh) et l'image à installer. Usage : disk_config/preparer-iso.sh <image>
set -euo pipefail
cd "$(dirname "$0")"
python3 - "$1" <<'PY'
import sys
t = open("iso.toml.in").read()
choix = open("choix-disque.sh").read().rstrip("\n")
if "'''" in choix:
    sys.exit("choix-disque.sh ne doit pas contenir trois apostrophes de suite")
t = t.replace("@CHOIX_DISQUE@", choix).replace("@IMAGE_REF@", sys.argv[1])
open("iso.toml", "w").write(t)
import tomllib; tomllib.loads(t)
print("iso.toml prêt pour", sys.argv[1])
k = open("installateur/gearos.ks.in").read().replace("@CHOIX_DISQUE@", choix).replace("@IMAGE_REF@", sys.argv[1])
open("installateur/gearos.ks", "w").write(k)
print("installateur/gearos.ks prêt")
PY
