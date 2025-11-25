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
