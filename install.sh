#!/usr/bin/env bash
# Installer for oRexer - prepares Termux environment, downloads apktool.jar and tries to get aapt2
set -euo pipefail
PROJECT_DIR="${HOME}/oRexer"
TOOLS_DIR="${PROJECT_DIR}/tools"
BIN_DIR="${HOME}/.local/bin"

echo "[oRexer] Instalador - Preparando entorno en $PROJECT_DIR ..."
mkdir -p "$PROJECT_DIR" "$TOOLS_DIR" "$BIN_DIR"

echo "[oRexer] Actualizando paquetes..."
pkg update -y || true
pkg upgrade -y || true

REQ_PKGS=(openjdk-17 wget curl unzip git dialog coreutils)
for p in "${REQ_PKGS[@]}"; do
  if ! command -v "$p" >/dev/null 2>&1; then
    echo "[oRexer] Instalando paquete: $p"
    pkg install -y "$p" || echo "[oRexer] No se pudo instalar $p automáticamente (instala manualmente)"
  fi
done

APKTOOL_JAR_URL="https://github.com/iBotPeaches/Apktool/releases/latest/download/apktool.jar"
if [ ! -f "$TOOLS_DIR/apktool.jar" ]; then
  echo "[oRexer] Descargando apktool.jar ..."
  if ! curl -fsSL -o "$TOOLS_DIR/apktool.jar" "$APKTOOL_JAR_URL"; then
    echo "[oRexer] ERROR: No se pudo descargar apktool.jar. Descárgalo manualmente desde https://github.com/iBotPeaches/Apktool/releases"
  fi
else
  echo "[oRexer] apktool.jar ya presente."
fi

# Create wrapper
WRAP="$BIN_DIR/apktoolx"
cat > "$WRAP" <<'EOF'
#!/usr/bin/env bash
JAVA_BIN=$(command -v java || true)
if [ -z "$JAVA_BIN" ]; then
  echo "java no encontrado. Instala openjdk: pkg install openjdk-17"
  exit 1
fi
PROJECT_DIR="$HOME/oRexer"
TOOLS_DIR="$PROJECT_DIR/tools"
if [ ! -f "$TOOLS_DIR/apktool.jar" ]; then
  echo "apktool.jar no encontrado en $TOOLS_DIR. Ejecuta install.sh."
  exit 1
fi
exec "$JAVA_BIN" -jar "$TOOLS_DIR/apktool.jar" "$@"
EOF
chmod +x "$WRAP"
echo "[oRexer] Wrapper apktoolx creado en $WRAP (añade $BIN_DIR a tu PATH si no está)."

echo "[oRexer] Instalación base lista. Lee README.md para más detalles."
echo "[oRexer] Ejecuta ./oRexer.sh para iniciar la herramienta."
