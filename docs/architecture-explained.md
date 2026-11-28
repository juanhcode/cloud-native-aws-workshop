# Arquitectura explicada

![Arquitectura del laboratorio](../architecture/diagrams/01-lab-architecture.png)

## Arquitectura del laboratorio (desplegada y probada)

| # | Componente | Rol en la arquitectura | Valor en la prueba real |
|---|---|---|---|
| 1 | **AWS CloudShell** | Estación de trabajo: AWS CLI + Docker, con las credenciales de la consola | Docker Engine 25.0, x86_64 |
| 2 | **Amazon ECR** `cndemo-app` | Registro privado de imágenes; escaneo al publicar; lifecycle de 5 imágenes | Imagen de ~62 MB |
| 3 | **IAM** `cndemo-ecs-task-execution-role` | Permite a Fargate descargar la imagen y escribir logs | `AmazonECSTaskExecutionRolePolicy` |
| 4 | **Amazon ECS** `cndemo-cluster` | Plano de control: agrupa servicios y tareas | Capacity providers FARGATE / FARGATE_SPOT |
| 5 | **Task Definition** `cndemo-task` | Plantilla inmutable y versionada del contenedor | 0,25 vCPU / 512 MB / puerto 8080 / awslogs / health check |
| 6 | **ECS Service** `cndemo-service` | Mantiene 1 tarea; despliegue progresivo con circuit breaker | Estable en ~60 s |
| 7 | **AWS Fargate** | Cómputo serverless donde corre la tarea | Plataforma 1.4.0 |
| 8 | **VPC por defecto**: 2 subredes públicas (2 AZ) + Internet Gateway | Red de la tarea (`awsvpc`, ENI propia, IP pública) | us-east-1a / us-east-1b |
| 9 | **Security Group** `cndemo-sg` | Firewall de la tarea: solo TCP 8080 de entrada | |
| 10 | **CloudWatch Logs** `/ecs/cndemo` | Logs de stdout/stderr del contenedor, retención de 1 día | |

### Flujo
1. **Build:** `docker build` en CloudShell (la imagen base viene de ECR Public).
2. **Push:** `docker push` a ECR, autenticado con un token temporal de IAM.
3. **Run:** el servicio pide a Fargate una tarea según la Task Definition.
4. **Pull:** Fargate asume el Task Execution Role y descarga la imagen de ECR por Internet (IP pública + IGW).
5. **Serve:** el usuario accede a `http://IP-pública:8080`. El SG permite el tráfico y la ENI lo entrega al contenedor.
6. **Observe:** los logs van a CloudWatch y el health check alimenta el estado `HEALTHY`.

### Decisiones y compromisos
- **VPC por defecto en lugar de una VPC nueva:** ahorra unos 10 minutos y no tiene costo. En producción se usa una VPC propia con subredes privadas.
- **IP pública en la tarea, sin ALB:** es lo más simple y barato. A cambio, la IP cambia al reemplazar la tarea, no hay HTTPS y no hay balanceo.
- **Sin NAT Gateway:** la tarea sale a Internet por su IP pública (el NAT costaría ~USD 32 al mes).
- **x86_64:** coincide con CloudShell. ARM64 (Graviton) es ~20 % más barato en Fargate, pero exigiría construir para varias plataformas.

## Arquitectura evolutiva de producción (conceptual, NO desplegada)

![Arquitectura de producción](../architecture/diagrams/04-production-architecture.png)

| Capacidad | Cómo se incorpora |
|---|---|
| **Application Load Balancer** | ALB en subredes públicas; las tareas pasan a subredes **privadas** sin IP pública; el SG de las tareas solo acepta tráfico del SG del ALB. Da un DNS estable y health checks a nivel HTTP. |
| **HTTPS** | Certificado de ACM en un listener 443 del ALB, redirección 80→443 y un dominio en Route 53. |
| **Auto Scaling** | Application Auto Scaling sobre el servicio (target tracking por CPU o por solicitudes por target). Mínimo 2 tareas. |
| **Multi-AZ** | Subredes en 2–3 AZ; el servicio reparte las tareas entre zonas. |
| **CloudWatch** | Container Insights, alarmas (5xx, CPU, tareas en ejecución), dashboards y logs estructurados. |
| **CI/CD** | GitHub Actions o CodePipeline: build → escaneo → push a ECR → nueva revisión → despliegue blue/green o rolling. |
| **Secrets Manager** | Secretos inyectados con `secrets` en la Task Definition; el execution role recibe `secretsmanager:GetSecretValue` sobre ese ARN concreto. |
| **Salida privada** | NAT Gateway o VPC endpoints (ECR API/DKR, S3, CloudWatch Logs) para que las tareas privadas descarguen imágenes. |
| **Seguridad adicional** | AWS WAF en el ALB, tags `IMMUTABLE` en ECR, root filesystem de solo lectura, GuardDuty Runtime Monitoring. |
