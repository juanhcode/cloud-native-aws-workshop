# Limpieza de recursos

> **Por qué importa:** la tarea Fargate (~USD 0,012 por hora) y su IPv4 pública (USD 0,005 por hora) cobran mientras existan. Todo lo demás cuesta prácticamente cero, pero conviene no dejar recursos huérfanos.

## Opción A (recomendada): script con verificaciones
```bash
cd ~/cloud-native-aws-workshop
source workshop.env
./scripts/10-cleanup.sh        # pide escribir ELIMINAR
```
El script solo elimina recursos con la etiqueta `Project=CloudNativeWorkshop`, en orden de dependencias, y **no** toca la VPC por defecto, sus subredes ni el rol vinculado `AWSServiceRoleForECS`.

## Opción B: paso a paso (manual)
Ejecuta los pasos **en este orden** (cada recurso depende del siguiente):

```bash
source workshop.env

# 1. Servicio: escalar a 0, eliminar y esperar a que quede INACTIVE
aws ecs update-service --cluster "$CLUSTER_NAME" --service "$SERVICE_NAME" --desired-count 0
aws ecs delete-service --cluster "$CLUSTER_NAME" --service "$SERVICE_NAME" --force
aws ecs wait services-inactive --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME"

# 2. Tareas sueltas (si lanzaste alguna con run-task)
aws ecs list-tasks --cluster "$CLUSTER_NAME"

# 3. Task definitions: desregistrar todas las revisiones
for td in $(aws ecs list-task-definitions --family-prefix "$TASK_FAMILY" --query 'taskDefinitionArns' --output text); do
  aws ecs deregister-task-definition --task-definition "$td" --query 'taskDefinition.revision'
done

# 4. Clúster
aws ecs delete-cluster --cluster "$CLUSTER_NAME" --query 'cluster.status'

# 5. Security Group (si falla con DependencyViolation, espera 1–2 minutos: Fargate aún libera la ENI)
SG_ID=$(aws ec2 describe-security-groups --filters Name=vpc-id,Values=$VPC_ID Name=group-name,Values=$SG_NAME --query 'SecurityGroups[0].GroupId' --output text)
aws ec2 delete-security-group --group-id "$SG_ID"

# 6. Repositorio ECR con todas sus imágenes
aws ecr delete-repository --repository-name "$ECR_REPO" --force

# 7. Log group
aws logs delete-log-group --log-group-name "$LOG_GROUP"

# 8. Rol IAM (primero se desasocian las políticas)
aws iam detach-role-policy --role-name "$EXEC_ROLE_NAME" \
  --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy
aws iam delete-role --role-name "$EXEC_ROLE_NAME"

# 9. Limpieza local de CloudShell (opcional)
docker system prune -af
```

## Qué NO se elimina (a propósito)
| Recurso | Motivo |
|---|---|
| VPC por defecto, subredes, Internet Gateway | Ya existían, son compartidos y no tienen costo. |
| `AWSServiceRoleForECS` | Rol vinculado de AWS, gratuito, que usan todos los clústeres ECS de la cuenta. |
| Revisiones de Task Definition en estado INACTIVE | No tienen costo. Con `aws ecs delete-task-definitions` se pueden borrar definitivamente (el script 10 lo hace). |

## Verificación final
```bash
aws ecs list-clusters --output text
aws ecr describe-repositories --query 'repositories[].repositoryName' --output text
aws ec2 describe-security-groups --filters Name=group-name,Values=cndemo-sg --query 'SecurityGroups[].GroupId' --output text
aws iam get-role --role-name cndemo-ecs-task-execution-role 2>&1 | grep -q NoSuchEntity && echo "Rol eliminado"
```
