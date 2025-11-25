#!/usr/bin/env bash
# Script general para instalar RSA, ACE Toolkit y MQ Explorer si el instalador está disponible.
set -euo pipefail

INSTALLER_DIR="/home/developer/installer"
LOG="${INSTALLER_DIR}/install.log"
TARGET_DIR="/opt/tools"
USER=developer

echo "==== install_tools.sh - inicio: $(date) ====" | tee -a "$LOG"
if [ ! -d "$INSTALLER_DIR" ]; then
  echo "No existe directorio de instaladores: $INSTALLER_DIR" | tee -a "$LOG"
  exit 2
fi

cd "$INSTALLER_DIR"
shopt -s nullglob
files=( * )
if [ ${#files[@]} -eq 0 ]; then
  echo "No se encontraron instaladores en $INSTALLER_DIR. Copia los instaladores allí y ejecuta este script." | tee -a "$LOG"
  exit 3
fi

mkdir -p "$TARGET_DIR"
chown -R $USER:$USER "$TARGET_DIR" || true

log(){ echo "$@" | tee -a "$LOG"; }
try(){ "$@" >>"$LOG" 2>&1 && return 0 || return 1; }

# Detección/instalación heurística (simplificada)
for f in "${files[@]}"; do
  case "$f" in
    *rsa* | *Rational* | *RSA*)
      log "Intentando instalar RSA desde $f"
      chmod +x "$f" || true
      if [[ "$f" == *.tar.gz || "$f" == *.tgz ]]; then
        mkdir -p "$TARGET_DIR/rsa"
        try tar -xzf "$f" -C "$TARGET_DIR/rsa" && chown -R $USER:$USER "$TARGET_DIR/rsa" && log "RSA extraído en $TARGET_DIR/rsa" || log "Fallo al descomprimir RSA"
      else
        for opts in "--silent" "--unattended" "--quiet" ""; do
          log "Probando ./\"$f\" $opts"
          if try timeout 300 bash -c "./\"$f\" $opts"; then
            log "Instalador RSA completado con opts: $opts"
            break
          else
            log "Intento con opts: $opts falló"
          fi
        done
      fi
      ;;
    *ace* | *ACE* | *Toolkit*)
      log "Intentando instalar ACE Toolkit desde $f"
      chmod +x "$f" || true
      if [[ "$f" == *.tar.gz || "$f" == *.tgz ]]; then
        mkdir -p "$TARGET_DIR/ace-toolkit"
        try tar -xzf "$f" -C "$TARGET_DIR/ace-toolkit" && chown -R $USER:$USER "$TARGET_DIR/ace-toolkit" && log "ACE Toolkit extraído en $TARGET_DIR/ace-toolkit" || log "Fallo al descomprimir ACE"
      else
        for opts in "--silent" "--unattended" "--quiet" ""; do
          log "Probando ./\"$f\" $opts"
          if try timeout 300 bash -c "./\"$f\" $opts"; then
            log "Instalador ACE completado con opts: $opts"
            break
          else
            log "Intento ACE con opts: $opts falló"
          fi
        done
      fi
      ;;
    *mq*explorer* | *MQExplorer* | *Explorer* )
      log "Intentando instalar MQ Explorer desde $f"
      chmod +x "$f" || true
      if [[ "$f" == *.deb ]]; then
        log "Instalando paquete .deb de MQ Explorer"
        try dpkg -i "$f" || (apt-get update && apt-get -f install -y && dpkg -i "$f" && true) && log "MQ Explorer (.deb) instalado" || log "Fallo instalando .deb"
      else
        for opts in "--silent" "--unattended" "--quiet" ""; do
          log "Probando ./\"$f\" $opts"
          if try timeout 300 bash -c "./\"$f\" $opts"; then
            log "Instalador MQ Explorer completado con opts: $opts"
            break
          else
            log "Intento MQExplorer con opts: $opts falló"
          fi
        done
      fi
      ;;
    *)
      log "Archivo $f no reconocido; intenta ejecutar manualmente desde GUI si es necesario."
      ;;
  esac
done

echo "==== install_tools.sh - fin: $(date) ====" | tee -a "$LOG"
