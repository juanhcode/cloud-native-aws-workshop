#!/usr/bin/env bash
# =============================================================================
# 07-create-service.sh — Configura la red (Security Group) y crea el ECS Service
# que mantiene 1 tarea Fargate corriendo con IP pública.
# Idempotente: si el servicio ya existe, lo actualiza a la última revisión.
# =============================================================================
source "$(dirname "$0")/00-config.sh"

VPC_ID="$(default_vpc_id)"
SUBNETS="$(lab_subnets)"

# --- Security Group -----------------------------------------------------------
SG_ID="$(sg_id)"
if [[ "$SG_ID" == sg-* ]]; then
  ok "Security Group ${SG_NAME} ya existe: ${SG_ID}"
else
  info "Creando Security Group ${SG_NAME} en ${VPC_ID}"
  SG_ID="$(aws ec2 create-security-group \
    --group-name "$SG_NAME" \
    --description "Workshop Cloud Native - acceso HTTP a cloud-native-demo" \
    --vpc-id "$VPC_ID" \
    --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=${SG_NAME}},{Key=Project,Value=${TAG_PROJECT}},{Key=Owner,Value=${TAG_OWNER}},{Key=Environment,Value=${TAG_ENV}}]" \
    --query GroupId --output text)"
  ok "Security Group creado: ${SG_ID}"
fi

info "Regla de entrada: TCP ${CONTAINER_PORT} desde ${ALLOWED_CIDR} (solo el puerto de la app)"
aws ec2 authorize-security-group-ingress --group-id "$SG_ID" \
  --ip-permissions "IpProtocol=tcp,FromPort=${CONTAINER_PORT},ToPort=${CONTAINER_PORT},IpRanges=[{CidrIp=${ALLOWED_CIDR},Description=cloud-native-demo HTTP}]" \
  >/dev/null 2>&1 && ok "Regla creada" || ok "La regla ya existía"
# La salida (egress) por defecto permite todo: Fargate la necesita para llegar a ECR y CloudWatch.

# --- ECS Service --------------------------------------------------------------
NETWORK="awsvpcConfiguration={subnets=[${SUBNETS}],securityGroups=[${SG_ID}],assignPublicIp=ENABLED}"
STATUS="$(aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" --query 'services[0].status' --output text 2>/dev/null || true)"

if [[ "$STATUS" == "ACTIVE" ]]; then
  info "El servicio ya existe: desplegando la última revisión de ${TASK_FAMILY}"
  aws ecs update-service --cluster "$CLUSTER_NAME" --service "$SERVICE_NAME" \
    --task-definition "$TASK_FAMILY" --desired-count 1 --force-new-deployment \
    --query 'service.{Servicio:serviceName,TaskDef:taskDefinition}' --output table
else
  [[ "$STATUS" == "DRAINING" ]] && die "El servicio está en DRAINING (se está eliminando). Espera 1-2 minutos y reintenta."
  info "Creando servicio ${SERVICE_NAME} (1 tarea Fargate, IP pública)"
  # --deployment-configuration: el circuit breaker revierte automáticamente un
  # despliegue cuyas tareas fallan repetidamente.
  aws ecs create-service \
    --cluster "$CLUSTER_NAME" \
    --service-name "$SERVICE_NAME" \
    --task-definition "$TASK_FAMILY" \
    --desired-count 1 \
    --launch-type FARGATE \
    --platform-version LATEST \
    --network-configuration "$NETWORK" \
    --deployment-configuration "deploymentCircuitBreaker={enable=true,rollback=true},maximumPercent=200,minimumHealthyPercent=100" \
    --enable-ecs-managed-tags --propagate-tags SERVICE \
    --tags $TAGS_ECS \
    --query 'service.{Servicio:serviceName,Estado:status,Deseadas:desiredCount}' --output table
fi

info "Esperando a que el servicio sea estable (normalmente 1-3 minutos)..."
aws ecs wait services-stable --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" \
  || die "El servicio no se estabilizó. Ejecuta ./scripts/09-troubleshooting.sh"
ok "Servicio estable. Siguiente: ./scripts/08-verify-deployment.sh"
