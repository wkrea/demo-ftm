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
