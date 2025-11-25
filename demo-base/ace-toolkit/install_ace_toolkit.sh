#!/usr/bin/env bash
# Partial installer for IBM ACE Toolkit inside ace-toolkit-desktop container.
set -euo pipefail

INSTALLER_DIR="/home/developer/installer"
LOG="${INSTALLER_DIR}/install_ace_toolkit.log"
TARGET_DIR="/opt/ace-toolkit"
USER=developer

echo "==== install_ace_toolkit.sh - start: $(date) ====" | tee -a "$LOG"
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
    *ace*|*Toolkit*|*ACE*)
      log "Found ACE installer: $f"
      chmod +x "$f" || true
      if [[ "$f" == *.tar.gz || "$f" == *.tgz ]]; then
        mkdir -p "$TARGET_DIR"
        try tar -xzf "$f" -C "$TARGET_DIR" && chown -R $USER:$USER "$TARGET_DIR" && log "ACE toolkit extracted to $TARGET_DIR" || log "Extraction failed"
      else
        for opts in "--quiet" "--silent" "--unattended" ""; do
          log "Trying: ./$f $opts"
          if try timeout 600 bash -c "./\"$f\" $opts"; then
            log "ACE installer finished with opts: $opts"
            break
          else
            log "Attempt with opts $opts failed"
          fi
        done
      fi
      ;;
    *)
      log "Skipping $f (not recognized as ACE installer)"
      ;;
  esac
done

echo "==== install_ace_toolkit.sh - end: $(date) ====" | tee -a "$LOG"
