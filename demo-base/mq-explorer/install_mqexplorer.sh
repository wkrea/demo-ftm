#!/usr/bin/env bash
# Partial installer for IBM MQ Explorer inside mq-explorer-desktop container.
set -euo pipefail

INSTALLER_DIR="/home/developer/installer"
LOG="${INSTALLER_DIR}/install_mqexplorer.log"
TARGET_DIR="/opt/mq-explorer"
USER=developer

echo "==== install_mqexplorer.sh - start: $(date) ====" | tee -a "$LOG"
if [ ! -d "$INSTALLER_DIR" ]; then
  echo "Installer dir not present: $INSTALLER_DIR" | tee -a "$LOG"; exit 2
fi

cd "$INSTALLER_DIR"
shopt -s nullglob
files=( * )
if [ ${#files[@]} -eq 0 ]; then
  echo "No installers found in $INSTALLER_DIR" | tee -a "$LOG"; exit 3
fi

log(){ echo "$@" | tee -a "$LOG"; }
try(){ "$@" >>"$LOG" 2>&1 && return 0 || return 1; }

for f in "${files[@]}"; do
  case "$f" in
    *.deb)
      log "Found .deb installer: $f - attempting dpkg install"
      try sudo dpkg -i "$f" || (sudo apt-get update && sudo apt-get -f install -y && sudo dpkg -i "$f") && log "Installed .deb $f" || log "Failed to install .deb $f"
      ;;
    *.rpm)
      log "Found .rpm installer: $f - this container is Debian-based; prefer .deb or run installer via VNC"
      ;;
    *mq*explorer*|*MQExplorer*|*Explorer*)
      log "Found MQ Explorer installer: $f"
      chmod +x "$f" || true
      for opts in "--quiet" "--silent" "--unattended" ""; do
        log "Trying: ./$f $opts"
        if try timeout 600 bash -c "./\"$f\" $opts"; then
          log "MQ Explorer installer finished with opts: $opts"
          break
        else
          log "Attempt with opts $opts failed"
        fi
      done
      ;;
    *)
      log "File $f not recognized; skipping or try to run interactively in GUI"
      ;;
  esac
done

echo "==== install_mqexplorer.sh - end: $(date) ====" | tee -a "$LOG"
