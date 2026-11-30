#!/usr/bin/env python3
"""Génère dist/installer_manettes.cmd à partir du modèle et des binaires.

Le modèle (installer/installer_manettes.template.cmd) contient quatre marqueurs :
  @@DAEMON_SHA@@ / @@DAEMON_B64@@       -> binaries/bt_pad_daemon
  @@FIRMWARE_SHA@@ / @@FIRMWARE_B64@@   -> binaries/bt_pad_esp32_complet.bin

Les binaires sont intégrés en base64 (lignes de 76 caractères, fins de ligne CRLF)
avec leur empreinte SHA-256, vérifiée par l'installateur avant utilisation.

Usage : python tools/build_installer.py
"""
import base64
import hashlib
import pathlib
import sys

RACINE = pathlib.Path(__file__).resolve().parent.parent
MODELE = RACINE / "installer" / "installer_manettes.template.cmd"
SORTIE = RACINE / "dist" / "installer_manettes.cmd"
BINAIRES = {
    "DAEMON": RACINE / "binaries" / "bt_pad_daemon",
    "FIRMWARE": RACINE / "binaries" / "bt_pad_esp32_complet.bin",
}


def base64_lignes(donnees: bytes) -> str:
    b64 = base64.b64encode(donnees).decode("ascii")
    return "\r\n".join(b64[i:i + 76] for i in range(0, len(b64), 76))


def verifier_sha256sums(empreintes: dict) -> None:
    fichier = RACINE / "binaries" / "SHA256SUMS"
    if not fichier.exists():
        return
    attendues = {}
    for ligne in fichier.read_text(encoding="ascii").splitlines():
        if ligne.strip():
            sha, nom = ligne.split(maxsplit=1)
            attendues[nom.strip().lstrip("*")] = sha
    for cle, chemin in BINAIRES.items():
        attendu = attendues.get(chemin.name)
        if attendu and attendu != empreintes[cle]:
            sys.exit(f"ERREUR : {chemin.name} ne correspond pas à binaries/SHA256SUMS")


def main() -> None:
    texte = MODELE.read_bytes().decode("utf-8")
    empreintes = {}
    for cle, chemin in BINAIRES.items():
        donnees = chemin.read_bytes()
        empreintes[cle] = hashlib.sha256(donnees).hexdigest()
        for marqueur, valeur in ((f"@@{cle}_SHA@@", empreintes[cle]),
                                 (f"@@{cle}_B64@@", base64_lignes(donnees))):
            if texte.count(marqueur) != 1:
                sys.exit(f"ERREUR : marqueur {marqueur} absent ou en double dans le modèle")
            texte = texte.replace(marqueur, valeur)
    verifier_sha256sums(empreintes)
    if "@@" in texte:
        print("ATTENTION : il reste des '@@' dans le fichier généré", file=sys.stderr)
    SORTIE.parent.mkdir(exist_ok=True)
    SORTIE.write_bytes(texte.encode("utf-8"))
    print(f"OK : {SORTIE.relative_to(RACINE)} ({SORTIE.stat().st_size // 1024} Ko)")
    for cle, sha in empreintes.items():
        print(f"  {BINAIRES[cle].name} : {sha}")


if __name__ == "__main__":
    main()
