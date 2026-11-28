#!/usr/bin/env bash
# =============================================================================
# 05-create-ecs-cluster.sh — Crea (o reutiliza) el clúster ECS y el log group.
# Un clúster ECS con Fargate no tiene servidores: es una agrupación lógica.
# =============================================================================
source "$(dirname "$0")/00-config.sh"

STATUS="$(aws ecs describe-clusters --clusters "$CLUSTER_NAME" --query 'clusters[0].status' --output text 2>/dev/null || true)"
if [[ "$STATUS" == "ACTIVE" ]]; then
  ok "El clúster ${CLUSTER_NAME} ya existe: se reutiliza"
else
  info "Creando clúster ${CLUSTER_NAME} con capacidad FARGATE"
  # La primera vez que una cuenta crea un clúster, AWS crea automáticamente el
  # rol vinculado AWSServiceRoleForECS (necesario para gestionar ENIs).
  aws ecs create-cluster \
    --cluster-name "$CLUSTER_NAME" \
    --capacity-providers FARGATE FARGATE_SPOT \
    --default-capacity-provider-strategy capacityProvider=FARGATE,weight=1 \
    --tags $TAGS_ECS \
    --query 'cluster.{Nombre:clusterName,Estado:status}' --output table
fi

info "Log group ${LOG_GROUP} (retención 1 día para no acumular costos)"
if aws logs describe-log-groups --log-group-name-prefix "$LOG_GROUP" \
     --query "logGroups[?logGroupName=='${LOG_GROUP}'] | length(@)" --output text | grep -q '^1$'; then
  ok "El log group ya existe: se reutiliza"
else
  aws logs create-log-group --log-group-name "$LOG_GROUP" --tags "$TAGS_MAP"
  ok "Log group creado"
fi
aws logs put-retention-policy --log-group-name "$LOG_GROUP" --retention-in-days 1

aws ecs describe-clusters --clusters "$CLUSTER_NAME" \
  --query 'clusters[0].{Cluster:clusterName,Estado:status,Servicios:activeServicesCount,Tareas:runningTasksCount}' --output table
echo "Siguiente: ./scripts/06-register-task-definition.sh"
