#!/usr/bin/env bash
# =============================================================================
# 06-register-task-definition.sh — Genera la Task Definition a partir de la
# plantilla task-definition/task-definition.json y la registra en ECS.
# Cada registro crea una nueva REVISIÓN (cndemo-task:1, :2, ...). Es inmutable.
# =============================================================================
source "$(dirname "$0")/00-config.sh"

EXEC_ROLE_ARN="$(aws iam get-role --role-name "$EXEC_ROLE_NAME" --query Role.Arn --output text)" \
  || die "No existe el rol ${EXEC_ROLE_NAME}. Ejecuta ./scripts/04-create-iam.sh"
IMAGE_URI="$(image_uri)"
aws ecr describe-images --repository-name "$ECR_REPO" --image-ids imageTag="$IMAGE_TAG" >/dev/null 2>&1 \
  || die "La imagen ${IMAGE_URI} no existe en ECR. Ejecuta ./scripts/03-build-and-push.sh"

OUT="${REPO_ROOT}/task-definition/task-definition.rendered.json"
info "Generando ${OUT}"
sed -e "s|__TASK_FAMILY__|${TASK_FAMILY}|g" \
    -e "s|__TASK_CPU__|${TASK_CPU}|g" \
    -e "s|__TASK_MEMORY__|${TASK_MEMORY}|g" \
    -e "s|__EXEC_ROLE_ARN__|${EXEC_ROLE_ARN}|g" \
    -e "s|__CONTAINER_NAME__|${CONTAINER_NAME}|g" \
    -e "s|__IMAGE_URI__|${IMAGE_URI}|g" \
    -e "s|__CONTAINER_PORT__|${CONTAINER_PORT}|g" \
    -e "s|__IMAGE_TAG__|${IMAGE_TAG}|g" \
    -e "s|__LOG_GROUP__|${LOG_GROUP}|g" \
    -e "s|__AWS_REGION__|${AWS_REGION}|g" \
    "${REPO_ROOT}/task-definition/task-definition.json" > "$OUT"

# Validar que el JSON generado es correcto antes de enviarlo a AWS
python3 -m json.tool "$OUT" >/dev/null || die "JSON inválido en ${OUT}"

info "Registrando Task Definition ${TASK_FAMILY}"
aws ecs register-task-definition \
  --cli-input-json "file://${OUT}" \
  --tags $TAGS_ECS \
  --query 'taskDefinition.{TaskDefinition:join(`:`,[family,to_string(revision)]),CPU:cpu,Memoria:memory,Estado:status}' \
  --output table
echo "Siguiente: ./scripts/07-create-service.sh"
