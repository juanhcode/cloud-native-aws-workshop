# Conceptos Cloud Native aplicados en el laboratorio

La CNCF define Cloud Native como las tecnologías que permiten construir y ejecutar aplicaciones **escalables** en entornos **modernos y dinámicos**, con sistemas **resilientes, administrables y observables**, combinados con **automatización** robusta.

| Principio | Cómo aparece en `cloud-native-demo` |
|---|---|
| **Artefactos inmutables** | La imagen en ECR (`cndemo-app:v1`) no cambia. Una nueva versión es un tag nuevo y una nueva revisión de la Task Definition. |
| **Infraestructura declarativa** | La Task Definition describe el estado deseado (imagen, CPU, memoria, puertos, logs, health check). |
| **Reconciliación / autorreparación** | El ECS Service mantiene `desiredCount=1`. Si la tarea muere, crea otra. |
| **Health checks** | `/health` y el `healthCheck` del contenedor. |
| **Configuración externa (12-factor)** | El puerto y la versión llegan por variables de entorno (`PORT`, `APP_VERSION`). |
| **Procesos desechables** | La app maneja `SIGTERM` y se apaga de forma ordenada cuando ECS la detiene. |
| **Observabilidad** | Logs JSON a stdout → CloudWatch Logs; metadatos de la tarea expuestos en `/info`. |
| **Mínimo privilegio** | Solo un Task Execution Role con una política administrada; sin Task Role y sin root dentro del contenedor. |
| **Automatización** | Scripts idempotentes con AWS CLI. El siguiente paso es CI/CD. |
| **Despliegues seguros** | Rolling deployment con circuit breaker y rollback automático. |
