#!/usr/bin/env bash
# =============================================================================
# 08-verify-deployment.sh — Valida el despliegue de extremo a extremo:
# servicio -> tarea RUNNING -> IP pública -> HTTP / y /health -> CloudWatch Logs.
# =============================================================================
source "$(dirname "$0")/00-config.sh"

info "Estado del servicio"
aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" \
  --query 'services[0].{Estado:status,Deseadas:desiredCount,Corriendo:runningCount,Pendientes:pendingCount,TaskDef:taskDefinition,Rollout:deployments[0].rolloutState}' --output table

TASK_ARN="$(aws ecs list-tasks --cluster "$CLUSTER_NAME" --service-name "$SERVICE_NAME" --desired-status RUNNING --query 'taskArns[0]' --output text)"
[[ "$TASK_ARN" == arn:* ]] || die "No hay tareas RUNNING. Ejecuta ./scripts/09-troubleshooting.sh"

info "Estado de la tarea"
aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks "$TASK_ARN" \
  --query 'tasks[0].{Tarea:taskArn,Estado:lastStatus,Salud:healthStatus,AZ:availabilityZone,Plataforma:platformVersion,Iniciada:startedAt}' --output table

ENI_ID="$(aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks "$TASK_ARN" \
  --query "tasks[0].attachments[0].details[?name=='networkInterfaceId'].value | [0]" --output text)"
PUBLIC_IP="$(aws ec2 describe-network-interfaces --network-interface-ids "$ENI_ID" \
  --query 'NetworkInterfaces[0].Association.PublicIp' --output text)"
[[ "$PUBLIC_IP" != "None" ]] || die "La tarea no tiene IP pública (revisa assignPublicIp=ENABLED)"
ok "ENI: ${ENI_ID}  |  IP pública: ${PUBLIC_IP}"

URL="http://${PUBLIC_IP}:${CONTAINER_PORT}"
info "Probando ${URL}/health"
curl -sS --max-time 10 "${URL}/health"; echo
info "Probando ${URL}/info"
curl -sS --max-time 10 "${URL}/info"; echo
CODE="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 "${URL}/")"
[[ "$CODE" == "200" ]] && ok "GET / -> HTTP 200" || die "GET / devolvió HTTP ${CODE}"

info "Últimos logs en CloudWatch (${LOG_GROUP})"
aws logs tail "$LOG_GROUP" --since 15m --format short | tail -n 10

echo
ok "Abre en tu navegador: ${URL}"
