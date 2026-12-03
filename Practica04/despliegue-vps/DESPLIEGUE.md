# Copia de la API en el VPS

El 2 de diciembre de 2026 se copió la carpeta `api/` de la rama `Manual_VPS_BDs_NoSQL` al VPS, sin modificar su código. El origen corresponde al commit `7f524bb971ec05d69fcb885a2e16917da21b23aa`.

## Ubicación y acceso

La IP, el usuario y el grupo mostrados son ejemplos ficticios para documentación; no sirven para acceder al servidor real.

- Servidor: `192.0.2.10`.
- Ruta actual: `/srv/Practica04` (antes `/srv/Ecommers_API`).
- Propietario y grupo: `usuario_demo:grupo_demo`; permisos del directorio: `2770`.
- La carpeta se administró mediante `sudo` y los archivos se subieron mediante SFTP como `usuario_demo`.
- El acceso del equipo se gestiona mediante un grupo compartido y permisos heredados.

```sh
ssh usuario_demo@192.0.2.10
cd /srv/Practica04
ls -la
```

Los archivos de `api/` en esta rama son idénticos a los once archivos del servidor. `verificacion.json` registra sus hashes SHA-256, cotejados después del cambio de nombre. No se incluyen credenciales.

## Estado real

La API está copiada, pero no se instaló Go ni se inició un servicio, ni se configuró una URL HTTP. El código original es un esqueleto para MySQL: no implementa todavía la conexión a MongoDB, autenticación, roles o auditoría. Los endpoints previstos devuelven `501 Not Implemented`, según su documentación original.

Esta rama documenta la copia y el cambio de ubicación; no representa una API funcional ni modifica las bases de datos. No se realizó merge.
