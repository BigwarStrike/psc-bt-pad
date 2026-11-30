# Sources

Ce dossier doit accueillir les sources des deux programmes compilés de `binaries/` :

```
src/
├── daemon/   Source du démon console bt_pad_daemon (C, Linux ARM 32 bits, statique)
└── esp32/    Source du programme ESP32 (application Bluepad32 4.1.0)
```

**Les sources ne sont pas encore présentes.** Avant une publication publique, ajoutez-les avec leurs instructions de compilation :

- c'est nécessaire pour respecter la LGPL (glibc liée statiquement au démon, Arduino core dans le programme ESP32) — voir `THIRD_PARTY_NOTICES.md` ;
- cela permet aux autres de vérifier, corriger et faire évoluer le projet (par exemple imiter l'identité de la manette PS Classic d'origine).

Après recompilation, remplacez les fichiers de `binaries/`, mettez à jour `binaries/SHA256SUMS`, puis régénérez l'installateur :

```
cd binaries && sha256sum bt_pad_daemon bt_pad_esp32_complet.bin > SHA256SUMS && cd ..
python tools/build_installer.py
```

Si le nom, le vendeur, le produit ou la version de la manette virtuelle change, mettez à jour `$PadGuid` et la ligne de mapping dans le modèle d'installateur (voir `docs/FONCTIONNEMENT.md`).
