#!/usr/bin/env bash
# =============================================================================
# 03-build-and-push.sh — Construye la imagen con Docker, se autentica en ECR y
# la publica. Ruta principal del workshop (Docker funciona en AWS CloudShell).
# Si Docker no está disponible, usa scripts/03b-build-with-codebuild.sh.
# =============================================================================
source "$(dirname "$0")/00-config.sh"

command -v docker >/dev/null || die "Docker no disponible. Usa ./scripts/03b-build-with-codebuild.sh"

REGISTRY="$(ecr_registry)"
LOCAL_IMAGE="${APP_NAME}:${IMAGE_TAG}"
REMOTE_IMAGE="${REGISTRY}/${ECR_REPO}:${IMAGE_TAG}"

info "1/4 Construyendo ${LOCAL_IMAGE} (linux/amd64)"
# --platform linux/amd64 coincide con la Task Definition (X86_64). En CloudShell es
# la arquitectura nativa; en un Mac con Apple Silicon fuerza la emulación.
docker build --platform linux/amd64 -t "$LOCAL_IMAGE" "${REPO_ROOT}/application"

info "2/4 Autenticando Docker contra ECR (${REGISTRY})"
# get-login-password devuelve un token válido 12 horas; se pasa por stdin (nunca en la línea de comandos).
aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$REGISTRY"

info "3/4 Etiquetando ${LOCAL_IMAGE} -> ${REMOTE_IMAGE}"
docker tag "$LOCAL_IMAGE" "$REMOTE_IMAGE"

info "4/4 Publicando en ECR"
docker push "$REMOTE_IMAGE"

info "Verificando la imagen en ECR"
aws ecr describe-images --repository-name "$ECR_REPO" --image-ids imageTag="$IMAGE_TAG" \
  --query 'imageDetails[0].{Tags:join(`,`,imageTags),Digest:imageDigest,Bytes:to_string(imageSizeInBytes),Publicada:imagePushedAt}' --output table
ok "Imagen publicada: ${REMOTE_IMAGE}"
echo "Siguiente: ./scripts/04-create-iam.sh"
