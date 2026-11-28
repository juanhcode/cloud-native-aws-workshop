# Cloud Native en AWS: Diseña y construye tu primera arquitectura

Workshop práctico del **AWS Student Builder Group – Universidad del Valle** · Sede Villa Campestre, Tuluá · 28 de noviembre de 2026.

Construirás y desplegarás `cloud-native-demo` con **Amazon ECR + Amazon ECS + AWS Fargate**, todo desde **AWS CloudShell**, sin instalar nada en tu computador.

![Arquitectura del laboratorio](architecture/diagrams/01-lab-architecture.png)

## Empieza aquí

En la consola de AWS, selecciona la región **us-east-1** y abre **CloudShell** (icono `>_`):

```bash
git clone https://github.com/juanhcode/cloud-native-aws-workshop.git
cd cloud-native-aws-workshop
source workshop.env
./scripts/01-preflight.sh
```

Después sigue el tutorial paso a paso: **[docs/workshop-guide.md](docs/workshop-guide.md)**.

## Contenido

| Carpeta / archivo | Qué contiene |
|---|---|
| `application/` | App Node.js/Express (`/`, `/health`, `/info`), `Dockerfile` y `.dockerignore` |
| `scripts/` | `01`–`10`: preflight, ECR, build/push, IAM, clúster, task definition, servicio, verificación, troubleshooting y limpieza. Son idempotentes. |
| `workshop.env` | Variables del laboratorio para la terminal interactiva |
| `task-definition/` | Plantilla de la Task Definition (Fargate, awsvpc, health check, awslogs) |
| `iam/` | Política de confianza del Task Execution Role |
| `architecture/` | Diagramas Mermaid (`.mmd`), draw.io editable con iconos AWS y PNG |
| `docs/` | Guía del laboratorio, guía del instructor, conceptos, ECS vs. EKS, Fargate, troubleshooting, limpieza y novedades 2026 |
| `evidence/` | Salidas reales de las pruebas (Account ID enmascarado) |
| `build/buildspec.yml` | Alternativa con CodeBuild, **no necesaria y no probada** (Docker funciona en CloudShell) |

## Los scripts en una línea

```bash
source workshop.env
for s in 02 03 04 05 06 07 08; do ./scripts/$s-*.sh || break; done   # en la prueba real: ~3 minutos
./scripts/10-cleanup.sh                                             # pide escribir ELIMINAR
```

## Costo

Menos de **USD 0,05** si eliminas los recursos el mismo día. Si los olvidas, la tarea Fargate y su IP pública cuestan unos USD 0,40 al día. Detalle en [docs/workshop-guide.md#costos](docs/workshop-guide.md#costos).

## Estado de las pruebas

Todo se probó en una cuenta real (us-east-1) el 28 de noviembre de 2026, tanto desde AWS CLI local como desde **AWS CloudShell** (Docker Engine 25.0, AWS CLI 2.41). Ver [`evidence/README.md`](evidence/README.md).

## Seguridad
- No hay credenciales en el repositorio: CloudShell usa la identidad de la consola.
- El Security Group abre **solo TCP 8080**. `0.0.0.0/0` se usa únicamente en el laboratorio.
- Se crea un solo rol de IAM con la política administrada `AmazonECSTaskExecutionRolePolicy`. No hay Task Role.
- El contenedor se ejecuta como usuario `node`, no como root.

Licencia: MIT.
