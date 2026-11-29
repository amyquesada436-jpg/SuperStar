# Clasificador de mensajes de commit

Servicio de inferencia que recibe el texto de un mensaje de commit y lo clasifica
como `feat`, `fix`, `docs`, `test`, `chore` o `refactor`. Usa un LLM local (Ollama)
o un motor `eco` por reglas, expone una API REST con FastAPI, registra cada
petición en PostgreSQL y se despliega con Docker Compose. Un pipeline de
GitHub Actions valida estilo, pruebas y construcción de la imagen.

## Integrantes, roles y perfil de hardware

| Integrante | Rol | Responsabilidad principal | Perfil de hardware |
|---|---|---|---|
| Amy Yireth Lozano Quesada | Infraestructura y repositorio (DevOps) | Crea el repositorio y agrega colaboradores; `setup.sh`, `diagnostico.sh`, Dockerfile, Docker Compose, pipeline de CI, ramas/PR y release `v1.0.0` (AA1 y AA3) | 
| Jesus David Ariza Murcia | Backend y base de datos | API FastAPI, motores eco y Ollama, PostgreSQL con rol `app_ia` de privilegios mínimos, variables de entorno y seguridad (AA2) 
| Maria Camila Gonzales | Pruebas, operación y documentación | Pruebas funcionales, de acceso y de carga (k6), caracterización del modelo, respaldo y restauración, manual técnico, informe técnico y video (AA4 y AA5)

**Trabajo en equipo:** cada integrante hace commits en su área con Conventional Commits; todo cambio pasa por
pull request y lo revisa un compañero distinto del autor (Amy revisa a Jesus, Jesus revisa a Maria Camila,
Maria Camila revisa a Amy). Todos participan en el video de demostración y en la verificación final
clonando el repositorio desde cero.

## Requisitos mínimos

- 4 GB de RAM, 15 GB libres en disco, virtualización habilitada.
- Windows 10 versión 2004 o superior (con WSL2 + Ubuntu 24.04) o Linux.
- Docker Engine y Docker Compose, Git. Ollama solo si usará el motor `ollama`.

## Instalación paso a paso

```bash
# 1) Clonar
git clone git@github.com:USUARIO/clasificador-commits-equipo.git
cd clasificador-commits-equipo

# 2) (Solo primera vez en una máquina nueva) instalar Docker, Git y Ollama
./setup.sh
# cierre y reabra la terminal

# 3) (Opcional, motor ollama) configurar Ollama según su perfil y bajar el modelo
./scripts/configurar_ollama.sh C        # A, B o C
ollama pull gemma3:270m                 # qwen2.5:0.5b (B) | qwen2.5-coder:1.5b (A)

# 4) Variables de entorno
cp .env.example .env
nano .env      # ajuste MODELO_OLLAMA a su perfil; cambie las claves si despliega fuera de su equipo

# 5) Levantar la solución con un solo comando
docker compose up -d --build
```

## Cómo verificar que funciona

```bash
docker compose ps                       # db y api en estado running/healthy
curl http://localhost:8000/health       # {"estado":"ok","base_datos":"ok"}

curl -X POST http://localhost:8000/clasificar \
  -H "Content-Type: application/json" \
  -d '{"texto":"corrige el error de conexion","motor":"eco"}'

curl "http://localhost:8000/inferencias?limite=5"
```

También puede usar la documentación interactiva: <http://localhost:8000/docs>.

Pruebas automatizadas (con la base de datos levantada):

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
set -a; source .env; set +a; export DB_HOST=localhost
pytest -v
```

## Solución de problemas

> **Equipo: reemplacen esta tabla por al menos cinco errores REALES que les ocurrieron.**
> Los siguientes son los más probables; borren los que no les pasaron.

| Error | Causa | Solución |
|---|---|---|
| `permission denied ... docker daemon socket` | No reabrió la terminal tras `usermod -aG docker` | Cerrar y reabrir la terminal |
| `port is already allocated` | Otro contenedor usa el 5432/8000 | `docker ps` y `docker rm -f <nombre>` |
| `FATAL: password authentication failed` | Clave distinta entre `.env` y `db/init.sql` | Alinearlas y `docker compose down -v` |
| API 502 con motor `ollama` | Ollama no escucha en 0.0.0.0 o falta el modelo | `./scripts/configurar_ollama.sh <perfil>` y `ollama pull <modelo>` |
| CI falla en `ruff` | Errores de estilo | `ruff check app/ tests/ --fix` |

## Video de demostración

_Enlace: pendiente_

## Documentación

- [Manual técnico](docs/manual-tecnico.md)
- [Informe técnico](docs/informe-tecnico.md)
