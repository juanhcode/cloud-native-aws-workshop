# Evidencias de las pruebas (28 de noviembre de 2026, us-east-1)

Account ID e identidad enmascarados (`<ACCOUNT_ID>`, `<IAM_USER>`). Las IP públicas eran efímeras.

| # | Prueba | Entorno | Resultado |
|---|---|---|---|
| 1 | App local: `/`, `/health`, `/info` | macOS, Node 22 | ✅ HTTP 200 |
| 2 | Scripts 01→08 (creación desde cero) | AWS CLI local, perfil del instructor | ✅ Ver `local-run/*.log` |
| 3 | Hallazgo: `create-cluster` falló con *Unable to assume the service linked role* (cuenta sin uso previo de ECS) | AWS CLI local | ✔ Corregido: `04-create-iam.sh` y el paso C1 crean `AWSServiceRoleForECS`. La rama de creación no se pudo volver a probar porque el rol ya existe en la cuenta. |
| 4 | Docker en CloudShell (`docker build` real) | CloudShell: AWS CLI 2.41.0, Docker 25.0.14/25.0.18, x86_64, 974 MB en `$HOME` y 9,6 GB efímeros | ✅ CodeBuild no es necesario |
| 5 | Scripts 02→08 con `IMAGE_TAG=v2` sobre recursos existentes (idempotencia + rolling deployment) | CloudShell | ✅ 2 min 48 s; reutilizó todo; `cndemo-task:2` RUNNING; HTTP 200 |
| 6 | `10-cleanup.sh` | CloudShell | ✅ 1 min 45 s; eliminó servicio, task definitions, clúster, SG, ECR, log group y rol; la VPC no se tocó |
| 7 | **Guía literal** (`guide-commands.sh` = bloques `bash` de las Partes A–F) desde cero, con un clon nuevo | CloudShell | ✅ 1 min 33 s; 31 bloques; 0 errores (`!!! ERROR` = 0, `An error occurred` = 0) |
| 8 | **Solo los comandos de las diapositivas 12–18** (`slides-commands.sh`, extraído del PPTX), desde cero: limpieza previa, clon borrado y caché de Docker vacía (`docker system prune -af`) | CloudShell | ✅ 1 min 49 s; 0 errores (`!!! ERROR` = 0, `An error occurred` = 0); `cndemo-task:4` RUNNING/HEALTHY; `/health` ok; GET / → 200; logs en CloudWatch |
| 9 | Estado final | AWS CLI | ✅ `RUNNING` / `HEALTHY` / rollout `COMPLETED`; `/health` → `{"status":"ok"}`; logs en `/ecs/cndemo` |

Tiempos observados: servicio estable en ~60 s; build en CloudShell ~1 min (sin caché).

**Sin probar:** `build/buildspec.yml` (alternativa CodeBuild, no necesaria) y la creación del rol vinculado en una cuenta completamente nueva (ver la fila 3).
