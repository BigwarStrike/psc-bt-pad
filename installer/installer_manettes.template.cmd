@echo off
rem ================================================================
rem  installer_manettes.cmd - double-cliquez pour lancer
rem  Version corrigée : AutoBleem attend la manette virtuelle avant
rem  de démarrer + diagnostic des périphériques d'entrée dans le journal
rem  + relevé complet 60 s après le démarrage (démon, manettes, processus)
rem  + déclaration de la manette dans gamecontrollerdb.txt d'AutoBleem
rem  Placez ce fichier (et bt_pad_daemon) dans un dossier, ex. C:\Manettes
rem ================================================================
setlocal
set "SELF=%~f0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText($env:SELF,[Text.Encoding]::UTF8); $m='#=='+'PS==#'; $i=$s.IndexOf($m); & ([ScriptBlock]::Create($s.Substring($i))) %*"
if errorlevel 1 pause
exit /b
#==PS==#
param(
  [string]$Port  = "",
  [string]$Drive = "D:",
  [string]$FichierDemarrage = "",                     # fichier supplémentaire à modifier (optionnel)
  [switch]$SansTest,
  [switch]$SansCle,
  [switch]$SansESP32,
  [switch]$Restaurer,
  [switch]$InverserCarreTriangle,                     # si Carré et Triangle sont inversés dans AutoBleem
  [switch]$CroixEnBoutons,                            # si la croix directionnelle ne répond pas
  [switch]$Force
)
$ErrorActionPreference = "Stop"
$Host.UI.RawUI.WindowTitle = "Installation manettes Bluetooth - PlayStation Classic"

if ($env:SELF) { $Here = Split-Path -Parent $env:SELF }
else { $Here = (Get-Location).Path }

$ModSrc     = Join-Path $Here "modules_psc"
# Fichiers de démarrage AutoBleem possibles : le lancement est ajouté dans TOUS ceux qui existent
$Candidats  = @("Autobleem\start.sh", "Autobleem\rc\boot.sh")
if ($FichierDemarrage -and ($Candidats -notcontains $FichierDemarrage)) { $Candidats += $FichierDemarrage }
function Get-FichiersDemarrage { @($Candidats | Where-Object { Test-Path (Join-Path "$Drive\" $_) }) }
$BtDir      = Join-Path $Drive "bt_pad"
$LogPath    = Join-Path $BtDir "bt_pad.log"
$BackupRoot = Join-Path ([Environment]::GetFolderPath('MyDocuments')) "Sauvegardes_cle_PSC"
$ToolsDir   = Join-Path $env:LOCALAPPDATA "bt_pad_outils"
$EsptoolUrl = "https://github.com/espressif/esptool/releases/download/v4.8.1/esptool-v4.8.1-win64.zip"
$DbRel      = "Autobleem\bin\autobleem\gamecontrollerdb.txt"
$PadGuid    = "0300000009120000adb7000001000000"
$UsbIds     = 'VID_10C4&PID_EA60|VID_1A86&PID_7523|VID_1A86&PID_55D4'   # CP2102, CH340, CH9102

function Step($m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Ok($m)   { Write-Host "    OK : $m" -ForegroundColor Green }
function Warn($m) { Write-Host "    ATTENTION : $m" -ForegroundColor Yellow }
function Fail($m) { Write-Host "    ERREUR : $m" -ForegroundColor Red; Read-Host "Appuyez sur Entrée pour fermer"; exit 1 }
function Get-EspUsb { @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.DeviceID -match $UsbIds }) }
function Assurer-Dossier($chemin, $libelle) {
  if (Test-Path $chemin) { Ok "$libelle présent" }
  else { New-Item -ItemType Directory -Force $chemin | Out-Null; Ok "$libelle créé : $chemin" }
}
function Extraire-Fichier($b64, $sha, $dest, $libelle) {
  $bytes = [Convert]::FromBase64String($b64)
  $h = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($bytes)).Replace("-", "").ToLower()
  if ($h -ne $sha) { Fail "$libelle endommagé (empreinte incorrecte). Retéléchargez l'installateur." }
  [IO.File]::WriteAllBytes($dest, $bytes)
  Ok "$libelle extrait et vérifié ($([math]::Round($bytes.Length/1KB)) Ko)"
}

# ==================================================================
# Fichiers intégrés
# ==================================================================
# Démon PlayStation Classic (Linux ARM 32 bits, statique)
$DaemonSha = "@@DAEMON_SHA@@"
$DaemonB64 = @'
@@DAEMON_B64@@
'@
# Programme ESP32 compilé (Bluepad32 4.1.0, BLE + Bluetooth classique), image complète à écrire en 0x0
$FirmwareSha = "@@FIRMWARE_SHA@@"
$FirmwareB64 = @'
@@FIRMWARE_B64@@
'@

# ------------------------------------------------------------------
# Bloc ajouté au fichier de démarrage (exécuté par la console)
# ------------------------------------------------------------------
$BlocSh = @'
# >>> BT_PAD_DAEMON (ajoute par installer_manettes) >>>
(
  BTDIR=""
  for d in /media "$(dirname "$0")/.." "$(dirname "$0")/../.."; do
    if [ -f "$d/bt_pad/bt_pad_daemon" ]; then BTDIR="$d/bt_pad"; break; fi
  done
  mkdir /tmp/bt_pad.lock 2>/dev/null || exit 0
  if [ -n "$BTDIR" ]; then
    LOG="$BTDIR/bt_pad.log"
    {
      echo "demarrage $(date) noyau $(uname -r)"
      echo "lance par: $0"
      echo "--- pilotes avant chargement ---"
      grep -i usbserial /proc/tty/drivers 2>/dev/null || echo "usbserial absent de /proc/tty/drivers"
      ls /sys/bus/usb-serial/drivers 2>/dev/null
      [ -f /proc/config.gz ] && zcat /proc/config.gz 2>/dev/null | grep -E 'CONFIG_USB_SERIAL(=|_CP210X|_CH341)|CONFIG_INPUT_UINPUT'
    } > "$LOG" 2>&1
    for m in usbserial cp210x ch341 uinput; do
      if [ -f "$BTDIR/modules/$m.ko" ]; then
        insmod "$BTDIR/modules/$m.ko" >> "$LOG" 2>&1 && echo "charge: $m (cle)" >> "$LOG"
      else
        modprobe $m >/dev/null 2>&1 && echo "charge: $m (modprobe)" >> "$LOG"
        f=$(find /lib/modules -name "$m.ko" 2>/dev/null | head -n 1)
        [ -n "$f" ] && insmod "$f" >/dev/null 2>&1 && echo "charge: $m ($f)" >> "$LOG"
      fi
    done
    if [ ! -e /dev/uinput ] && [ -r /sys/class/misc/uinput/dev ]; then
      mknod /dev/uinput c $(cut -d: -f1 /sys/class/misc/uinput/dev) $(cut -d: -f2 /sys/class/misc/uinput/dev) && echo "noeud /dev/uinput cree" >> "$LOG"
    fi
    if [ -e /dev/uinput ]; then echo "uinput: OK" >> "$LOG"
    else echo "ERREUR: uinput absent (manette virtuelle impossible)" >> "$LOG"; fi
    echo "--- pilotes apres chargement ---" >> "$LOG"
    ls /sys/bus/usb-serial/drivers >> "$LOG" 2>&1
    sync
    killall bt_pad_daemon >/dev/null 2>&1
    cp "$BTDIR/bt_pad_daemon" /tmp/bt_pad_daemon && chmod +x /tmp/bt_pad_daemon
    /tmp/bt_pad_daemon > /tmp/bt_pad_run.log 2>&1 &
    DPID=$!
    i=0
    while [ $i -lt 30 ] && ! ls /dev/ttyUSB* >/dev/null 2>&1 && ! grep -qs ea60 /sys/bus/usb/devices/*/idProduct; do sleep 1; i=$((i+1)); done
    if ls /dev/ttyUSB* >/dev/null 2>&1; then ls /dev/ttyUSB* >> "$LOG"
    elif grep -qs ea60 /sys/bus/usb/devices/*/idProduct; then
      echo "ESP32 (CP2102) detecte en USB : acces direct par le demon" >> "$LOG"
      ls /dev/bus/usb/*/* >> "$LOG" 2>&1
    else echo "ERREUR: ESP32 non detecte en USB (cable OTG ou alimentation ?)" >> "$LOG"; fi
    echo "--- messages USB du noyau ---" >> "$LOG"
    dmesg 2>/dev/null | grep -iE 'usb|ttyUSB|cp210|ch341|uinput' | tail -n 20 >> "$LOG"
    sleep 10
    echo "--- sortie du demon ---" >> "$LOG"
    head -n 40 /tmp/bt_pad_run.log >> "$LOG" 2>&1
    echo "--- attente avant lancement AutoBleem ---" >> "$LOG"
    cat /tmp/bt_pad_attente.txt >> "$LOG" 2>/dev/null || echo "attente encore en cours" >> "$LOG"
    echo "--- peripheriques d'entree ---" >> "$LOG"
    cat /proc/bus/input/devices >> "$LOG" 2>&1
    ls -l /dev/input >> "$LOG" 2>&1
    sync
    sleep 50
    {
      echo "--- releve a 60 s ($(date)) ---"
      if kill -0 $DPID 2>/dev/null; then echo "demon: actif (PID $DPID)"; else echo "demon: ABSENT"; fi
      if grep -qs "BT Pad ESP32" /proc/bus/input/devices; then echo "manette virtuelle: presente"; else echo "manette virtuelle: ABSENTE"; fi
      echo "--- derniers messages du demon ---"
      tail -n 15 /tmp/bt_pad_run.log
      echo "--- peripheriques d'entree a 60 s ---"
      cat /proc/bus/input/devices
      echo "--- processus ---"
      ps 2>/dev/null
      ROOT="${BTDIR%/bt_pad}"
      echo "--- dossier Autobleem/bin/autobleem ---"
      ls -la "$ROOT/Autobleem/bin/autobleem"
      echo "--- recherche de reglages manettes ---"
      find "$ROOT/Autobleem" -maxdepth 5 \( -iname "*gpmap*" -o -iname "*pad*.ini" -o -iname "*gamecontroller*" -o -iname "*joy*" \) 2>/dev/null | head -n 30
      echo "--- fin du releve ---"
    } >> "$LOG" 2>&1
    sync
    wait $DPID
    echo "demon arrete (code $?) $(date)" >> "$LOG"; sync
  fi
) &
# Attente (15 s max) que la manette virtuelle existe avant le lancement d'AutoBleem
i=0
while [ $i -lt 15 ] && ! grep -qs "BT Pad ESP32" /proc/bus/input/devices; do sleep 1; i=$((i+1)); done
if grep -qs "BT Pad ESP32" /proc/bus/input/devices; then echo "manette virtuelle prete apres $i s" > /tmp/bt_pad_attente.txt
else echo "ERREUR: manette virtuelle absente apres $i s (AutoBleem lance quand meme)" > /tmp/bt_pad_attente.txt; fi
# <<< BT_PAD_DAEMON <<<
'@

# ------------------------------------------------------------------
# Mode restauration
# ------------------------------------------------------------------
if ($Restaurer) {
  Step "Restauration de la clé $Drive"
  $last = Get-ChildItem $BackupRoot -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
  if (-not $last) { Fail "Aucune sauvegarde trouvée dans $BackupRoot" }
  $liste = Join-Path $last.FullName "fichiers.txt"
  if (Test-Path $liste) {
    foreach ($rel in Get-Content $liste) {
      Copy-Item (Join-Path (Join-Path $last.FullName "fichiers") $rel) (Join-Path "$Drive\" $rel) -Force
      Ok "Restauré : $rel"
    }
  } elseif (Test-Path (Join-Path $last.FullName "demarrage.sh")) {
    $cible = Get-Content (Join-Path $last.FullName "chemin.txt") -ErrorAction SilentlyContinue
    if ($cible) { Copy-Item (Join-Path $last.FullName "demarrage.sh") $cible -Force; Ok "Restauré : $cible" }
  }
  if (Test-Path $BtDir) { Remove-Item $BtDir -Recurse -Force }
  $bkBt = Join-Path $last.FullName "bt_pad"
  if (Test-Path $bkBt) { Copy-Item $bkBt $BtDir -Recurse }
  Ok "Clé restaurée depuis $($last.FullName)"
  Read-Host "Appuyez sur Entrée pour fermer"; exit 0
}

# ------------------------------------------------------------------
# 0. Dossiers de travail sur le PC
# ------------------------------------------------------------------
Step "0/8 Dossiers de travail"
Assurer-Dossier $ModSrc     "Dossier modules_psc (pilotes console optionnels)"
Assurer-Dossier $BackupRoot "Dossier des sauvegardes"
Assurer-Dossier $ToolsDir   "Dossier des outils"

# ------------------------------------------------------------------
# 1. Vérification de la clé + analyse du dernier démarrage
# ------------------------------------------------------------------
Step "1/8 Vérification de la clé AutoBleem ($Drive)"
$cleOk = Test-Path "$Drive\"
$NoyauPSC = $null
if (-not $cleOk) {
  Warn "Lecteur $Drive absent : étapes sur la clé ignorées."
} else {
  if (Test-Path (Join-Path "$Drive\" "Autobleem")) { Ok "Dossier Autobleem présent" }
  else { Warn "Dossier Autobleem absent : AutoBleem n'est pas installé sur cette clé (à installer d'abord)." }
  foreach ($d in "Games", "System") { Assurer-Dossier (Join-Path "$Drive\" $d) "Dossier $d" }
  Assurer-Dossier $BtDir "Dossier bt_pad"
  Assurer-Dossier (Join-Path $BtDir "modules") "Dossier bt_pad\modules"
  $fd = Get-FichiersDemarrage
  foreach ($c in $Candidats) {
    if ($fd -contains $c) { Ok "Fichier de démarrage trouvé : $Drive\$c" } else { Write-Host "    (absent : $Drive\$c)" }
  }
  if ($fd.Count -eq 0) {
    Warn "Aucun fichier de démarrage AutoBleem trouvé. Fichiers .sh présents dans Autobleem :"
    Get-ChildItem (Join-Path "$Drive\" "Autobleem") -Recurse -Depth 2 -Filter *.sh -ErrorAction SilentlyContinue |
      ForEach-Object { Write-Host "       - $($_.FullName)" }
    Warn "Envoyez cette liste : le bon fichier pourra être indiqué avec -FichierDemarrage."
  }

  if (Test-Path $LogPath) {
    Write-Host "    Analyse du dernier démarrage de la console :"
    $log = Get-Content $LogPath
    $mm = $log | Select-String 'noyau (\S+)' | Select-Object -First 1
    if ($mm) { $NoyauPSC = $mm.Matches[0].Groups[1].Value; Ok "Noyau de la console : $NoyauPSC" }
    $lp = $log | Select-String '^lance par: (.+)' | Select-Object -First 1
    if ($lp) { Ok "Lancement fait par : $($lp.Matches[0].Groups[1].Value)" }
    $log | Select-String '^charge:' | ForEach-Object { Ok "Pilote $($_.Line)" }
    if ($log -match '/dev/ttyUSB\d') { Ok "La console a détecté l'ESP32 (port série /dev/ttyUSB)." }
    elseif ($log -match 'CP2102\) detecte en USB') { Ok "La console a détecté l'ESP32 (accès USB direct, sans pilote)." }
    elseif ($log -match 'ERREUR: ESP32 non detecte') { Warn "La console ne voit pas l'ESP32 : vérifiez le câble OTG alimenté." }
    elseif ($log -match 'ERREUR: aucun') { Warn "Ancien journal : relancez la console avec cette nouvelle version." }
    if ($log -match 'connecte : USB direct') { Ok "Le démon s'est connecté directement à la puce CP2102." }
    if ($log -match 'inaccessible') { Warn "CP2102 vu mais inaccessible : voir $LogPath" }
    if ($log -match 'uinput: OK') { Ok "Manette virtuelle possible (uinput présent)." }
    elseif ($log -match 'ERREUR: uinput') { Warn "uinput absent : il faut uinput.ko compilé pour le noyau $NoyauPSC, à placer dans $ModSrc." }
    if ($log -match 'manette virtuelle creee') { Ok "Le démon a créé la manette virtuelle." }
    if ($log -match 'premiere trame valide') { Ok "Le démon a bien reçu les données de l'ESP32." }
    if ($log -match 'demon arrete') { Warn "Le démon s'est arrêté : voir $LogPath" }
    $at = $log | Select-String 'manette virtuelle prete apres (\d+) s' | Select-Object -First 1
    if ($at) { Ok "AutoBleem a attendu la manette ($($at.Matches[0].Groups[1].Value) s) avant de démarrer." }
    if ($log -match 'manette virtuelle absente apres') { Warn "La manette virtuelle n'est pas apparue à temps : AutoBleem a démarré sans elle." }
    $idx = -1
    for ($k = 0; $k -lt $log.Count; $k++) { if ($log[$k] -match 'Name="BT Pad ESP32"') { $idx = $k; break } }
    if ($idx -ge 0) {
      Ok "Manette virtuelle visible par le système. Détails (à envoyer en cas de souci) :"
      for ($k = $idx; $k -lt $log.Count -and $log[$k].Trim() -ne ''; $k++) { Write-Host "       $($log[$k])" }
      $h = ($log[$idx..([Math]::Min($idx + 8, $log.Count - 1))] | Where-Object { $_ -match '^H: Handlers=' } | Select-Object -First 1)
      if ($h -and $h -notmatch 'event\d') { Warn "Aucun nœud /dev/input/eventX pour la manette : SDL ne pourra pas la voir." }
    } elseif ($log -match "peripheriques d'entree") {
      Warn "La manette virtuelle n'apparaît pas dans /proc/bus/input/devices."
    }
    if ($log -match 'releve a 60 s') {
      Write-Host "    Relevé 60 s après le démarrage (AutoBleem lancé) :"
      if ($log -match '^demon: actif') { Ok "Le démon tournait toujours." }
      elseif ($log -match '^demon: ABSENT') { Warn "Le démon s'était arrêté : AutoBleem l'a probablement coupé." }
      if ($log -match '^manette virtuelle: presente') { Ok "La manette virtuelle était toujours présente." }
      elseif ($log -match '^manette virtuelle: ABSENTE') { Warn "La manette virtuelle avait disparu." }
      if ($log -match 'Vendor=054c Product=0cda') { Ok "Une manette PS Classic d'origine a été relevée : son identité exacte est dans le journal." }
      $i0 = [Array]::IndexOf($log, '--- recherche de reglages manettes ---')
      if ($i0 -ge 0) {
        $trouve = @(); for ($k = $i0 + 1; $k -lt $log.Count -and $log[$k] -notmatch '^--- fin'; $k++) { $trouve += $log[$k] }
        if ($trouve.Count -gt 0) { Ok "Réglages manettes trouvés sur la clé :"; $trouve | ForEach-Object { Write-Host "       $_" } }
        else { Write-Host "    Aucun dossier ou fichier de réglage manette trouvé dans Autobleem." }
      }
    } elseif ($log -match "peripheriques d'entree") {
      Warn "Relevé à 60 s absent : la console a été éteinte trop tôt, ou AutoBleem a arrêté le script de diagnostic."
    }
  } else {
    Write-Host "    (Pas encore de journal : la console n'a pas encore démarré avec l'installation.)"
  }
}

# ------------------------------------------------------------------
# 2. Sauvegarde + installation sur la clé
# ------------------------------------------------------------------
Step "2/8 Installation sur la clé"
if ($SansCle) {
  Warn "Ignoré (-SansCle)."
} elseif (-not $cleOk) {
  Warn "Clé absente : ignoré."
} elseif ((Get-FichiersDemarrage).Count -eq 0) {
  Warn "Aucun fichier de démarrage AutoBleem trouvé : installation sur la clé impossible (voir étape 1)."
} else {
  $fd = Get-FichiersDemarrage
  $bk = Join-Path $BackupRoot (Get-Date -Format "yyyyMMdd_HHmmss")
  New-Item -ItemType Directory -Force $bk | Out-Null
  $aSauver = @($fd)
  if (Test-Path (Join-Path "$Drive\" $DbRel)) { $aSauver += $DbRel }
  foreach ($rel in $aSauver) {
    $dst = Join-Path (Join-Path $bk "fichiers") $rel
    New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
    Copy-Item (Join-Path "$Drive\" $rel) $dst
  }
  Set-Content (Join-Path $bk "fichiers.txt") $aSauver
  if (Test-Path $BtDir) { Copy-Item $BtDir (Join-Path $bk "bt_pad") -Recurse }
  Ok "Sauvegarde : $bk"

  Extraire-Fichier $DaemonB64 $DaemonSha (Join-Path $BtDir "bt_pad_daemon") "Démon bt_pad_daemon (copié sur la clé)"

  $kos = @(Get-ChildItem $ModSrc -Filter *.ko -ErrorAction SilentlyContinue)
  if ($kos.Count -eq 0) {
    Write-Host "    Aucun pilote dans modules_psc : la console utilisera ses propres pilotes."
  }
  foreach ($ko in $kos) {
    if ($ko.BaseName -notin @("usbserial", "cp210x", "ch341", "uinput")) { Warn "Ignoré (nom inattendu) : $($ko.Name)"; continue }
    $txt = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($ko.FullName))
    $vm  = [regex]::Match($txt, 'vermagic=([^\x00]+)').Groups[1].Value
    if ($NoyauPSC -and $vm -and -not $vm.StartsWith($NoyauPSC)) {
      Warn "$($ko.Name) est compilé pour '$vm' mais la console utilise '$NoyauPSC' : il sera refusé."
    }
    Copy-Item $ko.FullName (Join-Path $BtDir "modules") -Force
    Ok "Pilote copié sur la clé : $($ko.Name) ($vm)"
  }

  foreach ($rel in $fd) {
    $chemin = Join-Path "$Drive\" $rel
    $txt  = [IO.File]::ReadAllText($chemin)
    $nl   = if ($txt.Contains("`r`n")) { "`r`n" } else { "`n" }
    $sans = [regex]::Replace($txt, '(?s)# >>> BT_PAD_DAEMON.*?# <<< BT_PAD_DAEMON <<<\r?\n?', '')
    if ($sans -match 'bt_pad_daemon' -and -not $Force) {
      Warn "$rel lance déjà bt_pad_daemon : rien n'est ajouté (-Force pour forcer)."
      continue
    }
    $bloc = (($BlocSh -replace "`r`n", "`n") -replace "`n", $nl) + $nl
    if ($sans.StartsWith("#!")) {
      if ($sans.IndexOf("`n") -lt 0) { $sans += $nl }
      $i = $sans.IndexOf("`n")
      $new = $sans.Substring(0, $i + 1) + $bloc + $sans.Substring($i + 1)
    } else {
      $new = $bloc + $sans
    }
    [IO.File]::WriteAllText($chemin, $new, (New-Object Text.UTF8Encoding $false))
    $verif = [IO.File]::ReadAllText($chemin)
    if ($verif.Contains("# >>> BT_PAD_DAEMON")) { Ok "Lancement automatique ajouté et vérifié dans $rel" }
    else { Warn "Écriture non confirmée dans $rel (clé protégée en écriture ?)" }
  }

  # Déclaration de la manette virtuelle dans la base de manettes d'AutoBleem (SDL)
  $db = Join-Path "$Drive\" $DbRel
  if (-not (Test-Path $db)) {
    Warn "$DbRel absent : cette version d'AutoBleem gère peut-être les manettes autrement."
  } else {
    $faces = if ($InverserCarreTriangle) { "x:b2,y:b3" } else { "x:b3,y:b2" }
    $croix = if ($CroixEnBoutons) { "dpup:b10,dpdown:b11,dpleft:b12,dpright:b13" } else { "dpup:h0.1,dpdown:h0.4,dpleft:h0.8,dpright:h0.2" }
    $ligne = "$PadGuid,BT Pad ESP32,a:b0,b:b1,$faces,back:b8,start:b9,leftshoulder:b4,rightshoulder:b5,lefttrigger:b6,righttrigger:b7,leftx:a0,lefty:a1,$croix,platform:Linux,"
    $txt = [IO.File]::ReadAllText($db)
    $nl  = if ($txt.Contains("`r`n")) { "`r`n" } else { "`n" }
    $lignes = @($txt -split "\r?\n" | Where-Object { -not $_.StartsWith($PadGuid) })
    while ($lignes.Count -gt 0 -and $lignes[-1] -eq "") { $lignes = @($lignes | Select-Object -SkipLast 1) }
    $lignes += $ligne
    [IO.File]::WriteAllText($db, (($lignes -join $nl) + $nl), (New-Object Text.UTF8Encoding $false))
    if ([IO.File]::ReadAllText($db).Contains($ligne)) {
      Ok "Manette « BT Pad ESP32 » déclarée dans $DbRel"
      Write-Host "       $ligne"
    } else { Warn "Écriture non confirmée dans $DbRel (clé protégée en écriture ?)" }
  }
}

if ($SansESP32) {
  Warn "Programmation de l'ESP32 ignorée (-SansESP32)."
} else {
  # ----------------------------------------------------------------
  # 3. Pilote USB-série Windows
  # ----------------------------------------------------------------
  Step "3/8 Pilote USB-série Windows"
  $usb = Get-EspUsb
  if ($usb.Count -eq 0) {
    Read-Host "    Aucun ESP32 détecté en USB. Branchez-le (câble de DONNÉES) puis appuyez sur Entrée"
    $usb = Get-EspUsb
  }
  if ($usb.Count -eq 0) {
    Warn "Toujours rien : puce USB inconnue ou câble de charge uniquement."
  } else {
    foreach ($dev in $usb) {
      if ($dev.ConfigManagerErrorCode -eq 0 -and $dev.Name -match '\(COM\d+\)') { Ok "Pilote déjà actif : $($dev.Name)"; continue }
      Warn "Pilote manquant pour : $($dev.Name)"
      if ($dev.DeviceID -match 'VID_10C4') {
        try {
          Write-Host "    Téléchargement du pilote CP210x (Silicon Labs)..."
          $zip = Join-Path $env:TEMP "cp210x_drv.zip"; $dir = Join-Path $env:TEMP "cp210x_drv"
          [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
          Invoke-WebRequest "https://www.silabs.com/documents/public/software/CP210x_Universal_Windows_Driver.zip" -OutFile $zip -UseBasicParsing -UserAgent "Mozilla/5.0"
          Expand-Archive $zip $dir -Force
          $inf = Get-ChildItem $dir -Recurse -Filter *.inf | Select-Object -First 1
          Write-Host "    Installation (acceptez la demande administrateur)..."
          Start-Process pnputil.exe -ArgumentList "/add-driver `"$($inf.FullName)`" /install" -Verb RunAs -Wait
          Ok "Pilote CP210x installé"
        } catch {
          Warn "Téléchargement impossible : la page officielle va s'ouvrir, installez le pilote."
          Start-Process "https://www.silabs.com/developers/usb-to-uart-bridge-vcp-drivers"
          Read-Host "    Entrée quand c'est fait"
        }
      } else {
        Warn "Puce CH340 : la page officielle WCH va s'ouvrir. Téléchargez et lancez CH341SER.EXE, cliquez INSTALL."
        Start-Process "https://www.wch-ic.com/downloads/CH341SER_EXE.html"
        Read-Host "    Entrée quand c'est fait"
      }
    }
    Start-Sleep -Seconds 3
  }

  # ----------------------------------------------------------------
  # 4. Port COM
  # ----------------------------------------------------------------
  Step "4/8 Détection du port COM"
  $ports = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.Name -match '\(COM\d+\)' })
  if (-not $Port) {
    $esp = @(Get-EspUsb | Where-Object { $_.Name -match '\(COM\d+\)' })
    if ($esp.Count -eq 0) { $esp = @($ports | Where-Object { $_.Name -match 'CP210|CH340|CH910|USB-SERIAL|USB Serial|UART' }) }
    if ($esp.Count -eq 1) {
      $Port = [regex]::Match($esp[0].Name, 'COM\d+').Value
    } else {
      if ($ports.Count -eq 0) { Fail "Aucun port COM : le pilote Windows n'est pas actif. Débranchez/rebranchez l'ESP32 et relancez." }
      $ports | ForEach-Object { Write-Host "     - $($_.Name)" }
      $Port = Read-Host "    Tapez le port de l'ESP32 (ex : COM5)"
    }
  }
  if ($Port -notmatch '^COM\d+$') { Fail "Port invalide : '$Port'" }
  $nomPort = ($ports | Where-Object { $_.Name -match "\($Port\)" } | Select-Object -First 1).Name
  Ok "$Port $nomPort"
  if ($nomPort -match 'CH340|CH341|CH910') {
    Warn "Puce CH340 : le noyau 4.4 de la console peut mal gérer 921600 bauds. Une carte avec puce CP2102 est plus sûre."
  }

  # ----------------------------------------------------------------
  # 5. Outil d'envoi esptool (officiel Espressif)
  # ----------------------------------------------------------------
  Step "5/8 Outil d'envoi esptool"
  $esptool = Get-ChildItem $ToolsDir -Recurse -Filter "esptool.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $esptool) {
    Write-Host "    Téléchargement d'esptool (environ 30 Mo)..."
    $zip = Join-Path $env:TEMP "esptool.zip"
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest $EsptoolUrl -OutFile $zip -UseBasicParsing
    Expand-Archive $zip -DestinationPath $ToolsDir -Force
    Remove-Item $zip
    $esptool = Get-ChildItem $ToolsDir -Recurse -Filter "esptool.exe" | Select-Object -First 1
  }
  if (-not $esptool) { Fail "esptool.exe introuvable après téléchargement." }
  Ok $esptool.FullName

  # ----------------------------------------------------------------
  # 6. Envoi du programme sur l'ESP32
  # ----------------------------------------------------------------
  Step "6/8 Envoi du programme sur l'ESP32 ($Port)"
  $fw = Join-Path $ToolsDir "bt_pad_esp32_complet.bin"
  Extraire-Fichier $FirmwareB64 $FirmwareSha $fw "Programme ESP32"
  Write-Host "    Si 'Connecting....' bloque : maintenez le bouton BOOT de l'ESP32." -ForegroundColor Yellow
  Write-Host "    Effacement complet de l'ESP32 (supprime l'ancien programme et les anciens appairages)..."
  & $esptool.FullName --chip esp32 --port $Port --baud 460800 --before default_reset --after no_reset erase_flash
  if ($LASTEXITCODE -ne 0) {
    & $esptool.FullName --chip esp32 --port $Port --baud 115200 --before default_reset --after no_reset erase_flash
    if ($LASTEXITCODE -ne 0) { Fail "Effacement impossible. Maintenez BOOT pendant 'Connecting....', ou essayez un autre câble." }
  }
  Ok "ESP32 entièrement effacé"
  & $esptool.FullName --chip esp32 --port $Port --baud 460800 --before default_reset --after hard_reset write_flash -z 0x0 $fw
  if ($LASTEXITCODE -ne 0) {
    Warn "Premier essai échoué, nouvel essai à vitesse réduite..."
    & $esptool.FullName --chip esp32 --port $Port --baud 115200 --before default_reset --after hard_reset write_flash -z 0x0 $fw
    if ($LASTEXITCODE -ne 0) { Fail "Envoi impossible. Maintenez BOOT pendant 'Connecting....', ou essayez un autre câble." }
  }
  Ok "Programme envoyé. La LED de l'ESP32 doit clignoter lentement."

  # ----------------------------------------------------------------
  # 7. Test des trames
  # ----------------------------------------------------------------
  function Read-Frames($sp, $buf) {
    $n = $sp.BytesToRead
    if ($n -gt 0) { $tmp = New-Object byte[] $n; [void]$sp.Read($tmp, 0, $n); $buf.AddRange($tmp) }
    $out = New-Object System.Collections.Generic.List[object]
    while ($buf.Count -ge 12) {
      if ($buf[0] -ne 0xAA -or $buf[1] -ne 0x55) { $buf.RemoveAt(0); continue }
      $out.Add($buf.GetRange(0, 12).ToArray()); $buf.RemoveRange(0, 12)
    }
    return ,$out
  }

  Step "7/8 Test des trames"
  if ($SansTest) {
    Warn "Test ignoré (-SansTest)."
  } elseif (-not ('System.IO.Ports.SerialPort' -as [type])) {
    Warn "Test impossible ici (System.IO.Ports indisponible)."
  } else {
    Start-Sleep -Seconds 2
    $sp = New-Object System.IO.Ports.SerialPort $Port, 921600, 'None', 8, 'One'
    $sp.DtrEnable = $false; $sp.RtsEnable = $false
    try {
      $sp.Open(); Start-Sleep -Milliseconds 1500; $sp.DiscardInBuffer()
      $buf = New-Object System.Collections.Generic.List[byte]
      $n = 0; $sw = [Diagnostics.Stopwatch]::StartNew()
      while ($sw.ElapsedMilliseconds -lt 3000) { $n += (Read-Frames $sp $buf).Count; Start-Sleep -Milliseconds 20 }
      $hz = [int]($n / 3)
      if ($hz -ge 50) { Ok "$hz trames/s reçues (attendu : environ 100)" }
      elseif ($hz -gt 0) { Warn "Seulement $hz trames/s." }
      else { Warn "Aucune trame reçue : débranchez/rebranchez l'ESP32 puis relancez." }

      if ($hz -gt 0) {
        $noms = 'Croix/A','Rond/B','Carre/X','Triangle/Y','L1/LB','R1/RB','SELECT','START','HAUT','BAS','GAUCHE','DROITE'
        Write-Host "    Appairez une manette puis appuyez sur un bouton (2 min max, Échap pour passer) :"
        Write-Host "      PS4  : maintenir SHARE + PS jusqu'au double flash"
        Write-Host "      Xbox : maintenir le petit bouton d'appairage (logo qui clignote vite)"
        $detecte = $false; $sw.Restart()
        while (-not $detecte -and $sw.Elapsed.TotalSeconds -lt 120) {
          try { if ([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Escape') { break } } catch {}
          foreach ($f in (Read-Frames $sp $buf)) {
            $btn = [BitConverter]::ToUInt16($f, 2)
            $l2  = [BitConverter]::ToUInt16($f, 8); $r2 = [BitConverter]::ToUInt16($f, 10)
            if ($btn -ne 0 -or $l2 -gt 200 -or $r2 -gt 200) {
              $p = @(); for ($i = 0; $i -lt 12; $i++) { if ($btn -band (1 -shl $i)) { $p += $noms[$i] } }
              if ($l2 -gt 200) { $p += "L2" }; if ($r2 -gt 200) { $p += "R2" }
              Ok "Manette fonctionnelle : $($p -join ' ')"
              $detecte = $true; break
            }
          }
          Start-Sleep -Milliseconds 20
        }
        if (-not $detecte) { Warn "Aucun appui détecté (test passé ou délai dépassé)." }
      }
    } finally { if ($sp.IsOpen) { $sp.Close() } }
  }
}

# ------------------------------------------------------------------
# 8. Fin
# ------------------------------------------------------------------
Step "8/8 Fin"
if ($cleOk) {
  $r = Read-Host "Éjecter la clé $Drive maintenant ? (O/N)"
  if ($r -match '^[oOyY]') {
    (New-Object -ComObject Shell.Application).Namespace(17).ParseName($Drive).InvokeVerb("Eject")
    Ok "Clé éjectée : vous pouvez la retirer."
  }
}
Write-Host "`nTerminé. Branchement : clé sur le port avant 2, ESP32 sur le câble OTG ALIMENTÉ au port arrière, puis allumez la console." -ForegroundColor Green
Write-Host "Laissez la console allumée au moins 90 secondes sur le menu AutoBleem avant de l'éteindre (relevé à 60 s)."
Write-Host "Si vous avez une manette PS Classic d'origine, branchez-la au port avant 1 : son identité sera relevée."
Write-Host "Après un premier démarrage de la console, relancez ce fichier : il analysera le journal."
Write-Host "Si Carré et Triangle sont inversés     : installer_manettes.cmd -SansESP32 -InverserCarreTriangle"
Write-Host "Si la croix directionnelle ne répond pas : installer_manettes.cmd -SansESP32 -CroixEnBoutons"
Write-Host "Annuler les changements sur la clé : installer_manettes.cmd -Restaurer"
Read-Host "Appuyez sur Entrée pour fermer"
