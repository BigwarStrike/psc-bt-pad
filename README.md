#  psc-bt-pad  — v0.1-beta Manettes Bluetooth sur PlayStation Classic (AutoBleem)

> **English summary** — Use modern Bluetooth controllers (tested with an Xbox Series X controller) on a PlayStation Classic running AutoBleem. An ESP32 running Bluepad32 receives the controller over Bluetooth and streams its state over USB to a small daemon on the console, which exposes it as a virtual gamepad (`uinput`). A one-click Windows installer flashes the ESP32, sets up the USB drive and registers the gamepad in AutoBleem's controller database.

Ce projet permet d'utiliser une manette Bluetooth récente sur une PlayStation Classic équipée d'AutoBleem, sans modifier la console : tout est installé sur la clé USB AutoBleem et sur un ESP32. L'installation est 100% automatique en connectant sa clef usb et son esp32 sur son PC.

## Fonctionnement

```
Manette Bluetooth ──BT──▶ ESP32 (Bluepad32) ──USB série 921600 bauds──▶ PlayStation Classic
                                                                         │
                                         bt_pad_daemon (lancé au démarrage d'AutoBleem)
                                                                         │
                                         manette virtuelle « BT Pad ESP32 » (uinput)
                                                                         │
                                         AutoBleem (SDL, via gamecontrollerdb.txt)
```

Détails techniques : [docs/FONCTIONNEMENT.md](docs/FONCTIONNEMENT.md).

## Matériel nécessaire

- Une PlayStation Classic avec une clé USB **AutoBleem** déjà fonctionnelle.
- Une carte **ESP32** (ESP32 classique, pas S2/S3/C3 : il faut le Bluetooth classique), idéalement avec une puce USB **CP2102**. Les puces CH340/CH9102 sont prises en charge, mais 921600 bauds est moins fiable avec elles.
- Un **câble OTG alimenté** pour brancher l'ESP32 sur le port arrière de la console.
- Un **câble USB de données** (pas seulement de charge) pour programmer l'ESP32 depuis le PC.
- Un PC sous **Windows 10 ou 11**.

Voir [docs/MATERIEL.md](docs/MATERIEL.md) pour le branchement.

## Installation rapide

1. Téléchargez `installer_manettes.cmd` depuis la page [Releases](../../releases).
2. Branchez la clé AutoBleem sur le PC et l'ESP32 en USB.
3. Double-cliquez sur `installer_manettes.cmd` et suivez les étapes à l'écran. L'installateur :
   - sauvegarde les fichiers modifiés de la clé dans `Documents\Sauvegardes_cle_PSC` ;
   - copie le démon sur la clé et ajoute son lancement au démarrage d'AutoBleem ;
   - déclare la manette virtuelle dans `Autobleem\bin\autobleem\gamecontrollerdb.txt` ;
   - installe si besoin le pilote USB Windows de l'ESP32, télécharge l'outil officiel `esptool` d'Espressif et programme l'ESP32 ;
   - teste la réception des données et vous fait appairer la manette.
4. Branchez la clé sur le port avant 2, l'ESP32 sur le câble OTG alimenté au port arrière, allumez la manette puis la console.

Si la clé n'est pas en `D:`, lancez par exemple `installer_manettes.cmd -Drive E:` depuis une invite de commandes.

### Appairage

- **Xbox** : maintenez le petit bouton d'appairage jusqu'à ce que le logo clignote vite.
- **PS4** : maintenez SHARE + PS jusqu'au double flash.

L'installateur efface complètement l'ESP32 avant de le programmer : les anciens appairages sont perdus.

## Options de l'installateur

| Option | Effet |
| --- | --- |
| `-Drive E:` | Lettre de la clé AutoBleem (`D:` par défaut). |
| `-Port COM5` | Port COM de l'ESP32 (détecté automatiquement sinon). |
| `-SansESP32` | Ne reprogramme pas l'ESP32 (utile pour une simple mise à jour de la clé). |
| `-SansCle` | Ne touche pas à la clé. |
| `-SansTest` | Saute le test des trames. |
| `-InverserCarreTriangle` | Inverse Carré et Triangle dans AutoBleem. |
| `-CroixEnBoutons` | Utilise une autre déclaration de la croix si elle ne répond pas. |
| `-FichierDemarrage <chemin>` | Fichier de démarrage AutoBleem supplémentaire à modifier. |
| `-Force` | Réinstalle le lancement même si un ancien lancement est détecté. |
| `-Restaurer` | Remet la clé dans l'état de la dernière sauvegarde. |

## Vérifier et dépanner

À chaque démarrage, la console écrit un journal dans `bt_pad\bt_pad.log` sur la clé, avec un relevé complet 60 secondes après le démarrage. Laissez la console allumée au moins 90 secondes sur le menu, puis relancez l'installateur sur le PC : il analyse le journal et affiche un diagnostic.

Problèmes fréquents et solutions : [docs/DEPANNAGE.md](docs/DEPANNAGE.md).

Après une mise à jour ou une réinstallation d'AutoBleem, `gamecontrollerdb.txt` est remplacé : relancez `installer_manettes.cmd -SansESP32`.

## Compatibilité

| Élément | Testé |
| --- | --- |
| Console | PlayStation Classic, noyau 4.4.22 |
| Lanceur | AutoBleem (version utilisant `gamecontrollerdb.txt`) |
| Manette | Xbox Series X |
| ESP32 | Carte avec CP2102 |

Les autres manettes prises en charge par Bluepad32 devraient fonctionner, sans garantie. Les versions d'AutoBleem qui utilisent l'ancien dossier `gpmapping` ne sont pas testées.

## Désinstallation

```
installer_manettes.cmd -Restaurer
```

## Structure du dépôt

```
installer/   Modèle de l'installateur (script lisible, sans les binaires)
binaries/    Démon console et programme ESP32 compilés + SHA256SUMS
tools/       build_installer.py : génère dist/installer_manettes.cmd
docs/        Documentation technique, matériel, dépannage, exemple de journal
src/         Emplacement des sources du démon et du programme ESP32
```

## Générer l'installateur

```
python tools/build_installer.py
```

Le fichier `dist/installer_manettes.cmd` est produit à partir du modèle et des binaires, avec vérification des empreintes. Un workflow GitHub Actions publie automatiquement l'installateur dans une Release à chaque tag `v*`.

## Avertissements

- Projet non officiel, sans lien avec Sony, Microsoft ou l'équipe AutoBleem.
- Utilisez un câble OTG **alimenté** : la console ne peut pas alimenter correctement l'ESP32 seule.
- Les modifications de la clé sont sauvegardées, mais faites tout de même une copie complète de votre clé avant installation.
- Utilisation à vos risques et périls.

## Licences et crédits

Le code de ce dépôt est publié sous licence MIT (voir [LICENSE](LICENSE)). Le programme ESP32 intègre des composants tiers sous leurs propres licences, notamment [Bluepad32](https://github.com/ricardoquesada/bluepad32) et BTstack : voir [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Merci à l'équipe AutoBleem, à Ricardo Quesada (Bluepad32) et à BlueKitchen (BTstack).
