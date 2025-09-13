#!/usr/bin/env bash
# oRexer - improved manager for apktool in Termux
set -euo pipefail
# -- Configurable vars
PROJECT_DIR="${HOME}/oRexer"
TOOLS_DIR="$PROJECT_DIR/tools"
LOG_DIR="${HOME}/.orxer/logs"
mkdir -p "$LOG_DIR" "$TOOLS_DIR" "$PROJECT_DIR/decompiled_apks" "$PROJECT_DIR/compiled_apks"
LOGFILE="$LOG_DIR/orxer.log"
# rotate log if > 1MB
if [ -f "$LOGFILE" ] && [ $(stat -c%s "$LOGFILE") -gt $((1024*1024)) ]; then
  mv "$LOGFILE" "$LOGFILE.$(date +%s)"
fi
exec > >(tee -a "$LOGFILE") 2>&1

# language
CONFIG="${HOME}/.orxer_config"
ORXER_LANG="es"
if [ -f "$CONFIG" ]; then
  source "$CONFIG" || true
fi
if [ -n "${ORXER_LANG:-}" ]; then
  LANG_FILE="$PROJECT_DIR/lang/${ORXER_LANG}.sh"
  if [ -f "$LANG_FILE" ]; then
    source "$LANG_FILE"
  else
    echo "[WARN] Archivo de idioma no encontrado: $LANG_FILE"
    source "$PROJECT_DIR/lang/es.sh"
  fi
else
  source "$PROJECT_DIR/lang/es.sh"
fi

# utils
has_cmd(){ command -v "$1" >/dev/null 2>&1; }
detect_arch(){
  case "$(uname -m)" in
    aarch64|arm64) echo "arm64" ;;
    armv7*|armv6*) echo "armv7" ;;
    x86_64) echo "x86_64" ;;
    i686|i386) echo "x86" ;;
    *) echo "unknown" ;;
  esac
}

find_aapt2(){
  # prioritize system aapt2
  if has_cmd aapt2; then
    echo "$(command -v aapt2)"
    return 0
  fi
  # check tools dir
  if [ -x "$TOOLS_DIR/aapt2" ]; then
    echo "$TOOLS_DIR/aapt2"
    return 0
  fi
  # try pkg (termux) install
  if pkg list-installed 2>/dev/null | grep -qi aapt2; then
    if has_cmd aapt2; then echo "$(command -v aapt2)"; return 0; fi
  fi
  # attempt download from community prebuilt - best-effort (users should verify)
  arch=$(detect_arch)
  case "$arch" in
    arm64) try_url="https://raw.githubusercontent.com/rendiix/termux-aapt/main/prebuilt-binary/arm64/aapt2" ;;
    armv7) try_url="https://raw.githubusercontent.com/rendiix/termux-aapt/main/prebuilt-binary/arm/aapt2" ;;
    x86_64) try_url="https://raw.githubusercontent.com/rendiix/termux-aapt/main/prebuilt-binary/x86_64/aapt2" ;;
    x86) try_url="https://raw.githubusercontent.com/rendiix/termux-aapt/main/prebuilt-binary/i686/aapt2" ;;
    *) try_url="";;
  esac
  if [ -n "$try_url" ]; then
    echo "[INFO] Attempting to download aapt2 for arch $arch from community URL..."
    if curl -fsSL -o "$TOOLS_DIR/aapt2" "$try_url"; then
      chmod +x "$TOOLS_DIR/aapt2"
      echo "$TOOLS_DIR/aapt2"
      return 0
    else
      echo "[WARN] No se pudo descargar aapt2 automatico."
    fi
  fi
  return 1
}

apktool_cmd(){
  if has_cmd apktoolx; then echo "apktoolx"; return 0; fi
  if [ -f "$TOOLS_DIR/apktool.jar" ]; then echo "java -jar $TOOLS_DIR/apktool.jar"; return 0; fi
  echo ""
  return 1
}

gen_keystore(){
  KEY="$TOOLS_DIR/orxer.keystore"
  if [ -f "$KEY" ]; then
    echo "$KEY"
    return 0
  fi
  echo "[INFO] Generando keystore de prueba en $KEY ..."
  keytool -genkeypair -alias orxer -keyalg RSA -keysize 2048 -validity 10000 -keystore "$KEY" -storepass android -keypass android -dname "CN=orxer" >/dev/null 2>&1 || true
  echo "$KEY"
}

list_apks(){
  dialog --title "$MSG_SELECT_APK" --backtitle "oRexer" --fselect "$HOME/Download/" 20 70 2>/tmp/orxer_select.txt || true
  cat /tmp/orxer_select.txt || true
}

decompile_single(){
  src="$1"
  base=$(basename "$src" .apk)
  out="$PROJECT_DIR/decompiled_apks/$base"
  rm -rf "$out"
  mkdir -p "$out"
  TOOL=$(apktool_cmd)
  if [ -z "$TOOL" ]; then echo "$MSG_NO_APKTOOL"; return 1; fi
  echo "[INFO] $MSG_DECOMPILING $src -> $out"
  if [ "$TOOL" = "apktoolx" ]; then
    apktoolx d -f -o "$out" "$src"
  else
    $TOOL d -f -o "$out" "$src"
  fi
  echo "[INFO] $MSG_DONE"
}

build_single(){
  proj="$1"
  projdir="$PROJECT_DIR/decompiled_apks/$proj"
  if [ ! -d "$projdir" ]; then echo "[ERR] Proyecto no existe: $projdir"; return 1; fi
  outapk="$PROJECT_DIR/compiled_apks/${proj}_rebuilt.apk"
  TOOL=$(apktool_cmd)
  if [ -z "$TOOL" ]; then echo "$MSG_NO_APKTOOL"; return 1; fi
  AAPT_BIN="$(find_aapt2 || true)"
  if [ -n "$AAPT_BIN" ]; then
    echo "[INFO] aapt2 detected: $AAPT_BIN - using --use-aapt2"
    if [ "$TOOL" = "apktoolx" ]; then
      apktoolx b --use-aapt2 -o "$outapk" "$projdir"
    else
      $TOOL b --use-aapt2 -o "$outapk" "$projdir"
    fi
  else
    echo "[WARN] aapt2 not found - attempting build without it"
    if [ "$TOOL" = "apktoolx" ]; then
      apktoolx b -o "$outapk" "$projdir"
    else
      $TOOL b -o "$outapk" "$projdir"
    fi
  fi
  echo "[INFO] APK built -> $outapk"
  sha256sum "$outapk" | awk '{print $1}' > "${outapk}.sha256"
  echo "[INFO] SHA256 -> ${outapk}.sha256"
  echo "$outapk"
}

sign_apk(){
  apk="$1"
  keystore=$(gen_keystore)
  if has_cmd apksigner; then
    echo "[INFO] Signing with apksigner"
    apksigner sign --ks "$keystore" --ks-pass pass:android --key-pass pass:android --out "${apk%.apk}-signed.apk" "$apk" || echo "[ERR] apksigner failed"
  elif has_cmd jarsigner; then
    echo "[INFO] Signing with jarsigner (fallback)"
    jarsigner -keystore "$keystore" -storepass android -keypass android "$apk" orxer || echo "[ERR] jarsigner failed"
    echo "[INFO] Signed -> $apk"
  else
    echo "[WARN] No signer found. Install apksigner or use jarsigner."
    return 1
  fi
}

batch_decompile(){
  srcdir=$(dialog --title "$MSG_SELECT_DIR" --dselect "$HOME/Download/" 20 70 2>/tmp/orxer_dir.txt || true; cat /tmp/orxer_dir.txt)
  [ -z "$srcdir" ] && return 1
  for f in "$srcdir"/*.apk; do
    [ -f "$f" ] || continue
    decompile_single "$f"
  done
  dialog --msgbox "Batch decompile complete." 8 40
}

batch_build(){
  srcdir=$(dialog --title "$MSG_SELECT_DIR" --dselect "$PROJECT_DIR/decompiled_apks/" 20 70 2>/tmp/orxer_dir.txt || true; cat /tmp/orxer_dir.txt)
  [ -z "$srcdir" ] && return 1
  for d in "$srcdir"/*; do
    [ -d "$d" ] || continue
    proj=$(basename "$d")
    build_single "$proj"
  done
  dialog --msgbox "Batch build complete." 8 40
}

change_language(){
  choice=$(dialog --menu "Select language / Selecciona idioma" 10 40 2 1 "Español" 2 "English" 2>/tmp/orxer_lang.txt || true; cat /tmp/orxer_lang.txt)
  case "$choice" in
    1) ORXER_LANG=es ;;
    2) ORXER_LANG=en ;;
  esac
  echo "ORXER_LANG=$ORXER_LANG" > "$CONFIG"
  dialog --msgbox "Language saved. Restart the tool." 6 40
  exit 0
}

show_logs(){
  if has_cmd dialog; then
    dialog --title "Logs - orxer.log" --textbox "$LOGFILE" 30 100
  else
    less "$LOGFILE" || true
  fi
}

main_menu(){
  while true; do
    choice=$(dialog --backtitle "oRexer" --title "$MSG_WELCOME" --menu "$MSG_SELECT" 15 60 8       1 "$MSG_INIT_WORKSPACE"       2 "$MSG_PREPARE_TOOLS"       3 "$MSG_DECOMP_SINGLE"       4 "$MSG_BUILD_SINGLE"       5 "$MSG_SIGN_APK"       6 "Batch - Decompile"       7 "Batch - Build"       8 "$MSG_CHANGE_LANG"       9 "View logs"       10 "Exit" 2>/tmp/orxer_choice.txt || true
    ans=$(cat /tmp/orxer_choice.txt || echo "")
    case "$ans" in
      1) mkdir -p "$PROJECT_DIR/decompiled_apks" "$PROJECT_DIR/compiled_apks" && dialog --msgbox "Workspace initialized." 6 40 ;;
      2) find_aapt2 >/tmp/orxer_aapt2.txt 2>/dev/null || true ; dialog --msgbox "Prepared tools (check logs)." 6 40 ;;
      3) apk=$(list_apks) ; [ -z "$apk" ] && dialog --msgbox "No APK selected." 6 40 || decompile_single "$apk" ;;
      4) proj=$(dialog --inputbox "Nombre de la carpeta del proyecto en decompiled_apks:" 8 60 2>/tmp/orxer_proj.txt || true; cat /tmp/orxer_proj.txt) ; [ -z "$proj" ] && dialog --msgbox "No project." 6 40 || build_single "$proj" ;;
      5) apk=$(list_apks) ; [ -z "$apk" ] && dialog --msgbox "No APK selected." 6 40 || (build_single "$(basename "$apk" .apk)" && sign_apk "$PROJECT_DIR/compiled_apks/$(basename "$apk" .apk)_rebuilt.apk") ;;
      6) batch_decompile ;;
      7) batch_build ;;
      8) change_language ;;
      9) show_logs ;;
      10) clear; exit 0 ;;
    esac
  done
}

# run
main_menu
