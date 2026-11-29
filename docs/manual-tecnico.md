# Manual técnico — Clasificador de mensajes de commit

Dirigido a quien va a **mantener** la solución.

## 1. Arquitectura

```
 Cliente (navegador / Postman / curl)
          │  HTTP :8000
          ▼
 ┌──────────────────────────┐         red Docker "red-ia"
 │ API FastAPI (api-ia)     │
 │ POST /clasificar         │
 └───────┬──────────┬───────┘
         │          │ motor=ollama
 motor=eco          ▼
 (reglas, sin    Ollama (en el HOST, :11434)
  modelo)        gemma3 / qwen2.5
         │          │
         └────┬─────┘
              ▼  psycopg2, rol app_ia
 ┌──────────────────────────┐
 │ PostgreSQL 16 (db-ia)    │  :5432 (solo red interna;
 │ tabla inferencias        │  volumen pgdata)
 └──────────────────────────┘
```

| Componente | Puerto | Función |
|---|---|---|
| API FastAPI | 8000 | Expone los endpoints, elige el motor, registra la inferencia |
| Motor eco | — | Clasificador por expresiones regulares; línea base y respaldo si no hay modelo |
| Motor ollama | 11434 (host) | LLM local; la API lo alcanza por `host.docker.internal` |
| PostgreSQL | 5432 | Persistencia del historial de inferencias |

## 2. Seguridad

- **Puertos expuestos:** 8000 (API, necesario para los clientes) y 5432 (PostgreSQL, publicado para depuración
  local; en un servidor se recomienda **quitar** el mapeo `5432` del compose, pues la API accede por la red interna `db:5432`).
- **Roles de base de datos:**
  - `postgres` (administrador): solo para inicialización, respaldo y restauración. Nunca lo usa la aplicación.
  - `app_ia`: solo `CONNECT`, `USAGE` en el esquema, `SELECT` e `INSERT` sobre `inferencias` y uso de su secuencia. No puede `UPDATE`, `DELETE` ni `DROP`.
- **Secretos:** variables de entorno en `.env` (excluido por `.gitignore` y `.dockerignore`). El repositorio solo trae `.env.example` con valores de demostración.
- **Contenedor sin privilegios:** la API corre como `appuser` (UID 1001).
- **Si se filtra una contraseña:** (1) cambiarla de inmediato (`ALTER ROLE app_ia PASSWORD '...'` y actualizar `.env`),
  (2) reiniciar los servicios, (3) revisar `inferencias` por registros anómalos, (4) si llegó al repositorio, rotarla igualmente
  y limpiar el historial (`git filter-repo`), porque borrar el archivo no elimina el secreto del historial.

## 3. Endpoints

| Método | Ruta | Entrada | Respuesta | Errores |
|---|---|---|---|---|
| GET | `/health` | — | `{"estado":"ok","base_datos":"ok"}` | 503 si la BD no responde |
| POST | `/clasificar` | JSON `{"texto": str (≥1 car.), "motor": "eco"\|"ollama" (opcional)}` | `{motor, modelo, entrada, tipo, latencia_ms}` | 400 motor inválido; 422 cuerpo inválido; 502 Ollama no disponible |
| GET | `/inferencias` | query `limite` (int, por defecto 20) | Lista de inferencias recientes | 422 si `limite` no es entero |

## 4. Modelo de datos

Tabla `inferencias`:

| Campo | Tipo | Significado |
|---|---|---|
| id | SERIAL PK | Identificador consecutivo |
| fecha | TIMESTAMP | Momento del registro (por defecto `NOW()`) |
| motor | VARCHAR(20) | `eco` u `ollama` |
| modelo | VARCHAR(120) | `reglas-v1` o el modelo de Ollama usado |
| entrada | TEXT | Mensaje de commit enviado |
| salida | TEXT | Categoría devuelta (`desconocido` si el modelo no produjo una válida) |
| latencia_ms | INTEGER | Tiempo de clasificación en milisegundos |

## 5. Respaldo y restauración

Procedimiento **probado** (ver informe técnico para la evidencia):

```bash
mkdir -p backups
docker compose exec -T db pg_dump -U postgres iadb > backups/respaldo_$(date +%F).sql
# Restaurar (sobre la BD existente):
cat backups/respaldo_AAAA-MM-DD.sql | docker compose exec -T db psql -U postgres -d iadb
```

- **Periodicidad propuesta:** diaria (cron a las 02:00) y antes de cada despliegue; retención de 7 diarios y 4 semanales.
- **Responsable:** _indicar el integrante encargado de operación_.
- Los `.sql` **no se versionan** (`backups/` está en `.gitignore`) porque contienen datos de usuarios.
- Nota: el respaldo vuelca la tabla con sus `INSERT/COPY`; al restaurar sobre una BD con datos pueden aparecer errores de "ya existe".
  Para restaurar tras un desastre real conviene hacerlo sobre una BD vacía (`docker compose down -v && docker compose up -d`, luego restaurar).

## 6. Decisiones de diseño y limitaciones

**Decisiones**
- **Dockerfile multi-etapa:** la etapa de construcción instala dependencias; la final solo ejecuta. Imagen más liviana y sin herramientas de compilación.
- **Usuario sin privilegios:** si alguien explota la API, no obtiene root dentro del contenedor.
- **Motor eco:** línea base de comparación del LLM, y garantiza que despliegue, pruebas y CI funcionen en equipos sin memoria para un modelo. Además permite aislar el rendimiento del servicio del rendimiento del modelo.
- **Privilegios mínimos en BD:** la aplicación solo necesita leer e insertar; limitar el rol reduce el daño de una inyección SQL o credencial filtrada.
- **Ollama fuera de Docker:** evita duplicar el consumo de memoria del modelo y aprovecha la instalación del host.
- **Cierre explícito de conexiones:** cada petición abre y cierra su conexión (`closing`), para no agotar `max_connections=20`.

**Limitaciones conocidas**
- Sin autenticación en la API: cualquiera con acceso a la red puede usarla.
- Una conexión por petición (sin pool): suficiente para esta carga, no para alta concurrencia.
- El motor eco es por reglas y solo entiende español/inglés básico; el modelo pequeño tiene calidad limitada.
- Con `OLLAMA_KEEP_ALIVE=0` la primera respuesta incluye la carga del modelo (decenas de segundos en perfil C).
- La contraseña de `app_ia` está en `db/init.sql` (valor de demostración); en producción debería inyectarse desde un secreto.
- `init.sql` solo se ejecuta cuando el volumen está vacío.
- Se almacenan los textos recibidos tal cual (posibles datos personales, ver informe técnico).
