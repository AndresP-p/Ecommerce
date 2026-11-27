# Medición local para elegir alojamiento

La muestra de docker stats --no-stream quedó en artifacts/local-resource-snapshot.json. En la primera muestra PostgreSQL ocupaba aproximadamente 81 MiB y Odoo 138 MiB, con CPU próxima a cero. Los dos procesos API locales ocupaban aproximadamente 34 y 92 MiB de working set de Windows. Es una observación puntual tras pruebas, no consumo máximo ni garantía de capacidad. Contabilidad Docker y working set no son directamente equivalentes y no incluyen todo el sistema/VM, cachés o picos.

Esto confirma que reservar CPU no implica ocuparla permanentemente al 100 %. No prueba que 512 MiB o 1 GiB alcancen para el conjunto: las compras, trabajadores, tareas programadas, imágenes y documentos pueden elevar consumo. La propuesta inicial de 2 vCPU/4 GiB debe verificarse con el perfil de carga y límites del despliegue Linux antes de contratar o prometer capacidad.

No se crearon recursos de nube ni se generaron cargos para esta medición. No se ejecutó un generador de tráfico contra el túnel público.

El 20-11-2026 se alternaron diez consultas de productos y diez de categorías en localhost, de una en una, con el emulador apagado. Todas respondieron HTTP 200. La latencia mediana fue 37,7 ms y la máxima, 221,3 ms. La API pasó de 88,3 a 100,7 MiB de working set. Odoo pasó de 222,5 a 223,4 MiB y PostgreSQL de 77,27 a 77,09 MiB según Docker. Los datos están en `artifacts/local-catalog-resource-check.json`.

La muestra describe navegación ligera con el catálogo local. Quedan por medir memoria y latencia durante compras concurrentes, descarga de imágenes y generación de documentos, así como consumo en un teléfono.
