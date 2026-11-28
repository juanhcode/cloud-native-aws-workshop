# Troubleshooting

> Primero ejecuta `source workshop.env` y después `./scripts/09-troubleshooting.sh` (solo lectura).

## Método en 4 preguntas
1. **¿Qué dice el servicio?** Revisa los eventos del servicio.
2. **¿Por qué se detuvo la tarea?** Revisa `stopCode`, `stoppedReason` y `exitCode`.
3. **¿Qué dijo la aplicación?** Revisa CloudWatch Logs.
4. **¿Llega el tráfico?** Revisa la IP pública, el Security Group y el puerto.

```bash
# 1. Eventos del servicio
aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" \
  --query 'services[0].events[:8].[createdAt,message]' --output text

# 2. Tareas detenidas y su motivo
for t in $(aws ecs list-tasks --cluster "$CLUSTER_NAME" --desired-status STOPPED --query 'taskArns[:5]' --output text); do
  aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks "$t" \
    --query 'tasks[0].{stopCode:stopCode,motivo:stoppedReason,contenedor:containers[0].reason,exit:containers[0].exitCode}' --output table
done

# 3. Logs
aws logs tail "$LOG_GROUP" --since 30m --format short
```

## Casos frecuentes

### Imagen que no se puede descargar
**Síntoma:** `CannotPullContainerError: ... not found` o `... i/o timeout`.
- **Tag inexistente:** `aws ecr describe-images --repository-name "$ECR_REPO" --query 'imageDetails[].imageTags'`. Corrige `IMAGE_TAG` y vuelve a ejecutar el paso 06.
- **Timeout:** la tarea no llega a ECR. Comprueba `assignPublicIp=ENABLED` y que la subred sea pública (ruta `0.0.0.0/0 → igw-`):
  ```bash
  aws ec2 describe-route-tables --filters Name=association.subnet-id,Values=<SUBNET_ID> --query 'RouteTables[].Routes[]'
  ```
  Si no hay asociación explícita, la subred usa la tabla principal de la VPC.
- **Arquitectura incorrecta:** `exec format error` en los logs. La imagen es ARM y la Task Definition es X86_64: construye con `--platform linux/amd64`.

### Error de permisos IAM
- `Unable to assume the service linked role` al crear el clúster → `aws iam create-service-linked-role --aws-service-name ecs.amazonaws.com`, espera 10 s y reintenta (lo vimos en la prueba real).
- `ECS was unable to assume the role` → espera 15 s (IAM tiene consistencia eventual) o revisa la política de confianza:
  ```bash
  aws iam get-role --role-name "$EXEC_ROLE_NAME" --query 'Role.AssumeRolePolicyDocument'
  ```
- `AccessDeniedException ... ecr:GetAuthorizationToken` → falta la política administrada:
  ```bash
  aws iam list-attached-role-policies --role-name "$EXEC_ROLE_NAME"
  ```
- `User ... is not authorized to perform: iam:PassRole` → tu usuario no puede pasar el rol a ECS. Pide `iam:PassRole` sobre ese rol.

### Tarea que permanece en PENDING
Normalmente se está descargando la imagen, lo que tarda segundos. Si dura más de 2–3 minutos, suele ser falta de salida a Internet (subred privada sin NAT ni VPC endpoints). Revisa:
```bash
aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks "$TASK_ARN" --query 'tasks[0].{estado:lastStatus,conectividad:connectivity,pullInicio:pullStartedAt,pullFin:pullStoppedAt}'
```

### Tarea que cambia a STOPPED
| `stoppedReason` / `exitCode` | Causa | Solución |
|---|---|---|
| `Essential container in task exited`, exit 1 | La app se cayó | Revisa los logs (error de código o variable faltante). |
| `ResourceInitializationError: failed to validate logger args ... ResourceNotFoundException` | No existe el log group | `aws logs create-log-group --log-group-name "$LOG_GROUP"` |
| `Task failed container health checks` | `/health` no responde | Puerto o ruta incorrectos, o la app tarda en arrancar (sube `startPeriod`). |
| `OutOfMemoryError: Container killed due to memory usage`, exit 137 | Memoria insuficiente | Sube `memory` en la Task Definition. |

### Problemas de conectividad o Security Group mal configurado
```bash
aws ec2 describe-security-groups --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions'
curl -v --max-time 5 "http://$PUBLIC_IP:$CONTAINER_PORT/health"
```
- `Connection timed out` → falta la regla de entrada para el puerto 8080, la IP es antigua (la tarea fue reemplazada; obtén la IP de nuevo) o la red Wi-Fi bloquea puertos que no son 80/443. Prueba desde CloudShell o desde los datos móviles.
- `Connection refused` → la app no escucha en ese puerto.

### Puerto incorrecto
`containerPort` en la Task Definition, `PORT` en el entorno y el puerto en el que escucha la app **deben coincidir** (8080). Si no coinciden, el health check falla → la tarea queda `UNHEALTHY` → ECS la reemplaza en bucle (lo verás en los eventos del servicio).

### La aplicación no responde
```bash
aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks "$TASK_ARN" --query 'tasks[0].containers[0].{salud:healthStatus,estado:lastStatus}'
aws logs tail "$LOG_GROUP" --since 5m
```

### Problemas con CloudWatch Logs
- No aparecen logs: comprueba que `awslogs-region` coincida con tu región y que exista el log group.
- `aws logs tail` no muestra nada: amplía la ventana con `--since 1h`. La app solo escribe cuando recibe peticiones o cuando arranca.

### Problemas propios de CloudShell
- **Las variables se perdieron** (sesión reiniciada): `cd ~/cloud-native-aws-workshop && source workshop.env`.
- **`no space left on device`:** `docker system prune -af` (borra imágenes locales; las de ECR no se tocan).
- **Docker no responde:** Acciones → Reiniciar AWS CloudShell.
