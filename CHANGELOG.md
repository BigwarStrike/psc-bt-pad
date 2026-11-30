# Journal des modifications

## v1.0.0

Première version publiée.

- Installateur Windows en un clic : programmation de l'ESP32 (Bluepad32 4.1.0), installation du démon sur la clé AutoBleem, sauvegarde et restauration.
- Démarrage : AutoBleem attend (15 s maximum) que la manette virtuelle « BT Pad ESP32 » existe avant de se lancer.
- Déclaration automatique de la manette dans `gamecontrollerdb.txt` d'AutoBleem, avec les options `-InverserCarreTriangle` et `-CroixEnBoutons`.
- Journal de diagnostic sur la clé (`bt_pad/bt_pad.log`) avec relevé complet à 60 s, et analyse automatique par l'installateur.
