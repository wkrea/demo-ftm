#!/usr/bin/env bash
# Instalador parcial para Rational Software Architect (RSA)
# - Asume que el instalador está montado en /home/developer/installer dentro del contenedor.
# - Intenta modos automáticos (tar.gz, zip, .bin/.sh with common silent flags).
set -euo pipefail

INSTALLER_DIR="/home/developer/installer"
LOG="/home/developer/installer/install.log"
TARGET_DIR="/opt/rsa"
USER_HOME="/home/developer"

echo "Inicio de instalación parcial RSA - $(date)" | tee -a "$LOG"

if [ ! -d "$INSTALLER_DIR" ]; then
  echo "ERROR: No existe el directorio de instalador: $INSTALLER_DIR" | tee -a "$LOG"
  exit 2
fi

shopt -s nullglob
cd "$INSTALLER_DIR"

FILES=( * )
if [ ${#FILES[@]} -eq 0 ]; then
  echo "No se encontró ningún archivo en $INSTALLER_DIR. Copia el instalador allí y vuelve a ejecutar este script." | tee -a "$LOG"
  exit 3
fi

log(){ echo "$@" | tee -a "$LOG"; }
try_cmd(){ log "+ $*"; if "$@" >>"$LOG" 2>&1; then return 0; else return 1; fi }

TAR_GZ_FILES=( *.tar.gz *.tgz )
ZIP_FILES=( *.zip )
BIN_FILES=( *.bin *.run *.sh *.bin.run )

if [ ${#TAR_GZ_FILES[@]} -ne 0 ]; then
  for f in "${TAR_GZ_FILES[@]}"; do
    log "Encontrado archivo tar: $f. Intentando descomprimir en $TARGET_DIR..."
    mkdir -p "$TARGET_DIR"
    if try_cmd tar -xzf "$f" -C "$TARGET_DIR"; then
      log "Descompresión completada: $f -> $TARGET_DIR"
      chown -R developer:developer "$TARGET_DIR" || true
      log "Instalación por extracción finalizada. Ejecuta RSA desde $TARGET_DIR (p. ej. $TARGET_DIR/eclipse)."
      exit 0
    else
      log "Fallo al descomprimir $f. Continuando con otros intentos..."
    fi
  done
fi

if [ ${#ZIP_FILES[@]} -ne 0 ]; then
  for f in "${ZIP_FILES[@]}"; do
    log "Encontrado archivo zip: $f. Intentando descomprimir en $TARGET_DIR..."
    mkdir -p "$TARGET_DIR"
    if try_cmd unzip -q "$f" -d "$TARGET_DIR"; then
      log "Descompresión completada: $f -> $TARGET_DIR"
      chown -R developer:developer "$TARGET_DIR" || true
      log "Instalación por extracción finalizada. Ejecuta RSA desde $TARGET_DIR (p. ej. $TARGET_DIR/eclipse)."
      exit 0
    else
      log "Fallo al descomprimir $f. Continuando..."
    fi
  done
fi

if [ ${#BIN_FILES[@]} -ne 0 ]; then
  for f in "${BIN_FILES[@]}"; do
    if [ "$f" = "$(basename "$0")" ]; then
      continue
    fi
    log "Encontrado ejecutable: $f. Probando modos de instalación silenciosa..."
    chmod +x "$f" || true

    FLAGS_LIST=(
      "--quiet" "--silent" "-q" "-s" "--acceptLicense" "--accept-license"
      "--unattended" "--console" "--nox11" "--eclipse-unpack"
    )

    for flags in "${FLAGS_LIST[@]}" ""; do
      if [ -z "$flags" ]; then
        CMD="./$f"
      else
        CMD="./$f $flags"
      fi
      log "Intentando: $CMD"
      if timeout 300 bash -c "$CMD" >>"$LOG" 2>&1; then
        log "El instalador $f finalizó con flags [$flags]. Verifica $TARGET_DIR o $USER_HOME para archivos instalados."
        chown -R developer:developer "$TARGET_DIR" || true
        exit 0
      else
        log "Intento con flags [$flags] falló o venció el timeout. Continuando..."
      fi
    done
  done
fi

log ""
log "No se pudo completar una instalación totalmente automática."
log "Modo de fallback: instala RSA manualmente desde la sesión VNC/noVNC."
log ""
log "Pasos recomendados (ejecutar en tu máquina o dentro del contenedor vía VNC):"
log "1) Abre la interfaz noVNC en el host: http://<host>:6901 (usuario/password del contenedor)."
log "2) En el escritorio, abre una terminal y navega a: $INSTALLER_DIR"
log "3) Ejecuta el instalador manualmente (p. ej. chmod +x rsa-installer.bin && ./rsa-installer.bin) y sigue las pantallas."
log "4) Si el instalador pide ruta de instalación, elige: $TARGET_DIR"
log "5) Tras la instalación, asegúrate que ejecute RSA desde $TARGET_DIR/eclipse o crea un acceso directo en el escritorio."
log ""
log "Se generó un log en: $LOG"
log "Si quieres, puedo adaptar el script para tu paquete instalador concreto (indícame el nombre exacto del instalador y las opciones de línea de comando que admite)."

exit 10
