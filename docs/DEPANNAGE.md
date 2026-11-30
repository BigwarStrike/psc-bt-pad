# Dépannage

Commencez toujours par :

1. démarrer la console et la laisser **au moins 90 secondes** sur le menu AutoBleem ;
2. remettre la clé sur le PC et relancer `installer_manettes.cmd -SansESP32` : l'étape 1 analyse le journal `bt_pad\bt_pad.log`.

## Lire le journal

| Ligne du journal | Signification |
| --- | --- |
| `ESP32 (CP2102) detecte en USB` | La console voit l'ESP32. |
| `ERREUR: ESP32 non detecte en USB` | Câble OTG non alimenté, mauvais câble ou ESP32 éteint. |
| `uinput: OK` | La manette virtuelle peut être créée. |
| `ERREUR: uinput absent` | Il faut un module `uinput.ko` compilé pour le noyau de la console, à placer dans `modules_psc` à côté de l'installateur. |
| `manette virtuelle creee (uinput)` | Le démon a créé « BT Pad ESP32 ». |
| `premiere trame valide recue` | Les données de l'ESP32 arrivent. |
| `manette virtuelle prete apres N s` | AutoBleem a bien attendu la manette. |
| `releve a 60 s` absent | Console éteinte trop tôt, ou script arrêté. |
| `demon: ABSENT` (relevé 60 s) | Le démon s'est arrêté après le lancement d'AutoBleem. |

## La manette ne répond pas dans AutoBleem

1. **Vérifiez la base de manettes.** `Autobleem\bin\autobleem\gamecontrollerdb.txt` doit contenir une ligne commençant par `0300000009120000adb7000001000000`. Elle disparaît après une mise à jour d'AutoBleem : relancez `installer_manettes.cmd -SansESP32`.
2. **Vérifiez que la manette Xbox est connectée à l'ESP32** (logo fixe) avant d'allumer la console.
3. **Ancienne version d'AutoBleem** sans `gamecontrollerdb.txt` : elle utilise un écran d'assignation au premier démarrage et enregistre le résultat dans `Autobleem\bin\autobleem\gpmapping\`. Supprimez le fichier `.ini` correspondant pour refaire l'assignation. Ce cas n'est pas testé.

## Boutons mal placés

- Carré et Triangle inversés : `installer_manettes.cmd -SansESP32 -InverserCarreTriangle`.
- Croix directionnelle sans effet : `installer_manettes.cmd -SansESP32 -CroixEnBoutons`.

## Problèmes côté PC

| Symptôme | Solution |
| --- | --- |
| Aucun ESP32 détecté | Câble de données, autre port USB, pilote CP210x ou CH340. |
| Bloqué sur `Connecting....` | Maintenir le bouton BOOT de l'ESP32. |
| Aucune trame reçue au test | Débrancher et rebrancher l'ESP32, relancer. |
| Clé introuvable | Indiquer la lettre : `-Drive E:`. |
| Aucun fichier de démarrage AutoBleem trouvé | Envoyer la liste affichée et utiliser `-FichierDemarrage`. |

## Revenir en arrière

```
installer_manettes.cmd -Restaurer
```

Restaure les fichiers de démarrage, `gamecontrollerdb.txt` et le dossier `bt_pad` depuis la dernière sauvegarde (`Documents\Sauvegardes_cle_PSC`).

## Signaler un problème

Ouvrez une issue avec le modèle « Problème », en joignant le `bt_pad.log` complet et la sortie de l'installateur.
