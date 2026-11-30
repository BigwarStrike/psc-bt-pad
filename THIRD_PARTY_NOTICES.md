# Composants tiers

Les binaires de `binaries/` (et donc l'installateur généré) contiennent ou utilisent les composants suivants. Chacun reste soumis à sa propre licence.

| Composant | Où | Licence | Remarque |
| --- | --- | --- | --- |
| [Bluepad32](https://github.com/ricardoquesada/bluepad32) 4.1.0 (Ricardo Quesada) | Programme ESP32 | Apache-2.0 | |
| [BTstack](https://github.com/bluekitchen/btstack) (BlueKitchen GmbH) | Programme ESP32, via Bluepad32 | Licence BlueKitchen | Usage non commercial gratuit ; un usage commercial nécessite une licence BlueKitchen. |
| [ESP-IDF](https://github.com/espressif/esp-idf) (Espressif) | Programme ESP32 | Apache-2.0 | |
| [Arduino core for ESP32](https://github.com/espressif/arduino-esp32) | Programme ESP32, via Bluepad32 | LGPL-2.1 | |
| GNU C Library (glibc) | Démon console (lié statiquement) | LGPL-2.1 | Voir l'obligation ci-dessous. |
| [esptool](https://github.com/espressif/esptool) (Espressif) | Téléchargé par l'installateur depuis GitHub | GPL-2.0 | Non redistribué par ce dépôt. |
| Pilotes CP210x (Silicon Labs) / CH340 (WCH) | Téléchargés ou proposés depuis les sites officiels | Licences des fabricants | Non redistribués par ce dépôt. |

## Obligations à respecter avant publication

- **Bibliothèques LGPL liées statiquement** (glibc dans le démon, Arduino core dans le programme ESP32) : la LGPL demande de permettre à l'utilisateur de reconstruire le programme avec une version modifiée de la bibliothèque. La façon la plus simple de s'y conformer est de publier les sources du démon et du programme ESP32 dans `src/`, avec leurs instructions de compilation.
- **BTstack** : conserver la mention de licence BlueKitchen et ne pas utiliser le projet à des fins commerciales sans licence.
- **Identifiant USB de la manette virtuelle** (`1209:b7ad`) : le vendeur `1209` appartient à [pid.codes](https://pid.codes), qui attribue gratuitement des identifiants aux projets open source. Pour une publication, demandez-y un identifiant officiel ou vérifiez que `b7ad` n'est pas déjà attribué.

Ces points relèvent du droit des licences : faites-les valider par une personne compétente avant toute diffusion publique.
