#!/usr/bin/env bash
# =============================================================================
# 09-troubleshooting.sh — Diagnóstico de solo lectura. No modifica nada.
# Reúne en una sola salida lo que normalmente se revisa cuando algo falla.
# =============================================================================
source "$(dirname "$0")/00-config.sh"
set +e  # en diagnóstico seguimos aunque un comando falle

info "1. Eventos recientes del servicio (lo primero que hay que mirar)"
aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" \
  --query 'services[0].events[:8].[createdAt,message]' --output text

info "2. Despliegues (rolloutState / circuit breaker)"
aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" \
  --query 'services[0].deployments[].{Estado:status,Rollout:rolloutState,Motivo:rolloutStateReason,Corriendo:runningCount,Fallidas:failedTasks,TaskDef:taskDefinition}' --output table

info "3. Tareas detenidas recientemente y su motivo"
STOPPED="$(aws ecs list-tasks --cluster "$CLUSTER_NAME" --service-name "$SERVICE_NAME" --desired-status STOPPED --query 'taskArns[:5]' --output text)"
if [[ -n "$STOPPED" && "$STOPPED" != "None" ]]; then
  aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks $STOPPED \
    --query 'tasks[].{Codigo:stopCode,Motivo:stoppedReason,Contenedor:containers[0].reason,Salida:containers[0].exitCode}' --output table
else
  echo "(no hay tareas detenidas recientes)"
fi

info "4. Tareas en ejecución o pendientes (desiredStatus=RUNNING)"
T="$(aws ecs list-tasks --cluster "$CLUSTER_NAME" --service-name "$SERVICE_NAME" --desired-status RUNNING --query 'taskArns' --output text)"
if [[ -n "$T" && "$T" != "None" ]]; then
  aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks $T \
    --query 'tasks[].{Estado:lastStatus,Salud:healthStatus,Conectividad:connectivity,AZ:availabilityZone}' --output table
else
  echo "(no hay tareas activas)"
fi

info "5. Security Group ${SG_NAME}: reglas de entrada"
aws ec2 describe-security-groups --group-ids "$(sg_id)" \
  --query 'SecurityGroups[0].IpPermissions[].{Proto:IpProtocol,Desde:FromPort,Hasta:ToPort,CIDR:IpRanges[0].CidrIp}' --output table

info "6. Imagen esperada por la Task Definition vs. imágenes en ECR"
aws ecs describe-task-definition --task-definition "$TASK_FAMILY" \
  --query 'taskDefinition.{Revision:revision,Imagen:containerDefinitions[0].image,Puerto:containerDefinitions[0].portMappings[0].containerPort,RolEjecucion:executionRoleArn}' --output table
aws ecr describe-images --repository-name "$ECR_REPO" --query 'imageDetails[].imageTags' --output text

info "7. Políticas del Task Execution Role"
aws iam list-attached-role-policies --role-name "$EXEC_ROLE_NAME" --query 'AttachedPolicies[].PolicyName' --output text

info "8. Logs recientes (${LOG_GROUP})"
aws logs tail "$LOG_GROUP" --since 30m --format short | tail -n 20

echo
echo "Guía de interpretación: docs/troubleshooting.md"
