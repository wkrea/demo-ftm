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
