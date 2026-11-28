#!/usr/bin/env bash
# =============================================================================
# 04-create-iam.sh — Crea (o reutiliza) el ECS Task Execution Role.
#
# Task Execution Role: lo usa el AGENTE de ECS/Fargate (no tu código) para
#   descargar la imagen de ECR y enviar logs a CloudWatch.
# Task Role: lo usaría TU CÓDIGO para llamar APIs de AWS (S3, DynamoDB...).
#   cloud-native-demo no llama a ninguna API, así que NO se crea Task Role
#   (principio de mínimo privilegio).
# =============================================================================
source "$(dirname "$0")/00-config.sh"

# --- Rol vinculado al servicio ECS ---------------------------------------------
# ECS necesita AWSServiceRoleForECS para crear ENIs en tu VPC. En una cuenta que
# nunca ha usado ECS no existe todavía, y create-cluster con capacity providers
# falla con "Unable to assume the service linked role". Lo creamos explícitamente.
if aws iam get-role --role-name AWSServiceRoleForECS >/dev/null 2>&1; then
  ok "Rol vinculado AWSServiceRoleForECS ya existe"
else
  info "Creando rol vinculado AWSServiceRoleForECS (lo administra AWS, sin costo)"
  aws iam create-service-linked-role --aws-service-name ecs.amazonaws.com --query 'Role.RoleName' --output text
  sleep 10   # IAM es eventualmente consistente
fi

if aws iam get-role --role-name "$EXEC_ROLE_NAME" >/dev/null 2>&1; then
  ok "El rol ${EXEC_ROLE_NAME} ya existe: se reutiliza"
else
  info "Creando rol ${EXEC_ROLE_NAME} (confiable solo para ecs-tasks.amazonaws.com)"
  aws iam create-role \
    --role-name "$EXEC_ROLE_NAME" \
    --assume-role-policy-document "file://${REPO_ROOT}/iam/ecs-tasks-trust-policy.json" \
    --description "Workshop Cloud Native: ECS task execution role (pull ECR + CloudWatch Logs)" \
    --tags $TAGS_KV \
    --query 'Role.Arn' --output text
fi

info "Adjuntando la política administrada AmazonECSTaskExecutionRolePolicy"
# Permite: ecr:GetAuthorizationToken, ecr:BatchGetImage, ecr:GetDownloadUrlForLayer,
# ecr:BatchCheckLayerAvailability, logs:CreateLogStream, logs:PutLogEvents. Nada más.
aws iam attach-role-policy --role-name "$EXEC_ROLE_NAME" \
  --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy

info "Verificando políticas del rol"
aws iam list-attached-role-policies --role-name "$EXEC_ROLE_NAME" --query 'AttachedPolicies[].PolicyName' --output table
ok "Rol listo: $(aws iam get-role --role-name "$EXEC_ROLE_NAME" --query Role.Arn --output text)"
warn "IAM es eventualmente consistente: si el paso 07 falla con 'unable to assume role', espera 10-15 s y reintenta."
echo "Siguiente: ./scripts/05-create-ecs-cluster.sh"
