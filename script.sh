#!/usr/bin/env bash
# create_and_push_demo_ftm.sh
# Crea la estructura del proyecto demo-ftm con archivos básicos y, si es posible,
# crea un repositorio privado wkrea/demo-ftm y hace push.
#
# Uso:
# 1) Revisar variables en la parte CONFIGURABLES abajo.
# 2) Ejecutar: chmod +x create_and_push_demo_ftm.sh
# 3) Ejecutar: ./create_and_push_demo_ftm.sh
#
set -euo pipefail

# ---------------- CONFIGURABLES ----------------
GH_OWNER="wkrea"                # tu usuario/organización en GitHub
REPO_NAME="demo-ftm"
CREATE_REMOTE="yes"             # yes -> intenta crear repo con gh, no -> solo repo local
GIT_MAIN_BRANCH="main"
# ------------------------------------------------

ROOT_DIR="${PWD}/${REPO_NAME}"
if [ -d "$ROOT_DIR" ]; then
  echo "ERROR: El directorio ${ROOT_DIR} ya existe. Mueve/renómbralo o ejecuta el script en otro lugar."
  exit 1
fi

echo "Creando estructura de proyecto en: $ROOT_DIR"
mkdir -p "$ROOT_DIR"

# Helper to write files with content
write_file(){
  local path="$1"; shift
  mkdir -p "$(dirname "${ROOT_DIR}/${path}")"
  cat > "${ROOT_DIR}/${path}" <<'EOF'
'"$@"
EOF
}

# We'll create files using here-docs; using cat >> for clarity
cd "$ROOT_DIR"

# .gitignore
cat > .gitignore <<'EOF'
# installers and workspace
**/installers/*
**/installer/*
*.log
/.vscode
/.idea
/.DS_Store
node_modules/
*.zip
*.tar.gz
EOF

# README.md
cat > README.md <<'EOF'
# Demo MV: MT -> MX con IBM MQ + ACE + DB2 + RSA (Rational Software Architect) vía VNC

Resumen
- Stack con imágenes públicas (desarrollo) de IBM: IBM MQ, IBM App Connect Enterprise (ACE) y IBM DB2.
- Entorno de escritorio (VNC + noVNC) para instalar y usar Rational Software Architect (RSA) dentro del contenedor (RSA es una herramienta de IBM con licencia — no incluye el instalador).
- Flujos ACE esqueleto para transformar/validar MT102/103/202 -> MX (pacs.008/pacs.009/pain.001) y para validar MX entrantes.
- MQ: colas IN.MT, IN.MX, OUT.MX.
- DB2: esquema básico para reglas/maestros de validación.
- Scripts de ejemplo (Python) para poner mensajes MT y leer MX resultante.

Importantísimo — licencia y RSA
- RSA (Rational Software Architect) es software con licencia que NO puedo distribuir. Debes descargar el instalador de RSA desde el portal IBM (o usar tu instalación corporativa).
- Las imágenes IBM (mq, ace, db2) también requieren que aceptes sus términos de licencia (se hace mediante variables de entorno en el docker-compose).

Estructura principal
- docker-compose.yml
- mq/mq-setup.mqsc
- db2/init-db.sql
- ace/ (esqueleto ESQL)
- desktop/ (scripts y Dockerfile para contenedor de herramientas)
- ace-toolkit/, mq-explorer/ (contenedores GUI para herramientas con scripts de instalación parcial)
- cloudbeaver/ (config + data)
- scripts/ (enviar/leer MQ)
- samples/ (mensajes de ejemplo)

Arranque rápido
1. Coloca los instaladores con licencia en las carpetas indicadas bajo ./desktop/installers, ./ace-toolkit/installers, ./mq-explorer/installers.
2. Levanta el stack (con build porque hay imágenes construidas localmente):
   docker compose up -d --build
3. Ejecuta scripts de instalación parcial para instalar RSA / ACE Toolkit / MQ Explorer si los instaladores fueron provistos:
   docker exec -it dev-desktop /home/developer/installer/install_tools.sh
   docker exec -it ace-toolkit-desktop /home/developer/installer/install_ace_toolkit.sh
   docker exec -it mq-explorer-desktop /home/developer/installer/install_mqexplorer.sh
4. Conéctate vía navegador a las UIs noVNC/CloudBeaver (puertos definidos en docker-compose).

Limitaciones
- ACE Toolkit, MQ Explorer y RSA son software con licencia: debes proporcionar los instaladores.
- El mapeo MT->MX es demo/simplificado; para producción necesitarás completar los mappings y XSD validations.
EOF

# docker-compose.yml (principal)
cat > docker-compose.yml <<'EOF'
version: "3.8"
services:
  mq:
    image: ibmcom/mq:latest
    container_name: mq
    environment:
      LICENSE: "accept"
      MQ_QMGR_NAME: "QM1"
      MQ_ENABLE_METRICS: "false"
    ports:
      - "1414:1414"
      - "9443:9443"
    volumes:
      - ./mq/data:/var/mqm
      - ./mq/mq-setup.mqsc:/etc/mqm/mq-setup.mqsc:ro
    healthcheck:
      test: ["CMD", "bash", "-lc", "dspmq | grep QM1 || exit 1"]
      interval: 10s
      retries: 20
    restart: unless-stopped

  mq-init:
    image: ibmcom/mq:latest
    container_name: mq-init
    depends_on:
      - mq
    entrypoint: ["/bin/bash","-lc"]
    command: >
      "sleep 12 &&
       runmqsc QM1 < /etc/mqm/mq-setup.mqsc &&
       echo 'MQ setup applied' ||
       (echo 'mq-setup failed' && exit 1)"
    volumes:
      - ./mq/mq-setup.mqsc:/etc/mqm/mq-setup.mqsc:ro
    restart: "no"

  ace:
    image: ibmcom/ace:latest
    container_name: ace
    environment:
      LICENSE: "accept"
      ACE_ADMIN_PASSWORD: "admin"
    ports:
      - "7600:7600"
    volumes:
      - ./ace:/home/aceuser/ace-server
    depends_on:
      - mq
      - db2
    restart: unless-stopped

  db2:
    image: ibmcom/db2:latest
    container_name: db2
    environment:
      LICENSE: "accept"
      DB2INST1_PASSWORD: "db2inst1-pw"
      DBNAME: "APPDB"
    ports:
      - "50000:50000"
    volumes:
      - ./db2/data:/database
      - ./db2/init-db.sql:/docker-entrypoint-initdb.d/init-db.sql:ro
    healthcheck:
      test: ["CMD", "bash", "-lc", "su - db2inst1 -c \"db2 connect to APPDB || exit 1\""]
      interval: 10s
      retries: 20
    restart: unless-stopped

  dev-desktop:
    build:
      context: ./desktop
      dockerfile: Dockerfile
    image: demo/dev-desktop:latest
    container_name: dev-desktop
    environment:
      - USER=developer
      - PASSWORD=devpass
      - RESOLUTION=1366x768
    ports:
      - "5901:5901"
      - "6901:6901"
    volumes:
      - ./desktop/workspace:/home/developer/workspace
      - ./desktop/installers:/home/developer/installer:rw
    restart: unless-stopped
    depends_on:
      - mq
      - ace
      - db2

  ace-toolkit:
    build:
      context: ./ace-toolkit
      dockerfile: Dockerfile
    image: demo/ace-toolkit-desktop:latest
    container_name: ace-toolkit-desktop
    environment:
      - USER=developer
      - PASSWORD=devpass
      - RESOLUTION=1366x768
    ports:
      - "5903:5901"
      - "6903:6901"
    volumes:
      - ./ace-toolkit/installers:/home/developer/installer:rw
      - ./ace-toolkit/workspace:/home/developer/workspace
    restart: unless-stopped
    depends_on:
      - ace
      - mq
      - db2

  mq-explorer:
    build:
      context: ./mq-explorer
      dockerfile: Dockerfile
    image: demo/mq-explorer-desktop:latest
    container_name: mq-explorer-desktop
    environment:
      - USER=developer
      - PASSWORD=devpass
      - RESOLUTION=1366x768
    ports:
      - "5904:5901"
      - "6904:6901"
    volumes:
      - ./mq-explorer/installers:/home/developer/installer:rw
      - ./mq-explorer/workspace:/home/developer/workspace
    restart: unless-stopped
    depends_on:
      - mq

  cloudbeaver:
    image: dbeaver/cloudbeaver:latest
    container_name: cloudbeaver
    environment:
      - CB_INIT_CONFIG=/opt/cloudbeaver/conf
    ports:
      - "8978:8978"
    volumes:
      - ./cloudbeaver/data:/opt/cloudbeaver/workspace
      - ./cloudbeaver/conf:/opt/cloudbeaver/conf:ro
    restart: unless-stopped
    depends_on:
      - db2

networks:
  default:
    name: demo_network

volumes:
  mqdata:
  db2data:
EOF

# mq/mq-setup.mqsc
mkdir -p mq
cat > mq/mq-setup.mqsc <<'EOF'
DEFINE QLOCAL('IN.MT') REPLACE
DEFINE QLOCAL('IN.MX') REPLACE
DEFINE QLOCAL('OUT.MX') REPLACE
DEFINE QLOCAL('DLQ') REPLACE
DEFINE CHANNEL('ACE.SVRCONN') CHLTYPE(SVRCONN) TRPTYPE(TCP) REPLACE
EOF

# db2/init-db.sql
mkdir -p db2
cat > db2/init-db.sql <<'EOF'
-- Script de inicialización simple para DB2 (se ejecuta al primer arranque)
CREATE TABLE IF NOT EXISTS validation_rules (
  id INT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  rule_name VARCHAR(100),
  message_type VARCHAR(20),
  json_rule CLOB
);

INSERT INTO validation_rules(rule_name, message_type, json_rule) VALUES
('required-fields-mt103','MT103','{"required":[":20:","32A","50A"]}'),
('required-fields-pacs008','pacs.008','{"required":["GrpHdr/MsgId","CdtTrfTxInf/PmtId"]}');
EOF

# ace/Transform.esql and README
mkdir -p ace
cat > ace/Transform.esql <<'EOF'
-- Ejemplo ESQL muy básico (esqueleto) para Compute Node
CREATE COMPUTE MODULE TransformMTtoMX
  CREATE FUNCTION Main() RETURNS BOOLEAN
  BEGIN
    DECLARE mtText CHARACTER CAST(InputRoot.BLOB.BLOB AS CHARACTER CCSID 1208);

    -- Detectar tipo MT (ejemplo simple)
    DECLARE msgType CHARACTER '';
    IF POSITION('MT103' IN mtText) > 0 OR POSITION(':103:' IN mtText) > 0 THEN
      SET msgType = 'MT103';
    ELSEIF POSITION('MT202' IN mtText) > 0 OR POSITION(':202:' IN mtText) > 0 THEN
      SET msgType = 'MT202';
    ELSEIF POSITION('MT102' IN mtText) > 0 OR POSITION(':102:' IN mtText) > 0 THEN
      SET msgType = 'MT102';
    ELSE
      SET msgType = 'UNKNOWN';
    END IF;

    -- Ejemplo: extraer referencia :20:
    DECLARE refPos INT POSITION(':20:' IN mtText);
    DECLARE refVal CHARACTER '';
    IF refPos > 0 THEN
      SET refVal = TRIM(SUBSTR(mtText, refPos + 4, 32));
    ELSE
      SET refVal = 'NOREF';
    END IF;

    -- Construcción simplificada de un XML ISO20022 (demo)
    SET OutputRoot.XMLNSC = CREATE LASTCHILD OF OutputRoot DOMAIN 'XMLNSC' PARSE
      ('<Document><GrpHdr><MsgId>' || refVal || '</MsgId><MsgType>' || msgType || '</MsgType></GrpHdr></Document>' AS CHARACTER);

    RETURN TRUE;
  END;
END MODULE;
EOF

cat > ace/README_ACE.md <<'EOF'
# ACE - notas para crear el Integration Project (esqueleto)

Objetivo
- Implementar message flows que procesen:
  - IN.MT (MT102, MT103, MT202) -> OUT.MX (pacs.008 / pacs.009 / pain.001 dependiendo del tipo)
  - IN.MX (pacs.008, pacs.009, pain.001) -> validación XSD / enrutamiento

Sugerencia de arquitectura en ACE Toolkit
- Para cada entrada (MQInput) en QM1.IN.MT o QM1.IN.MX:
  - Parser / Compute Node:
    - Si entrada es MT (texto): parsear el mensaje MT (puede realizarse con ESQL/JavaCompute o usar parser externo).
    - Identificar tipo MT (MT102/103/202).
    - Mapear campos esenciales al XML target (pacs.008/pacs.009/pain.001).
  - Validate Node (XSD) para la estructura ISO20022 de salida (usa los XSD oficiales).
  - (Opcional) HTTPRequest Node -> RSA service (si implementas un servicio que lea máquinas de estado exportadas de RSA).
  - MQOutput -> QM1.OUT.MX

Lugar para artefactos
- Coloca tus ESQL/Mapping nodes en ./ace/project/
- El archivo de ejemplo Transform.esql es un punto de partida.

Exportar
- Empaqueta el Integration Project y despliega en el servidor ACE (admin REST en puerto 7600).
EOF

# rsa installer script and README
mkdir -p rsa
cat > rsa/install_rsa.sh <<'EOF'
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
EOF
chmod +x rsa/install_rsa.sh

# rsa README
cat > rsa/README_RSA_INSTALLATION.md <<'EOF'
# RSA (Rational Software Architect) dentro del contenedor rsa-desktop

Importante: RSA es software con licencia y no está incluido. Debes descargar el instalador de RSA desde IBM Passport Advantage u otro repositorio corporativo.

Pasos recomendados para instalar RSA en el contenedor:

1. Descargar el instalador de RSA (p. ej. un archivo .tar.gz o instalador Eclipse-based) en tu máquina local.
2. Copiar dicho instalador en la carpeta local ./rsa/installer del repo. Esa carpeta se monta automáticamente en el contenedor en /home/developer/installer.
3. Arrancar el stack:
   docker compose up -d
4. Abrir el escritorio remoto (noVNC) en el navegador:
   http://localhost:6901
   - Usuario/Password por defecto del contenedor: developer / devpass
5. En el escritorio:
   - Abre una terminal y navega a /home/developer/installer
   - Ejecuta el instalador de RSA (por ejemplo `tar -xzf rsa-installer.tar.gz` y ejecutar el instalador o lanzar el directorio de Eclipse)
   - Alternativamente, descarga RSA directamente desde el navegador dentro del contenedor (si el instalador está disponible vía URL corporativa)

Consejos:
- Si tienes un instalador en formato .sh, asegúrate de darle permisos ejecutables (chmod +x).
- Si prefieres que la instalación se haga automáticamente, puedo añadir un Dockerfile personalizado que intente instalar RSA si el instalador está presente. Ten en cuenta que la automatización puede exigir interacción o parámetros de licencia.

Seguridad:
- El contenedor VNC está expuesto en el puerto 6901 (noVNC). En entornos de producción o redes compartidas, usa túnel SSH o red privada y cambia las contraseñas.
EOF

# Desktop Dockerfile and install_tools.sh (simplified placeholder)
mkdir -p desktop
cat > desktop/Dockerfile <<'EOF'
# dev-desktop: contenedor de escritorio para RSA, ACE Toolkit y MQ Explorer
FROM accetto/ubuntu-vnc-xfce:latest

ENV DEBIAN_FRONTEND=noninteractive
ARG USER=developer
ARG HOME_DIR=/home/${USER}

RUN apt-get update && apt-get install -y --no-install-recommends \
    wget curl unzip tar git ca-certificates gnupg2 apt-transport-https \
    default-jdk-headless \
    libgtk-3-0 libglib2.0-0 libxrender1 libxtst6 libxi6 libxrandr2 \
  && rm -rf /var/lib/apt/lists/*

RUN useradd -m -s /bin/bash ${USER} || true
RUN mkdir -p /home/${USER}/installer /home/${USER}/workspace \
  && chown -R ${USER}:${USER} /home/${USER}/installer /home/${USER}/workspace

COPY install_tools.sh /home/developer/installer/install_tools.sh
RUN chmod +x /home/developer/installer/install_tools.sh \
  && chown developer:developer /home/developer/installer/install_tools.sh

USER developer
WORKDIR /home/developer
ENV HOME /home/developer
EOF

cat > desktop/install_tools.sh <<'EOF'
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
EOF
chmod +x desktop/install_tools.sh

# ace-toolkit and scripts
mkdir -p ace-toolkit
cat > ace-toolkit/Dockerfile <<'EOF'
# ACE Toolkit desktop container (Eclipse-based). Installer must be provided by user.
FROM accetto/ubuntu-vnc-xfce:latest

ENV DEBIAN_FRONTEND=noninteractive
ARG USER=developer

RUN apt-get update && apt-get install -y --no-install-recommends \
    wget curl unzip tar git ca-certificates gnupg2 apt-transport-https \
    default-jdk-headless \
    libgtk-3-0 libglib2.0-0 libxrender1 libxtst6 libxi6 libxrandr2 \
  && rm -rf /var/lib/apt/lists/*

RUN useradd -m -s /bin/bash ${USER} || true
RUN mkdir -p /home/${USER}/installer /home/${USER}/workspace \
  && chown -R ${USER}:${USER} /home/${USER}/installer /home/${USER}/workspace

COPY install_ace_toolkit.sh /home/developer/installer/install_ace_toolkit.sh
RUN chmod +x /home/developer/installer/install_ace_toolkit.sh && chown developer:developer /home/developer/installer/install_ace_toolkit.sh

USER developer
WORKDIR /home/developer
ENV HOME /home/developer
EOF

cat > ace-toolkit/install_ace_toolkit.sh <<'EOF'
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
EOF
chmod +x ace-toolkit/install_ace_toolkit.sh

# mq-explorer
mkdir -p mq-explorer
cat > mq-explorer/Dockerfile <<'EOF'
# MQ Explorer desktop container. Installer must be provided by user.
FROM accetto/ubuntu-vnc-xfce:latest

ENV DEBIAN_FRONTEND=noninteractive
ARG USER=developer

RUN apt-get update && apt-get install -y --no-install-recommends \
    wget curl unzip tar git ca-certificates gnupg2 apt-transport-https \
    default-jdk-headless \
    libgtk-3-0 libglib2.0-0 libxrender1 libxtst6 libxi6 libxrandr2 \
  && rm -rf /var/lib/apt/lists/*

RUN useradd -m -s /bin/bash ${USER} || true
RUN mkdir -p /home/${USER}/installer /home/${USER}/workspace \
  && chown -R ${USER}:${USER} /home/${USER}/installer /home/${USER}/workspace

COPY install_mqexplorer.sh /home/developer/installer/install_mqexplorer.sh
RUN chmod +x /home/developer/installer/install_mqexplorer.sh && chown developer:developer /home/developer/installer/install_mqexplorer.sh

USER developer
WORKDIR /home/developer
ENV HOME /home/developer
EOF

cat > mq-explorer/install_mqexplorer.sh <<'EOF'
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
EOF
chmod +x mq-explorer/install_mqexplorer.sh

# cloudbeaver README
mkdir -p cloudbeaver
cat > cloudbeaver/README_CLOUDBEAVER.md <<'EOF'
# Cloud DBeaver (CloudBeaver) en la infraestructura

Acceso
- URL: http://localhost:8978
- Interfaz web (no VNC): permite crear conexiones JDBC a las bases de datos de la red (DB2, otros).

Conectar a DB2 (ejemplo)
1. En la UI de CloudBeaver crea una nueva conexión.
2. Driver: IBM DB2 (CloudBeaver suele traer drivers comunes; si falta el driver, CloudBeaver permite subir/instalar el JAR del driver).
3. Parámetros de conexión:
   - Host: host.docker.internal (o `localhost` en Linux, según tu entorno Docker)
   - Puerto: 50000
   - Database: APPDB
   - Usuario: db2inst1
   - Contraseña: db2inst1-pw

Notas sobre drivers
- Si CloudBeaver no incluye el driver para DB2 por defecto, sube el JAR del driver desde la UI (o colócalo en ./cloudbeaver/data/driver-plugins y reinicia).
EOF

# scripts
mkdir -p scripts samples
cat > scripts/send_mt.py <<'EOF'
#!/usr/bin/env python3
import sys
try:
    import pymqi
except Exception:
    print('pymqi not installed; pip install pymqi')
    raise

queue_manager = "QM1"
channel = "ACE.SVRCONN"
host = "localhost"
port = "1414"
conn_info = "%s(%s)" % (host, port)
queue_name = "IN.MT"

message = None
if len(sys.argv) > 1:
    with open(sys.argv[1], 'r') as f:
        message = f.read()
else:
    message = """{1:F01BANKBEBBAXXX0000000000}{2:I103BANKDEFFXXXXN}{4:
:20:REF-103-0001
:32A:230101EUR1000,00
:50A:/12345678
:59:/ES1234567890123456789012
:71A:SHA
-}"""

qmgr = pymqi.connect(queue_manager, channel, conn_info)
queue = pymqi.Queue(qmgr, queue_name)
put_opts = pymqi.PMO()
queue.put(message, put_opts)
print("Mensaje enviado a", queue_name)
queue.close()
qmgr.disconnect()
EOF
chmod +x scripts/send_mt.py

cat > scripts/read_out_mx.py <<'EOF'
#!/usr/bin/env python3
import pymqi

queue_manager = "QM1"
channel = "ACE.SVRCONN"
host = "localhost"
port = "1414"
conn_info = "%s(%s)" % (host, port)
queue_name = "OUT.MX"

qmgr = pymqi.connect(queue_manager, channel, conn_info)
queue = pymqi.Queue(qmgr, queue_name)
gmo = pymqi.GMO()
gmo.Options = pymqi.CMQC.MQGMO_WAIT | pymqi.CMQC.MQGMO_FAIL_IF_QUIESCING
gmo.WaitInterval = 5000

try:
    msg = queue.get(None, gmo)
    print("Mensaje recibido:")
    print(msg.decode('utf-8'))
except Exception as e:
    print("No hay mensaje o error:", str(e))
finally:
    queue.close()
    qmgr.disconnect()
EOF
chmod +x scripts/read_out_mx.py

# samples
cat > samples/mt103.txt <<'EOF'
{1:F01BANKBEBBAXXX0000000000}{2:I103BANKDEFFXXXXN}{4:
:20:REF-103-0001
:23B:CRED
:32A:230101EUR1000,00
:50A:/12345678
:59:/ES1234567890123456789012
:71A:SHA
-}
EOF

cat > samples/mt202.txt <<'EOF'
{1:F01BANKBEBBAXXX0000000000}{2:I202BANKDEFFXXXXN}{4:
:20:REF-202-0001
:21:RELATEDREF
:32A:230101EUR50000,00
:58A:BANKUS33
-}
EOF

cat > samples/mt102.txt <<'EOF'
{1:F01BANKBEBBAXXX0000000000}{2:I102BANKDEFFXXXXN}{4:
:20:REF-102-0001
:21:AGGREGATION
:32A:230101EUR20000,00
:50A:/12345678
-}
EOF

cat > samples/pacs.008.sample.xml <<'EOF'
<Document xmlns="urn:iso:std:iso:20022:tech:xsd:pacs.008.001.02">
  <GrpHdr>
    <MsgId>REF-103-0001</MsgId>
    <CreDtTm>2023-01-01T12:00:00</CreDtTm>
  </GrpHdr>
  <CdtTrfTxInf>
    <PmtId>
      <InstrId>INSTR-0001</InstrId>
    </PmtId>
    <Amt>
      <InstdAmt Ccy="EUR">1000.00</InstdAmt>
    </Amt>
  </CdtTrfTxInf>
</Document>
EOF

# README_SERVICES.md
cat > README_SERVICES.md <<'EOF'
# Actualización: ACE Toolkit y MQ Explorer como contenedores separados

Resumen
- ACE Toolkit (cliente Eclipse-based) y MQ Explorer (GUI) corren ahora en contenedores independientes y forman parte de la red interna del docker-compose (servicios ace-toolkit y mq-explorer).
- Ambos exponen escritorio vía VNC/noVNC para acceso gráfico (noVNC URLs indicadas en README).
- Los contenedores están en la misma red definida en docker-compose (demo_network) y pueden resolver los nombres de servicio:
  - MQ: hostname "mq", puerto 1414
  - ACE runtime: hostname "ace", puerto 7600
  - DB2: hostname "db2", puerto 50000

Acceso a las UIs (noVNC)
- RSA (dev-desktop): http://localhost:6901
- ACE Toolkit: http://localhost:6903
- MQ Explorer: http://localhost:6904
- CloudBeaver (DB web UI): http://localhost:8978

Instalación parcial / automatizada
- Cada contenedor proporciona un script en el volumen de instaladores:
  - ace-toolkit: /home/developer/installer/install_ace_toolkit.sh
  - mq-explorer: /home/developer/installer/install_mqexplorer.sh
  - dev-desktop (RSA): /home/developer/installer/install_tools.sh

Conectividad entre contenedores
- Desde ACE Toolkit (dentro su contenedor) puedes conectarte al ACE runtime usando hostname "ace" y puerto 7600.
- MQ Explorer puede conectarse al broker MQ usando hostname "mq" y puerto 1414.
- Desde CloudBeaver crea la conexión JDBC apuntando a host "db2" y puerto 50000.

Cómo arrancar
1. Asegúrate de colocar los instaladores en las carpetas correspondientes en el host.
2. Construye y levanta:
   docker compose up -d --build
3. (Opcional) Ejecuta los instaladores automáticamente:
   docker exec -it ace-toolkit-desktop /home/developer/installer/install_ace_toolkit.sh
   docker exec -it mq-explorer-desktop /home/developer/installer/install_mqexplorer.sh
   docker exec -it dev-desktop /home/developer/installer/install_tools.sh
EOF

# LICENSE
cat > LICENSE <<'EOF'
MIT
EOF

# Initialize git repo
git init -b "$GIT_MAIN_BRANCH"
git add .
git commit -m "Initial commit - demo-ftm scaffold (MQ, ACE, DB2, desktop tools, cloudbeaver)"

# Create remote repository with gh if requested and gh is available
if [ "$CREATE_REMOTE" = "yes" ]; then
  if command -v gh >/dev/null 2>&1; then
    echo "Intentando crear el repositorio GitHub ${GH_OWNER}/${REPO_NAME} (privado)..."
    # Try to create repo; if exists, skip creation
    if gh repo view "${GH_OWNER}/${REPO_NAME}" >/dev/null 2>&1; then
      echo "Repositorio ya existe en GitHub: ${GH_OWNER}/${REPO_NAME} - se usará como remoto."
    else
      gh repo create "${GH_OWNER}/${REPO_NAME}" --private --confirm --description "Demo scaffold MQ/ACE/DB2 desktop tools"
      echo "Repositorio creado: ${GH_OWNER}/${REPO_NAME}"
    fi
    git remote add origin "git@github.com:${GH_OWNER}/${REPO_NAME}.git" || true
    echo "Pushing to origin ${GIT_MAIN_BRANCH} ..."
    git push -u origin "$GIT_MAIN_BRANCH"
    echo "Push completado."
  else
    echo "gh CLI no encontrada; el repositorio fue creado localmente en $ROOT_DIR."
    echo "Para crear el repo remoto y hacer push, instala GitHub CLI y ejecuta:"
    echo "  gh auth login"
    echo "  gh repo create ${GH_OWNER}/${REPO_NAME} --private --confirm"
    echo "  git remote add origin git@github.com:${GH_OWNER}/${REPO_NAME}.git"
    echo "  git push -u origin ${GIT_MAIN_BRANCH}"
  fi
else
  echo "El repositorio se creó localmente en $ROOT_DIR. No se realizó creación remota."
fi

echo "Hecho. Estructura creada en: $ROOT_DIR"
echo "Recuerda añadir los instaladores en las carpetas ./desktop/installers, ./ace-toolkit/installers, ./mq-explorer/installers antes de construir las imágenes."