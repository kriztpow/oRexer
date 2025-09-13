# oRexer — Apktool-Termux-Auto (Mejorado)

**Descripción corta:** oRexer es una herramienta para Termux que automatiza el flujo de trabajo con Apktool: decompilar, modificar, recompilar y firmar APKs. Esta versión incluye UI con `dialog`, manejo robusto de `aapt2`, logs, soporte multi-idioma (es/en), procesamiento batch y generación de checksums.

---

## Contenido del paquete
- `install.sh` - instalador que prepara Termux, descarga `apktool.jar` y trata de obtener `aapt2` compatible.
- `oRexer.sh` - script principal con UI `dialog` (menú), logging, traducciones y funciones avanzadas.
- `lang/es.sh`, `lang/en.sh` - mensajes en español e inglés.
- `utils/` - utilidades (placeholder).
- `tools/` - lugar donde se descargan `apktool.jar` y `aapt2` (no se suben al repo).
- `logs/` - carpeta para logs (creada en primer arranque).
- `.gitignore`, `LICENSE`, `.gitattributes`, `.github/workflows/ci.yml`

---

## Instalación rápida (Termux)
1. Descomprime el ZIP en `~/oRexer` o similar.
2. Ejecuta:
```bash
cd ~/oRexer
chmod +x install.sh oRexer.sh
bash ./install.sh
```
3. Ejecuta la herramienta:
```bash
./oRexer.sh
```
**Nota:** `dialog` mostrará la UI; si tu Termux no soporta `dialog`, el script caerá a modo texto simple.

---

## Características destacadas
- Detección automática de `aapt2` (PATH, tools/, intentos de descarga).
- UI con `dialog` (menú, forms, listado de archivos).
- Logs en `~/.orxer/logs/orxer.log` con rotación básica.
- Multi-idioma: español (por defecto) e inglés.
- Batch: decompilar/recompilar todas las APKs en una carpeta.
- Firma automática con keystore generado si no existe.
- Genera `.sha256` para los APKs compilados.

---

## Advertencias legales y de uso
oRexer es una herramienta para uso **legal y educativo**. No uses esta herramienta para modificar o distribuir APKs sin permiso del titular de los derechos. El autor no se hace responsable del uso indebido.

---
