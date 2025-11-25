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
