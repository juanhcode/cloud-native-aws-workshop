#!/usr/bin/env bash
# =============================================================================
# 02-create-ecr.sh — Crea (o reutiliza) el repositorio privado de Amazon ECR.
# Idempotente: si el repositorio ya existe, no lo vuelve a crear.
# =============================================================================
source "$(dirname "$0")/00-config.sh"

if aws ecr describe-repositories --repository-names "$ECR_REPO" >/dev/null 2>&1; then
  ok "El repositorio ${ECR_REPO} ya existe: se reutiliza"
else
  info "Creando repositorio ECR ${ECR_REPO}"
  # --image-scanning-configuration: escaneo básico de vulnerabilidades al publicar
  # --image-tag-mutability MUTABLE: permite re-publicar el mismo tag durante el lab
  aws ecr create-repository \
    --repository-name "$ECR_REPO" \
    --image-scanning-configuration scanOnPush=true \
    --image-tag-mutability MUTABLE \
    --tags $TAGS_KV \
    --query 'repository.repositoryUri' --output text
fi

info "Política de ciclo de vida: conservar solo las 5 imágenes más recientes"
aws ecr put-lifecycle-policy --repository-name "$ECR_REPO" \
  --lifecycle-policy-text '{"rules":[{"rulePriority":1,"description":"Conservar 5 imagenes","selection":{"tagStatus":"any","countType":"imageCountMoreThan","countNumber":5},"action":{"type":"expire"}}]}' \
  --query 'repositoryName' --output text >/dev/null
ok "Lifecycle policy aplicada"

REPO_URI="$(aws ecr describe-repositories --repository-names "$ECR_REPO" --query 'repositories[0].repositoryUri' --output text)"
ok "URI del repositorio: ${REPO_URI}"
echo "Siguiente: ./scripts/03-build-and-push.sh"
