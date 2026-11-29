# Informe técnico del despliegue

> **Instrucciones para el equipo:** todo lo marcado como `COMPLETAR` son mediciones o resultados
> que solo pueden obtenerse en SUS equipos. No inventen números: ejecuten, midan y escriban lo obtenido.

## 1. Caracterización del modelo (Semana 1)

| Dato | Cómo obtenerlo | Valor |
|---|---|---|
| Perfil de hardware | Sección 2 de la guía | COMPLETAR |
| RAM total del equipo | `free -h` | COMPLETAR |
| Modelo y etiqueta | `ollama list` | COMPLETAR |
| Tamaño en disco | `ollama list` | COMPLETAR |
| Latencia de 5 ejecuciones (ms) | `time curl ...` cinco veces | COMPLETAR (5 valores) |
| Latencia promedio | Promedio de las cinco | COMPLETAR |
| RAM usada durante la inferencia | `free -h` mientras responde | COMPLETAR |
| Calidad percibida (1 a 5) | Criterio propio + una frase | COMPLETAR |

## 2. Plan de pruebas (Semana 4)

| ID | Tipo | Qué se verifica | Resultado esperado | Obtenido | Estado |
|---|---|---|---|---|---|
| P-01 | Funcional | `GET /health` responde | Código 200 y estado ok | COMPLETAR | |
| P-02 | Funcional | `POST /clasificar` con motor eco | Código 200 y tipo correcto | COMPLETAR | |
| P-03 | Funcional | Motor inválido | Código 400 | COMPLETAR | |
| P-04 | Acceso | Rol `app_ia` intenta `DROP TABLE` | Error de permisos | COMPLETAR (ver nota) | |
| P-05 | Conectividad | La API resuelve el host `db` | Devuelve una IP interna | COMPLETAR | |
| P-06 | Disponibilidad | Reinicio del contenedor de BD | La API se recupera sola | COMPLETAR | |
| P-07 | Persistencia | `down` y `up` conservan los datos | Los registros siguen existiendo | COMPLETAR | |
| P-08 | Carga | 10 usuarios sobre el motor eco | p95 < 800 ms y errores < 5 % | COMPLETAR (p95, % errores, nº peticiones) | |
| P-09 | Caracterización | 10 inferencias con modelo | Promedio, mediana y p95 | COMPLETAR | |

> **Nota P-04:** con `app_ia`, `DELETE` devuelve `permission denied for table inferencias`, mientras que
> `DROP TABLE` devuelve `must be owner of table inferencias`. Ambos son el resultado esperado (acción denegada);
> anoten el mensaje exacto que vean.

### Análisis del cuello de botella

COMPLETAR tras tener P-08 y P-09. Estructura sugerida: (1) comparen p95 del eco (P-08) con el promedio del modelo (P-09)
e indiquen cuántas veces más lento es; (2) expliquen que el eco solo hace una regex y un `INSERT`, así que su latencia es
casi todo red + base de datos; (3) concluyan que el tiempo se pierde en la **inferencia** (carga del modelo con
`KEEP_ALIVE=0`, CPU sin GPU, disco) y justifiquen con sus números; (4) mencionen que la base de datos y la API no son el cuello.

### Propuestas de mejora

1. **Mantener el modelo cargado** (`OLLAMA_KEEP_ALIVE=5m`) en equipos con memoria suficiente: elimina el costo de carga en cada petición.
2. **Caché de mensajes repetidos:** muchos commits se repiten; evitar la inferencia reduce latencia y consumo.
3. **Limitar la concurrencia hacia el modelo** (cola / semáforo): un solo modelo atiende peor en paralelo; evita saturar RAM.
4. **Motor eco como filtro previo:** si una regla clasifica con certeza, no se invoca al modelo.

## 3. Respaldo y restauración (Semana 5)

Conteo antes del desastre: COMPLETAR · tras `TRUNCATE`: 0 · tras restaurar: COMPLETAR (debe coincidir con el primero).

## 4. Propuesta de escalamiento (Transferencia)

> Responder con base en lo que **realmente** encuentren al desplegar en el servidor del curso. Borrador:

**Diferencias entre despliegue local y remoto.** (COMPLETAR con lo observado.) Puntos a revisar: *rutas* (usuario y carpeta
distintos), *puertos* (puerto asignado por equipo en lugar de 8000), *secretos* (el `.env` se crea a mano en el servidor, no
viaja con el repositorio), *permisos* (usuario sin sudo, pertenencia al grupo docker) y *disponibilidad del modelo*
(Ollama puede no estar instalado o no escuchar en `0.0.0.0`; en ese caso solo funciona el motor eco).

**Qué moverían a la nube y qué mantendrían.** Mover: PostgreSQL a un servicio administrado (respaldos, alta disponibilidad,
parches) y la API a un servicio de contenedores con balanceador. Mantener (o aislar): el modelo en una máquina propia con GPU
si hay requisitos de privacidad o costo predecible; el motor eco junto a la API por ser gratuito y sin estado.

**Mil peticiones por minuto.** Son ≈17 peticiones/s. Un modelo pequeño en CPU tarda segundos por inferencia, por lo que no
alcanza: se requeriría un servidor de inferencia con GPU (o varias réplicas) tras una cola, más caché y el filtro eco para reducir
las llamadas al modelo. El costo pasa de ~0 (hardware propio) a pagar por hora de GPU o por réplica, además de tráfico y base de
datos administrada; conviene medir cuántas peticiones resuelve el eco para dimensionar solo lo necesario.

**Disponibilidad y conservación de datos.** Réplicas de la API detrás de un balanceador con el `/health` como sonda; BD con
réplica y failover; respaldos automáticos diarios con restauración probada y copia en otra ubicación; volúmenes persistentes.

**Protección de datos personales (Ley 1581 de 2012).** El campo `entrada` puede contener datos personales (nombres, correos,
rutas con usuario) escritos por los usuarios. Aplica: obtener **autorización** y dar **aviso de privacidad** con la finalidad
del tratamiento; recolectar solo lo necesario (**principio de finalidad y minimización**); proteger con medidas de
**seguridad** (roles mínimos, cifrado en tránsito y en reposo, control de acceso); definir **retención** y permitir
consulta, actualización y supresión por el titular; designar responsable del tratamiento y, si procede, **registrar la base
de datos** ante la SIC. Opción técnica: anonimizar o enmascarar el texto antes de guardarlo.
