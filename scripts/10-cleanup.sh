#!/usr/bin/env bash
# =============================================================================
# 10-cleanup.sh — Elimina SOLO los recursos creados por este workshop.
#
# Seguridad:
#   * Pide confirmación explícita (escribir ELIMINAR) o CONFIRM=ELIMINAR.
#   * Antes de borrar cada recurso verifica que tenga la etiqueta
#     Project=CloudNativeWorkshop. Si no la tiene, NO lo toca.
#   * No toca la VPC por defecto, sus subredes ni otros recursos compartidos.
# Orden: servicio -> tareas -> task definitions -> clúster -> SG -> ECR -> logs -> IAM
# =============================================================================
source "$(dirname "$0")/00-config.sh"
set +e

cat <<MSG
Se eliminarán en la región ${AWS_REGION} (si existen y tienen la etiqueta Project=${TAG_PROJECT}):
  - Servicio ECS      ${SERVICE_NAME} y sus tareas
  - Task definitions  ${TASK_FAMILY}:*
  - Clúster ECS       ${CLUSTER_NAME}
  - Security Group    ${SG_NAME}
  - Repositorio ECR   ${ECR_REPO} (con TODAS sus imágenes)
  - Log group         ${LOG_GROUP}
  - Rol IAM           ${EXEC_ROLE_NAME}
  - CodeBuild         ${PREFIX}-build y rol ${PREFIX}-codebuild-role (solo si se usó la alternativa)
MSG
if [[ "${CONFIRM:-}" != "ELIMINAR" ]]; then
  read -r -p "Escribe ELIMINAR para continuar: " CONFIRM
fi
[[ "$CONFIRM" == "ELIMINAR" ]] || die "Cancelado. No se eliminó nada."

ACCOUNT="$(account_id)"
tagged_ecs()  { aws ecs list-tags-for-resource --resource-arn "$1" --query "tags[?key=='Project'].value | [0]" --output text 2>/dev/null | grep -qx "$TAG_PROJECT"; }

# 1. Servicio ---------------------------------------------------------------
SVC_ARN="arn:aws:ecs:${AWS_REGION}:${ACCOUNT}:service/${CLUSTER_NAME}/${SERVICE_NAME}"
STATUS="$(aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" --query 'services[0].status' --output text 2>/dev/null)"
if [[ "$STATUS" == "ACTIVE" ]]; then
  if tagged_ecs "$SVC_ARN"; then
    info "Escalando ${SERVICE_NAME} a 0 y eliminándolo"
    aws ecs update-service --cluster "$CLUSTER_NAME" --service "$SERVICE_NAME" --desired-count 0 >/dev/null
    aws ecs delete-service --cluster "$CLUSTER_NAME" --service "$SERVICE_NAME" --force >/dev/null
    aws ecs wait services-inactive --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" && ok "Servicio eliminado"
  else warn "El servicio no tiene la etiqueta del workshop: no se toca"; fi
else ok "Servicio: no existe (o ya inactivo)"; fi

# 2. Tareas sueltas (por ejemplo, lanzadas con run-task) -----------------------
TASKS="$(aws ecs list-tasks --cluster "$CLUSTER_NAME" --query 'taskArns' --output text 2>/dev/null)"
if [[ -n "$TASKS" && "$TASKS" != "None" ]]; then
  for t in $TASKS; do aws ecs stop-task --cluster "$CLUSTER_NAME" --task "$t" --reason "workshop cleanup" >/dev/null && ok "Tarea detenida: ${t##*/}"; done
  aws ecs wait tasks-stopped --cluster "$CLUSTER_NAME" --tasks $TASKS
fi

# 3. Task definitions ----------------------------------------------------------
for td in $(aws ecs list-task-definitions --family-prefix "$TASK_FAMILY" --status ACTIVE --query 'taskDefinitionArns' --output text); do
  aws ecs deregister-task-definition --task-definition "$td" >/dev/null && ok "Desregistrada ${td##*/}"
done
INACTIVE="$(aws ecs list-task-definitions --family-prefix "$TASK_FAMILY" --status INACTIVE --query 'taskDefinitionArns' --output text)"
if [[ -n "$INACTIVE" && "$INACTIVE" != "None" ]]; then
  # delete-task-definitions acepta hasta 10 ARN por llamada
  echo "$INACTIVE" | tr '\t' '\n' | xargs -n 10 aws ecs delete-task-definitions --query 'failures' --output text --task-definitions >/dev/null \
    && ok "Task definitions marcadas para borrado (DELETE_IN_PROGRESS)"
fi

# 4. Clúster -------------------------------------------------------------------
CL_ARN="arn:aws:ecs:${AWS_REGION}:${ACCOUNT}:cluster/${CLUSTER_NAME}"
if [[ "$(aws ecs describe-clusters --clusters "$CLUSTER_NAME" --query 'clusters[0].status' --output text 2>/dev/null)" == "ACTIVE" ]]; then
  if tagged_ecs "$CL_ARN"; then aws ecs delete-cluster --cluster "$CLUSTER_NAME" >/dev/null && ok "Clúster eliminado"
  else warn "El clúster no tiene la etiqueta del workshop: no se toca"; fi
else ok "Clúster: no existe"; fi

# 5. Security Group ------------------------------------------------------------
SG_ID="$(sg_id)"
if [[ "$SG_ID" == sg-* ]]; then
  SG_TAG="$(aws ec2 describe-security-groups --group-ids "$SG_ID" --query "SecurityGroups[0].Tags[?Key=='Project'].Value | [0]" --output text)"
  if [[ "$SG_TAG" == "$TAG_PROJECT" ]]; then
    info "Esperando a que Fargate libere las ENI del Security Group (hasta 3 min)"
    for i in $(seq 1 18); do
      N="$(aws ec2 describe-network-interfaces --filters Name=group-id,Values="$SG_ID" --query 'length(NetworkInterfaces)' --output text)"
      [[ "$N" == "0" ]] && break; sleep 10
    done
    aws ec2 delete-security-group --group-id "$SG_ID" && ok "Security Group eliminado" \
      || warn "No se pudo eliminar ${SG_ID} todavía (ENI en uso). Reintenta en 1-2 minutos."
  else warn "El SG ${SG_ID} no tiene la etiqueta del workshop: no se toca"; fi
else ok "Security Group: no existe"; fi

# 6. ECR -----------------------------------------------------------------------
REPO_ARN="$(aws ecr describe-repositories --repository-names "$ECR_REPO" --query 'repositories[0].repositoryArn' --output text 2>/dev/null)"
if [[ "$REPO_ARN" == arn:* ]]; then
  if aws ecr list-tags-for-resource --resource-arn "$REPO_ARN" --query "tags[?Key=='Project'].Value | [0]" --output text | grep -qx "$TAG_PROJECT"; then
    aws ecr delete-repository --repository-name "$ECR_REPO" --force >/dev/null && ok "Repositorio ECR e imágenes eliminados"
  else warn "El repositorio no tiene la etiqueta del workshop: no se toca"; fi
else ok "Repositorio ECR: no existe"; fi

# 7. CloudWatch Logs -----------------------------------------------------------
LG_ARN="arn:aws:logs:${AWS_REGION}:${ACCOUNT}:log-group:${LOG_GROUP}"
if aws logs list-tags-for-resource --resource-arn "$LG_ARN" --query 'tags.Project' --output text 2>/dev/null | grep -qx "$TAG_PROJECT"; then
  aws logs delete-log-group --log-group-name "$LOG_GROUP" && ok "Log group eliminado"
else ok "Log group: no existe o no es del workshop"; fi

# 8. IAM -----------------------------------------------------------------------
delete_role() {
  local role="$1"
  aws iam get-role --role-name "$role" >/dev/null 2>&1 || { ok "Rol ${role}: no existe"; return; }
  if aws iam list-role-tags --role-name "$role" --query "Tags[?Key=='Project'].Value | [0]" --output text | grep -qx "$TAG_PROJECT"; then
    for p in $(aws iam list-attached-role-policies --role-name "$role" --query 'AttachedPolicies[].PolicyArn' --output text); do
      aws iam detach-role-policy --role-name "$role" --policy-arn "$p"
    done
    for p in $(aws iam list-role-policies --role-name "$role" --query 'PolicyNames' --output text); do
      aws iam delete-role-policy --role-name "$role" --policy-name "$p"
    done
    aws iam delete-role --role-name "$role" && ok "Rol ${role} eliminado"
  else warn "El rol ${role} no tiene la etiqueta del workshop: no se toca"; fi
}
delete_role "$EXEC_ROLE_NAME"

# 9. Alternativa CodeBuild (solo si se usó) --------------------------------------
if aws codebuild batch-get-projects --names "${PREFIX}-build" --query 'projects[0].name' --output text 2>/dev/null | grep -qx "${PREFIX}-build"; then
  aws codebuild delete-project --name "${PREFIX}-build" && ok "Proyecto CodeBuild eliminado"
  aws logs delete-log-group --log-group-name "/aws/codebuild/${PREFIX}-build" 2>/dev/null
fi
delete_role "${PREFIX}-codebuild-role"

echo
info "Verificación final (todo debería estar vacío):"
aws ecs list-clusters --query "clusterArns[?contains(@,'${CLUSTER_NAME}')]" --output text
aws ecr describe-repositories --query "repositories[?repositoryName=='${ECR_REPO}'].repositoryName" --output text
aws ec2 describe-security-groups --filters Name=group-name,Values="$SG_NAME" --query 'SecurityGroups[].GroupId' --output text
ok "Limpieza terminada. La VPC por defecto y sus subredes NO se modificaron."
