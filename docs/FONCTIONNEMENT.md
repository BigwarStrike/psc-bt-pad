# Fonctionnement technique

## 1. ESP32 (Bluepad32)

L'ESP32 exécute un programme basé sur Bluepad32 4.1.0 (Bluetooth classique et BLE). Il se connecte à la manette et envoie son état en continu sur son port série USB.

- Liaison : 921600 bauds, 8 bits, sans parité, 1 bit d'arrêt.
- Cadence : environ 100 trames par seconde.
- L'image complète (`binaries/bt_pad_esp32_complet.bin`) est écrite à l'adresse `0x0` après un effacement complet de la mémoire flash.

### Format des trames

Chaque trame fait 12 octets, valeurs sur 16 bits en petit-boutiste (little-endian) :

| Octets | Contenu |
| --- | --- |
| 0–1 | En-tête `AA 55` |
| 2–3 | Boutons (champ de bits, voir ci-dessous) |
| 4–5 | Stick gauche, axe X (signé) |
| 6–7 | Stick gauche, axe Y (signé) |
| 8–9 | Gâchette gauche L2 / LT (non signé) |
| 10–11 | Gâchette droite R2 / RT (non signé) |

Bits du champ boutons :

| Bit | Bouton | Bit | Bouton |
| --- | --- | --- | --- |
| 0 | Croix / A | 6 | Select |
| 1 | Rond / B | 7 | Start |
| 2 | Carré / X | 8 | Haut |
| 3 | Triangle / Y | 9 | Bas |
| 4 | L1 / LB | 10 | Gauche |
| 5 | R1 / RB | 11 | Droite |

Les octets 2–3 et 8–11 sont utilisés par le test de l'installateur. Les octets 4–7 sont déduits du format d'affichage du démon (`boutons lx ly l2 r2`) : à confirmer avec les sources.

## 2. Démon console (`bt_pad_daemon`)

Programme Linux ARM 32 bits lié statiquement, copié sur la clé dans `bt_pad/` puis exécuté depuis `/tmp`.

- Il lit l'ESP32 soit par `/dev/ttyUSB*` / `/dev/ttyACM*` si un pilote série est chargé, soit **directement en USB** (puce CP2102, `10c4:ea60`) via `/dev/bus/usb`, ce qui évite d'avoir besoin du pilote `cp210x` absent de la console.
- Il crée une manette virtuelle via `/dev/uinput` et se reconnecte automatiquement en cas de perte de l'ESP32.
- Options : `-d <port>` (port série imposé), `-n` (mode test sans manette virtuelle), `-v` (affiche les trames).

### Manette virtuelle

| Propriété | Valeur |
| --- | --- |
| Nom | `BT Pad ESP32` |
| Bus / vendeur / produit / version | USB `0003` / `1209` / `b7ad` / `0001` |
| Boutons | `BTN_SOUTH`, `BTN_EAST`, `BTN_NORTH`, `BTN_WEST`, `BTN_TL`, `BTN_TR`, `BTN_TL2`, `BTN_TR2`, `BTN_SELECT`, `BTN_START`, `BTN_DPAD_UP/DOWN/LEFT/RIGHT` |
| Axes | `ABS_X`, `ABS_Y`, `ABS_Z`, `ABS_RZ`, `ABS_HAT0X`, `ABS_HAT0Y` |

Ces capacités sont relevées dans `/proc/bus/input/devices` (voir `docs/exemple_bt_pad.log`).

## 3. Lancement au démarrage

L'installateur insère un bloc délimité par `# >>> BT_PAD_DAEMON` et `# <<< BT_PAD_DAEMON <<<` au début de `Autobleem/start.sh` et/ou `Autobleem/rc/boot.sh`. Ce bloc :

1. cherche le dossier `bt_pad` (dans `/media` en priorité) ;
2. charge si possible `usbserial`, `cp210x`, `ch341`, `uinput` (depuis `bt_pad/modules/` ou le système) et crée `/dev/uinput` si nécessaire ;
3. lance le démon en arrière-plan et écrit le journal `bt_pad/bt_pad.log` ;
4. **fait attendre AutoBleem** jusqu'à 15 secondes que la manette virtuelle existe ;
5. ajoute au journal un relevé à 10 s puis à 60 s : sortie du démon, périphériques d'entrée, processus, réglages manettes trouvés.

Relancer l'installateur remplace le bloc existant au lieu d'en ajouter un second.

## 4. Reconnaissance par AutoBleem

Les versions récentes d'AutoBleem utilisent la base de manettes SDL `Autobleem/bin/autobleem/gamecontrollerdb.txt`. Une manette absente de cette base est ignorée, même si le système la voit. L'installateur y ajoute donc la ligne suivante :

```
0300000009120000adb7000001000000,BT Pad ESP32,a:b0,b:b1,x:b3,y:b2,back:b8,start:b9,leftshoulder:b4,rightshoulder:b5,lefttrigger:b6,righttrigger:b7,leftx:a0,lefty:a1,dpup:h0.1,dpdown:h0.4,dpleft:h0.8,dpright:h0.2,platform:Linux,
```

L'identifiant `0300000009120000adb7000001000000` est l'identifiant SDL calculé à partir du bus, du vendeur, du produit et de la version de la manette virtuelle. Si l'un d'eux change dans le démon, il faut recalculer cette ligne.

Variantes produites par les options :

- `-InverserCarreTriangle` : `x:b2,y:b3` ;
- `-CroixEnBoutons` : `dpup:b10,dpdown:b11,dpleft:b12,dpright:b13`.
