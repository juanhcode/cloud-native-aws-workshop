# Laboratorio: Cloud Native en AWS — Diseña y construye tu primera arquitectura

**AWS Student Builder Group – Universidad del Valle** · Sede Villa Campestre, Tuluá · 28 de noviembre de 2026

| | |
|---|---|
| **Duración del laboratorio** | ~60 minutos |
| **Nivel** | Intermedio (se asume que ya conoces Docker y los contenedores) |
| **Entorno** | AWS CloudShell (no necesitas instalar nada en tu computador) |
| **Región** | `us-east-1` (Norte de Virginia) |
| **Costo estimado** | < USD 0,05 si eliminas los recursos el mismo día (ver [Costos](#costos)) |

## Lo que vas a construir

```text
Tu código ──docker build──▶ Imagen ──docker push──▶ Amazon ECR
                                                        │  (pull con el Task Execution Role)
                                                        ▼
Internet ──TCP 8080──▶ Security Group ──▶ ENI con IP pública ──▶ Tarea Fargate (cloud-native-demo)
                                                        ▲               │ logs (awslogs)
                                   ECS Service (desired=1) ── Cluster   ▼
                                                                  CloudWatch Logs
```

Recursos que crearás (todos con el prefijo `cndemo-` y la etiqueta `Project=CloudNativeWorkshop`):

| Recurso | Nombre |
|---|---|
| Repositorio de Amazon ECR | `cndemo-app` |
| Rol de IAM (Task Execution Role) | `cndemo-ecs-task-execution-role` |
| Clúster de Amazon ECS | `cndemo-cluster` |
| Log group de CloudWatch | `/ecs/cndemo` |
| Task Definition | `cndemo-task` |
| Security Group | `cndemo-sg` |
| ECS Service (Fargate) | `cndemo-service` |

> **Dos formas de avanzar.** Cada paso muestra los **comandos completos** para que entiendas qué ocurre. Al final de cada parte hay un **atajo** (`./scripts/0X-*.sh`) que ejecuta exactamente lo mismo de forma idempotente. Si te quedas atrás, usa el atajo y continúa con el grupo.

> **Convención:** los bloques `bash` se copian y pegan en CloudShell. Los bloques `text` muestran salidas de ejemplo (tus IDs serán distintos).

---

## Parte A. Preparación

### A1. Abrir AWS CloudShell

**Objetivo:** tener una terminal Linux con AWS CLI y Docker ya autenticada con tu identidad.

**Explicación:** CloudShell es una terminal en el navegador que hereda las credenciales con las que iniciaste sesión en la consola. Trae AWS CLI v2, Docker, git, Python y jq. Tiene **1 GB persistente** en `$HOME` (se conserva entre sesiones) y el resto del disco es efímero. La sesión se cierra tras unos **20–30 minutos sin actividad**; tus archivos en `$HOME` siguen ahí, pero las variables de entorno se pierden.

**Pasos:**
1. Inicia sesión en la [consola de AWS](https://console.aws.amazon.com/).
2. Arriba a la derecha selecciona la región **Estados Unidos (Norte de Virginia) us-east-1**.
3. Haz clic en el icono de terminal `>_` de la barra superior (o busca "CloudShell").
4. Espera a que aparezca el prompt `~ $`.

> **Buena práctica:** usa un usuario de IAM o de IAM Identity Center, no el usuario raíz de la cuenta.

### A2. Verificar identidad, región y herramientas

```bash
aws sts get-caller-identity
echo "Región: $AWS_REGION"
aws --version
docker version --format 'Docker client={{.Client.Version}} engine={{.Server.Version}}'
```

| Parámetro | Significado |
|---|---|
| `sts get-caller-identity` | Devuelve la cuenta y la identidad (ARN) con la que trabajas. No requiere permisos especiales. |
| `$AWS_REGION` | Variable que CloudShell define según la región elegida en la consola. |

**Resultado esperado:**

```text
{
    "UserId": "AIDA...",
    "Account": "123456789012",
    "Arn": "arn:aws:iam::123456789012:user/tu-usuario"
}
Región: us-east-1
aws-cli/2.x ...
Docker client=25.0.x engine=25.0.x
```

**Cómo comprobar:** la cuenta es la tuya y la región es `us-east-1`.

| Error frecuente | Solución |
|---|---|
| `Región:` vacío | Cambia la región en el selector de la consola y abre una nueva pestaña de CloudShell. Mientras tanto: `export AWS_REGION=us-east-1`. |
| `Cannot connect to the Docker daemon` | Cierra la pestaña de CloudShell y abre una nueva (Acciones → Reiniciar). Docker no está disponible en entornos de CloudShell dentro de una VPC: usa el entorno estándar. |

### A3. Clonar el repositorio

```bash
cd ~
git clone https://github.com/juanhcode/cloud-native-aws-workshop.git
cd cloud-native-aws-workshop
ls
```

**Resultado esperado:** ves las carpetas `application/`, `scripts/`, `task-definition/`, `docs/` e `iam/`, entre otras.

| Error frecuente | Solución |
|---|---|
| `destination path ... already exists` | Ya lo clonaste en una sesión anterior: `cd ~/cloud-native-aws-workshop && git pull` |

### A4. Definir variables

**Objetivo:** que todos los comandos usen los mismos nombres y no tengas que escribir IDs a mano.

```bash
source workshop.env
```

**Resultado esperado:**

```text
Cuenta:  123456789012
Región:  us-east-1
VPC:     vpc-0abc...
Imagen:  123456789012.dkr.ecr.us-east-1.amazonaws.com/cndemo-app:v1
```

> ⚠️ Si CloudShell se reinicia por inactividad, entra de nuevo con `cd ~/cloud-native-aws-workshop && source workshop.env`.

| Error frecuente | Solución |
|---|---|
| `VPC: None` | Tu cuenta no tiene VPC por defecto en esta región. Créala con `aws ec2 create-default-vpc` y vuelve a ejecutar `source workshop.env`. |

### A5. Verificar el entorno (preflight)

```bash
./scripts/01-preflight.sh
```

Este script **no crea nada**. Comprueba la identidad, la región, Docker, la VPC por defecto, su Internet Gateway, las subredes públicas y que Fargate esté disponible. Termina con `[OK] Preflight completo`.

**Permisos necesarios** para todo el laboratorio: `ecr:*` sobre el repositorio, `ecs:*`, `logs:CreateLogGroup/PutRetentionPolicy/FilterLogEvents`, `ec2:Describe*`, `ec2:CreateSecurityGroup`, `ec2:AuthorizeSecurityGroupIngress`, `ec2:CreateTags`, `iam:CreateRole`, `iam:AttachRolePolicy`, `iam:PassRole`, `iam:GetRole`, `iam:TagRole` e `iam:CreateServiceLinkedRole`. Un usuario con `AdministratorAccess` en su propia cuenta los tiene todos.

---

## Parte B. Amazon ECR: publicar la imagen

### B1. Crear el repositorio

**Objetivo:** tener un registro privado de imágenes en tu cuenta.

**Explicación:** Amazon ECR es un registro de contenedores administrado, integrado con IAM. ECS descarga las imágenes desde aquí usando el Task Execution Role (Parte C).

```bash
aws ecr create-repository \
  --repository-name "$ECR_REPO" \
  --image-scanning-configuration scanOnPush=true \
  --image-tag-mutability MUTABLE \
  --tags Key=Project,Value=CloudNativeWorkshop Key=Environment,Value=workshop
```

| Parámetro | Significado |
|---|---|
| `--repository-name` | Nombre del repositorio (`cndemo-app`). |
| `--image-scanning-configuration scanOnPush=true` | Escaneo básico de vulnerabilidades (CVE) cada vez que publicas. |
| `--image-tag-mutability MUTABLE` | Permite volver a publicar el mismo tag. En producción se recomienda `IMMUTABLE`. |
| `--tags` | Etiquetas para identificar y limpiar los recursos del workshop. |

**Política de ciclo de vida** (opcional pero recomendable): conserva solo las 5 imágenes más recientes.

```bash
aws ecr put-lifecycle-policy --repository-name "$ECR_REPO" \
  --lifecycle-policy-text '{"rules":[{"rulePriority":1,"description":"Conservar 5 imagenes","selection":{"tagStatus":"any","countType":"imageCountMoreThan","countNumber":5},"action":{"type":"expire"}}]}'
```

### B2. Consultar la URI del repositorio

```bash
aws ecr describe-repositories --repository-names "$ECR_REPO" \
  --query 'repositories[0].repositoryUri' --output text
```

**Resultado esperado:** `123456789012.dkr.ecr.us-east-1.amazonaws.com/cndemo-app`. Es el mismo valor que `$REGISTRY/$ECR_REPO`.

| Error frecuente | Solución |
|---|---|
| `RepositoryAlreadyExistsException` | Ya existe (lo creaste antes): continúa. |
| `AccessDeniedException` | A tu identidad le faltan permisos de ECR. Revisa A5. |

### B3. Construir la imagen

**Explicación:** la imagen parte de `public.ecr.aws/docker/library/node:22-alpine`, el *mirror* oficial de Docker Hub en ECR Public. Así evitamos los límites de descargas anónimas de Docker Hub cuando 30 personas construyen a la vez. La aplicación corre con el usuario `node` (no root) y escucha en el puerto **8080**.

```bash
docker build --platform linux/amd64 -t cloud-native-demo:$IMAGE_TAG application/
```

| Parámetro | Significado |
|---|---|
| `--platform linux/amd64` | Arquitectura x86_64, la misma que declara la Task Definition. En CloudShell es la arquitectura nativa. |
| `-t cloud-native-demo:v1` | Nombre y tag locales. |
| `application/` | Contexto de construcción (donde está el `Dockerfile`). |

**Resultado esperado:** termina con `naming to docker.io/library/cloud-native-demo:v1`. Para comprobarlo:

```bash
docker images cloud-native-demo
```

### B4. Autenticarse contra ECR

```bash
aws ecr get-login-password --region "$AWS_REGION" \
  | docker login --username AWS --password-stdin "$REGISTRY"
```

**Explicación:** `get-login-password` genera un token temporal (válido 12 horas) a partir de tu identidad de IAM. Se pasa por `stdin` para que nunca quede en el historial de la terminal. El usuario siempre es `AWS`.

**Resultado esperado:** `Login Succeeded`.

| Error frecuente | Solución |
|---|---|
| `no basic auth credentials` al hacer push | El login expiró o se hizo contra otra región: repite B4. |
| `Error saving credentials` | Inofensivo en CloudShell; si el push falla, repite el login. |

### B5. Etiquetar y publicar

```bash
docker tag cloud-native-demo:$IMAGE_TAG "$IMAGE_URI"
docker push "$IMAGE_URI"
```

**Explicación:** el tag completo (`registro/repositorio:tag`) le dice a Docker a qué registro enviar la imagen. Solo se suben las capas que ECR todavía no tiene.

**Resultado esperado:** `v1: digest: sha256:... size: 1991`

### B6. Verificar la imagen publicada

```bash
aws ecr describe-images --repository-name "$ECR_REPO" \
  --query 'imageDetails[].{Tag:imageTags[0],Bytes:imageSizeInBytes,Publicada:imagePushedAt}' --output table
```

**Resultado esperado:** una fila con el tag `v1` y unos 62 MB (tamaño comprimido).

> **Atajo Parte B:** `./scripts/02-create-ecr.sh && ./scripts/03-build-and-push.sh`

---

## Parte C. IAM: roles y permisos

### Task Execution Role vs. Task Role

| | **Task Execution Role** | **Task Role** |
|---|---|---|
| ¿Quién lo usa? | El **agente de ECS/Fargate** (la plataforma) | **Tu código**, dentro del contenedor |
| ¿Para qué? | Descargar la imagen de ECR, escribir logs en CloudWatch y leer secretos al arrancar | Llamar APIs de AWS: S3, DynamoDB, SQS... |
| ¿Lo necesitamos hoy? | **Sí** | **No**: `cloud-native-demo` no llama a ninguna API de AWS |

Principio de mínimo privilegio: no crear un rol que nadie necesita y no conceder `AdministratorAccess` a una tarea.

### C1. Asegurar el rol vinculado al servicio ECS

```bash
aws iam get-role --role-name AWSServiceRoleForECS --query Role.Arn --output text \
  || aws iam create-service-linked-role --aws-service-name ecs.amazonaws.com
```

**Explicación:** ECS usa `AWSServiceRoleForECS` para crear interfaces de red (ENI) en tu VPC. En una cuenta que **nunca ha usado ECS** este rol aún no existe, y crear el clúster falla con `Unable to assume the service linked role`. Este error lo vimos en la prueba real del laboratorio. El comando lo crea solo si falta.

**Resultado esperado:** el ARN del rol. Si aparece `NoSuchEntity` seguido de la creación del rol, también es correcto.

### C2. Crear el Task Execution Role

La política de confianza (`iam/ecs-tasks-trust-policy.json`) permite que **solo** el servicio `ecs-tasks.amazonaws.com` asuma el rol:

```bash
cat iam/ecs-tasks-trust-policy.json
aws iam create-role \
  --role-name "$EXEC_ROLE_NAME" \
  --assume-role-policy-document file://iam/ecs-tasks-trust-policy.json \
  --tags Key=Project,Value=CloudNativeWorkshop Key=Environment,Value=workshop
```

### C3. Asociar la política administrada

```bash
aws iam attach-role-policy --role-name "$EXEC_ROLE_NAME" \
  --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy
```

`AmazonECSTaskExecutionRolePolicy` concede exactamente `ecr:GetAuthorizationToken`, `ecr:BatchCheckLayerAvailability`, `ecr:GetDownloadUrlForLayer`, `ecr:BatchGetImage`, `logs:CreateLogStream` y `logs:PutLogEvents`. Nada más.

### C4. Verificar

```bash
aws iam list-attached-role-policies --role-name "$EXEC_ROLE_NAME" --output table
export EXEC_ROLE_ARN=$(aws iam get-role --role-name "$EXEC_ROLE_NAME" --query Role.Arn --output text)
echo "$EXEC_ROLE_ARN"
```

| Error frecuente | Solución |
|---|---|
| `EntityAlreadyExists` | El rol ya existe: continúa con C3 (es idempotente). |
| `MalformedPolicyDocument` | Ejecuta el comando desde la raíz del repositorio (la ruta `file://iam/...` es relativa). |

> **Atajo Parte C:** `./scripts/04-create-iam.sh`

---

## Parte D. Amazon ECS: clúster y Task Definition

### D1. Crear el clúster

```bash
aws ecs create-cluster \
  --cluster-name "$CLUSTER_NAME" \
  --capacity-providers FARGATE FARGATE_SPOT \
  --default-capacity-provider-strategy capacityProvider=FARGATE,weight=1 \
  --tags key=Project,value=CloudNativeWorkshop key=Environment,value=workshop
```

| Parámetro | Significado |
|---|---|
| `--capacity-providers` | Dónde puede correr el clúster: Fargate (bajo demanda) y Fargate Spot (hasta un 70 % más barato, interrumpible). |
| `--default-capacity-provider-strategy` | Por defecto se usa FARGATE. |
| `--tags key=...,value=...` | Ojo: en ECS las claves van **en minúsculas** (`key`/`value`), a diferencia de ECR e IAM. |

Con Fargate el clúster **no tiene servidores**: es una agrupación lógica de servicios y tareas, y no cuesta nada.

### D2. Crear el log group

```bash
aws logs create-log-group --log-group-name "$LOG_GROUP" --tags Project=CloudNativeWorkshop,Environment=workshop
aws logs put-retention-policy --log-group-name "$LOG_GROUP" --retention-in-days 1
```

El driver `awslogs` **no crea el log group** por su cuenta. Si no existe, la tarea se detiene con `ResourceNotFoundException`.

**Verificar:**

```bash
aws ecs describe-clusters --clusters "$CLUSTER_NAME" --query 'clusters[0].[clusterName,status]' --output text
```

Debe mostrar `cndemo-cluster  ACTIVE`.

| Error frecuente | Solución |
|---|---|
| `Unable to assume the service linked role` | Ejecuta C1, espera 10 segundos y repite D1. |

### D3. Revisar la plantilla de la Task Definition

```bash
cat task-definition/task-definition.json
```

Puntos clave:

| Campo | Valor | Por qué |
|---|---|---|
| `requiresCompatibilities` | `FARGATE` | Se validan las reglas de Fargate. |
| `networkMode` | `awsvpc` | Obligatorio en Fargate: cada tarea tiene **su propia ENI e IP**. |
| `cpu` / `memory` | `256` / `512` | 0,25 vCPU y 0,5 GB: la combinación mínima de Fargate. |
| `runtimePlatform.cpuArchitecture` | `X86_64` | Debe coincidir con la imagen construida. |
| `executionRoleArn` | Rol de la Parte C | Permite descargar la imagen y escribir logs. |
| `portMappings.containerPort` | `8080` | Puerto en el que escucha la app. Con `awsvpc` no hay hostPort distinto. |
| `healthCheck` | `wget .../health` | ECS marca el contenedor como `HEALTHY` o `UNHEALTHY`. |
| `logConfiguration` | `awslogs` → `/ecs/cndemo` | stdout/stderr del contenedor terminan en CloudWatch. |

### D4. Generar y registrar la Task Definition

```bash
export EXEC_ROLE_ARN=$(aws iam get-role --role-name "$EXEC_ROLE_NAME" --query Role.Arn --output text)
sed -e "s|__TASK_FAMILY__|$TASK_FAMILY|g" \
    -e "s|__TASK_CPU__|256|g" \
    -e "s|__TASK_MEMORY__|512|g" \
    -e "s|__EXEC_ROLE_ARN__|$EXEC_ROLE_ARN|g" \
    -e "s|__CONTAINER_NAME__|$CONTAINER_NAME|g" \
    -e "s|__IMAGE_URI__|$IMAGE_URI|g" \
    -e "s|__CONTAINER_PORT__|$CONTAINER_PORT|g" \
    -e "s|__IMAGE_TAG__|$IMAGE_TAG|g" \
    -e "s|__LOG_GROUP__|$LOG_GROUP|g" \
    -e "s|__AWS_REGION__|$AWS_REGION|g" \
    task-definition/task-definition.json > task-definition/task-definition.rendered.json

python3 -m json.tool task-definition/task-definition.rendered.json > /dev/null && echo "JSON válido"

aws ecs register-task-definition \
  --cli-input-json file://task-definition/task-definition.rendered.json \
  --query 'taskDefinition.[family,revision,status]' --output text
```

**Resultado esperado:** `cndemo-task  1  ACTIVE`. Cada registro crea una **revisión inmutable** nueva (`:1`, `:2`...). Así funcionan los despliegues y los rollbacks en ECS.

| Error frecuente | Solución |
|---|---|
| `Invalid 'cpu' setting for task` | Combinación de CPU y memoria no válida en Fargate. 256 CPU admite 512, 1024 o 2048 MB. |
| `Role is not valid` | `$EXEC_ROLE_ARN` está vacío: repite C4. |

> **Atajo Parte D:** `./scripts/05-create-ecs-cluster.sh && ./scripts/06-register-task-definition.sh`

---

## Parte E. AWS Fargate: red y servicio

### E1. Identificar las subredes

```bash
export SUBNETS=$(aws ec2 describe-subnets \
  --filters Name=vpc-id,Values=$VPC_ID Name=default-for-az,Values=true \
  --query 'Subnets[?AvailabilityZoneId!=`use1-az3`] | sort_by(@,&AvailabilityZone)[:2].SubnetId' \
  --output text | tr '\t' ',')
echo "$SUBNETS"
```

**Explicación:** usamos dos subredes **públicas** de la VPC por defecto, en dos zonas de disponibilidad (AZ). Son públicas porque su tabla de rutas envía `0.0.0.0/0` a un Internet Gateway y asignan IP pública automáticamente. La tarea necesita IP pública por dos motivos: para que tú la visites y para que Fargate descargue la imagen de ECR sin un NAT Gateway (que cuesta unos USD 32 al mes). Excluimos la AZ `use1-az3`, que tiene capacidad limitada en us-east-1.

**Resultado esperado:** `subnet-aaa,subnet-bbb`

### E2. Crear el Security Group

```bash
export SG_ID=$(aws ec2 create-security-group \
  --group-name "$SG_NAME" \
  --description "Workshop Cloud Native - acceso HTTP a cloud-native-demo" \
  --vpc-id "$VPC_ID" \
  --tag-specifications 'ResourceType=security-group,Tags=[{Key=Name,Value=cndemo-sg},{Key=Project,Value=CloudNativeWorkshop},{Key=Environment,Value=workshop}]' \
  --query GroupId --output text)
echo "$SG_ID"

aws ec2 authorize-security-group-ingress --group-id "$SG_ID" \
  --protocol tcp --port "$CONTAINER_PORT" --cidr 0.0.0.0/0
```

| Parámetro | Significado |
|---|---|
| `--port 8080` | **Solo** abrimos el puerto de la app. No hay SSH (Fargate no tiene servidores que administrar). |
| `--cidr 0.0.0.0/0` | Cualquier IP. Es aceptable en un laboratorio de corta duración. En producción el tráfico entra por un ALB y el SG de la tarea solo acepta tráfico del SG del ALB. |

La regla de **salida** por defecto permite todo, y la tarea la necesita para llegar a ECR y CloudWatch.

Si el Security Group ya existe, recupera su ID:

```bash
export SG_ID=$(aws ec2 describe-security-groups --filters Name=vpc-id,Values=$VPC_ID Name=group-name,Values=$SG_NAME --query 'SecurityGroups[0].GroupId' --output text)
```

### E3. Crear el ECS Service

```bash
aws ecs create-service \
  --cluster "$CLUSTER_NAME" \
  --service-name "$SERVICE_NAME" \
  --task-definition "$TASK_FAMILY" \
  --desired-count 1 \
  --launch-type FARGATE \
  --platform-version LATEST \
  --network-configuration "awsvpcConfiguration={subnets=[$SUBNETS],securityGroups=[$SG_ID],assignPublicIp=ENABLED}" \
  --deployment-configuration "deploymentCircuitBreaker={enable=true,rollback=true},maximumPercent=200,minimumHealthyPercent=100" \
  --enable-ecs-managed-tags --propagate-tags SERVICE \
  --tags key=Project,value=CloudNativeWorkshop key=Environment,value=workshop \
  --query 'service.[serviceName,status,desiredCount]' --output text
```

| Parámetro | Significado |
|---|---|
| `--task-definition cndemo-task` | Sin `:revisión` se usa la última revisión ACTIVE. |
| `--desired-count 1` | ECS mantiene **siempre** 1 tarea. Si muere, la reemplaza (autorreparación). |
| `--launch-type FARGATE` | Sin instancias EC2 que administrar. |
| `assignPublicIp=ENABLED` | La ENI de la tarea recibe una IP pública. |
| `deploymentCircuitBreaker` | Si las tareas nuevas fallan repetidamente, ECS **revierte** a la revisión anterior. |
| `maximumPercent=200,minimumHealthyPercent=100` | Despliegue progresivo: primero arranca la tarea nueva y luego detiene la vieja. |
| `--propagate-tags SERVICE` | Las tareas heredan las etiquetas del servicio. |

### E4. Esperar a que el servicio sea estable

```bash
aws ecs wait services-stable --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" && echo "Servicio estable"
```

Este comando consulta el estado cada 15 segundos (hasta 10 minutos). En la prueba real tardó **unos 60 segundos**. Mientras esperas, abre **ECS → Clusters → cndemo-cluster → Tasks** en la consola y observa la transición `PROVISIONING → PENDING → ACTIVATING → RUNNING`.

| Error frecuente | Solución |
|---|---|
| `Waiter ServicesStable failed: Max attempts exceeded` | Ve a la Parte G (`./scripts/09-troubleshooting.sh`). |
| `InvalidParameterException: Creation of service was not idempotent` | El servicio ya existe con otra configuración. Usa `./scripts/07-create-service.sh`, que lo actualiza. |

> **Atajo Parte E:** `./scripts/07-create-service.sh` (crea el SG, la regla y el servicio, y espera a que sea estable; si el servicio ya existe, despliega la última revisión).

---

## Parte F. Validación

### F1. Estado del servicio

```bash
aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" \
  --query 'services[0].{Estado:status,Deseadas:desiredCount,Corriendo:runningCount,Pendientes:pendingCount,Rollout:deployments[0].rolloutState}' --output table
```

**Esperado:** `Estado=ACTIVE`, `Deseadas=1`, `Corriendo=1`, `Pendientes=0` y `Rollout=COMPLETED` (puede tardar unos minutos más en pasar de `IN_PROGRESS` a `COMPLETED`).

### F2. Estado de la tarea

```bash
export TASK_ARN=$(aws ecs list-tasks --cluster "$CLUSTER_NAME" --service-name "$SERVICE_NAME" --query 'taskArns[0]' --output text)
aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks "$TASK_ARN" \
  --query 'tasks[0].{Estado:lastStatus,Salud:healthStatus,AZ:availabilityZone}' --output table
```

**Esperado:** `Estado=RUNNING` y `Salud=HEALTHY`. Durante los primeros 15–30 segundos la salud puede aparecer como `UNKNOWN`, mientras corre el primer health check.

### F3. Obtener la IP pública

```bash
export ENI_ID=$(aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks "$TASK_ARN" \
  --query "tasks[0].attachments[0].details[?name=='networkInterfaceId'].value | [0]" --output text)
export PUBLIC_IP=$(aws ec2 describe-network-interfaces --network-interface-ids "$ENI_ID" \
  --query 'NetworkInterfaces[0].Association.PublicIp' --output text)
echo "http://$PUBLIC_IP:$CONTAINER_PORT"
```

**Explicación:** ECS no expone directamente la IP pública. La tarea tiene una ENI y la IP pública es una propiedad de esa ENI en EC2. **La IP cambia cada vez que la tarea se reemplaza**: esta es una de las razones para poner un Application Load Balancer en producción.

### F4. Probar la aplicación y `/health`

```bash
curl -s "http://$PUBLIC_IP:$CONTAINER_PORT/health"; echo
curl -s "http://$PUBLIC_IP:$CONTAINER_PORT/info" | python3 -m json.tool
```

**Esperado:**

```text
{"status":"ok","uptimeSeconds":19}
{
    "app": "cloud-native-demo",
    "runtime": "Amazon ECS on AWS Fargate",
    "platform": "linux/x64",
    "ecs": { "family": "cndemo-task:1", "availabilityZone": "us-east-1a", "launchType": "FARGATE", "cpu": 0.25, "memoryMiB": 512, ... }
}
```

La aplicación lee el **Task Metadata Endpoint v4** que Fargate inyecta en el contenedor, y por eso conoce su AZ, su revisión y sus límites. Abre también `http://<IP>:8080/` en el navegador de tu computador o tu celular.

### F5. Consultar los logs en CloudWatch

```bash
aws logs tail "$LOG_GROUP" --since 15m --format short
aws logs tail "$LOG_GROUP" --follow    # en vivo; Ctrl+C para salir
```

Verás la línea de arranque y una línea JSON por cada petición, incluidas las del health check cada 15 segundos.

> **Atajo Parte F:** `./scripts/08-verify-deployment.sh`

### F6. Reto: desplegar una nueva versión (opcional, 5 min)

1. Edita el mensaje de bienvenida en `application/index.js` (por ejemplo, con `nano application/index.js`).
2. Publica y despliega una versión nueva:

```bash
export IMAGE_TAG=v2
./scripts/03-build-and-push.sh && ./scripts/06-register-task-definition.sh && ./scripts/07-create-service.sh && ./scripts/08-verify-deployment.sh
```

Observa el despliegue progresivo: ECS arranca la tarea `cndemo-task:2`, espera a que esté sana y luego detiene la anterior. **La IP pública cambia.**

---

## Parte G. Troubleshooting

Primer paso siempre: `./scripts/09-troubleshooting.sh`. Es un diagnóstico de solo lectura que reúne eventos, motivos de parada, el Security Group, la imagen, el rol y los logs. La guía completa está en [`docs/troubleshooting.md`](troubleshooting.md).

| Síntoma | Dónde mirar | Causa típica → solución |
|---|---|---|
| Imagen que no se descarga (`CannotPullContainerError`) | `stoppedReason` de la tarea | Tag inexistente en ECR → `aws ecr describe-images`. La tarea sin IP pública no llega a ECR → `assignPublicIp=ENABLED`. |
| Error de permisos IAM (`AccessDeniedException`, `unable to assume role`) | Eventos del servicio | El execution role no tiene `AmazonECSTaskExecutionRolePolicy` o su confianza no es `ecs-tasks.amazonaws.com`. Espera 15 s (propagación de IAM). |
| Tarea en `PENDING` mucho tiempo | `describe-tasks` → `lastStatus` | Descargando la imagen o sin salida a Internet (subred privada sin NAT). |
| Tarea que pasa a `STOPPED` | `stopCode`, `stoppedReason`, `containers[0].exitCode` | `exitCode 1`: la app falló (mira los logs). `ResourceNotFoundException`: falta el log group (D2). `Essential container exited`: el proceso terminó. |
| Sin conectividad (timeout) | SG y IP | Puerto 8080 no abierto, IP pública equivocada (cambió tras un reemplazo) o red de la universidad que bloquea el puerto 8080: prueba con `curl` desde CloudShell. |
| Puerto incorrecto | Task Definition y logs | `containerPort` ≠ puerto en el que escucha la app → `UNHEALTHY` y reemplazo continuo. |
| La app no responde | `healthStatus` | `UNHEALTHY`: el health check falla; revisa los logs. |
| No hay logs en CloudWatch | `logConfiguration` | Log group inexistente, región distinta en `awslogs-region` o rol sin `logs:PutLogEvents`. |

Comandos útiles:

```bash
# Eventos del servicio (lo primero)
aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" --query 'services[0].events[:5].message' --output text
# Motivo de parada de las últimas tareas detenidas
aws ecs list-tasks --cluster "$CLUSTER_NAME" --desired-status STOPPED --query 'taskArns' --output text
# (reemplaza <TASK_ARN> por uno de la lista)
# aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks <TASK_ARN> --query 'tasks[0].[stopCode,stoppedReason,containers[0].reason,containers[0].exitCode]'
```

---

## Parte H. Limpieza

> ⚠️ **No te saltes este paso.** La tarea Fargate y su IP pública cobran por hora mientras existan.

**Opción recomendada: script con verificaciones**

```bash
./scripts/10-cleanup.sh
```

El script:
1. Muestra qué va a eliminar y pide que escribas `ELIMINAR`.
2. Antes de borrar cada recurso verifica que tenga la etiqueta `Project=CloudNativeWorkshop`. Si no la tiene, **no lo toca**.
3. Elimina en orden de dependencias: servicio (escala a 0 y espera a que quede `INACTIVE`) → tareas sueltas → task definitions → clúster → Security Group (espera a que Fargate libere la ENI) → repositorio ECR con sus imágenes → log group → rol de IAM.
4. **No modifica** la VPC por defecto, sus subredes ni el rol vinculado `AWSServiceRoleForECS` (es un rol de servicio compartido, gratuito).

El procedimiento manual, paso a paso, está en [`docs/cleanup.md`](cleanup.md).

**Verificación final:**

```bash
aws ecs list-clusters --output text
aws ecr describe-repositories --query 'repositories[].repositoryName' --output text
aws ec2 describe-security-groups --filters Name=group-name,Values=cndemo-sg --query 'SecurityGroups[].GroupId' --output text
```

Ninguno debe mostrar recursos `cndemo`.

---

## Costos

Precios de us-east-1, Linux x86, bajo demanda (verifica en <https://aws.amazon.com/fargate/pricing/>):

| Servicio | Precio | Uso del lab (2 h) |
|---|---|---|
| Fargate vCPU | USD 0,04048 / vCPU-hora | 0,25 vCPU → ~USD 0,02 |
| Fargate memoria | USD 0,004445 / GB-hora | 0,5 GB → ~USD 0,005 |
| IPv4 pública | USD 0,005 / hora | ~USD 0,01 |
| ECR almacenamiento | USD 0,10 / GB-mes | ~60 MB → < USD 0,01 |
| CloudWatch Logs | USD 0,50 / GB ingerido | KB → ~USD 0 |
| ECS, IAM, clúster, SG, VPC por defecto | Sin costo | USD 0 |
| **Total** | | **< USD 0,05** |

Si **olvidas** limpiar, la tarea cuesta ~USD 0,40 al día (~USD 12 al mes).
