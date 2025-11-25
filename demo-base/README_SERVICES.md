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
