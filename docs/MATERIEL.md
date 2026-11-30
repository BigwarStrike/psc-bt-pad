# Matériel et branchement

## Liste

| Élément | Remarques |
| --- | --- |
| PlayStation Classic | Avec une clé USB AutoBleem fonctionnelle (nommée `SONY`). |
| Carte ESP32 | ESP32 « classique » (Bluetooth classique nécessaire). Puce USB CP2102 recommandée ; CH340/CH9102 possibles mais moins fiables à 921600 bauds. |
| Câble OTG alimenté | Câble en Y avec entrée d'alimentation, pour le port arrière de la console. |
| Câble USB de données | Pour programmer l'ESP32 depuis le PC. Un câble « charge seule » ne fonctionne pas. |
| Manette Bluetooth | Testé avec une manette Xbox Series X. |

## Branchement sur la console

```
Port avant 1  : libre (ou manette d'origine)
Port avant 2  : clé USB AutoBleem
Port arrière  : câble OTG alimenté ──▶ ESP32
                         └── alimentation 5 V
```

## Ordre d'allumage conseillé

1. Brancher la clé et l'ESP32.
2. Allumer la manette (elle se reconnecte à l'ESP32 déjà appairé).
3. Allumer la console.

## Programmation de l'ESP32

L'installateur s'en charge. Si l'envoi reste bloqué sur `Connecting....`, maintenez le bouton **BOOT** de l'ESP32 pendant la connexion, ou essayez un autre câble.
