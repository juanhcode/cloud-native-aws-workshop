#!/usr/bin/env bash
# =============================================================================
# 00-config.sh — Configuración compartida por todos los scripts del workshop.
# No se ejecuta directamente: los demás scripts hacen `source` de este archivo.
#
# Todas las variables pueden sobrescribirse antes de ejecutar un script, p. ej.:
#   export AWS_REGION=us-east-2
#   export IMAGE_TAG=v2
# =============================================================================
set -Eeuo pipefail

# --- Región ------------------------------------------------------------------
# En AWS CloudShell, AWS_REGION ya viene definida con la región de la consola.
# Fuera de CloudShell se toma de `aws configure` y, en último caso, us-east-1.
export AWS_REGION="${AWS_REGION:-$(aws configure get region 2>/dev/null || true)}"
export AWS_REGION="${AWS_REGION:-us-east-1}"
export AWS_DEFAULT_REGION="$AWS_REGION"
export AWS_PAGER=""   # evita que la CLI abra `less` con cada respuesta

# --- Nombres de recursos (prefijo cndemo-) ------------------------------------
export PREFIX="${PREFIX:-cndemo}"
export APP_NAME="${APP_NAME:-cloud-native-demo}"
export ECR_REPO="${ECR_REPO:-${PREFIX}-app}"
export IMAGE_TAG="${IMAGE_TAG:-v1}"
export CLUSTER_NAME="${CLUSTER_NAME:-${PREFIX}-cluster}"
export SERVICE_NAME="${SERVICE_NAME:-${PREFIX}-service}"
export TASK_FAMILY="${TASK_FAMILY:-${PREFIX}-task}"
export CONTAINER_NAME="${CONTAINER_NAME:-${APP_NAME}}"
export CONTAINER_PORT="${CONTAINER_PORT:-8080}"
export EXEC_ROLE_NAME="${EXEC_ROLE_NAME:-${PREFIX}-ecs-task-execution-role}"
export SG_NAME="${SG_NAME:-${PREFIX}-sg}"
export LOG_GROUP="${LOG_GROUP:-/ecs/${PREFIX}}"
export TASK_CPU="${TASK_CPU:-256}"        # 0.25 vCPU
export TASK_MEMORY="${TASK_MEMORY:-512}"  # 0.5 GB
# CIDR autorizado a entrar al puerto de la app. 0.0.0.0/0 = cualquiera (solo para el lab).
export ALLOWED_CIDR="${ALLOWED_CIDR:-0.0.0.0/0}"

# --- Etiquetas ----------------------------------------------------------------
export TAG_PROJECT="CloudNativeWorkshop"
export TAG_ENV="workshop"
# Owner: por defecto el nombre de la identidad que ejecuta (usuario/rol), sin datos sensibles.
if [[ -z "${TAG_OWNER:-}" ]]; then
  TAG_OWNER="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null | awk -F'[/:]' '{print $NF}' || true)"
  export TAG_OWNER="${TAG_OWNER:-workshop-participant}"
fi

# Formatos de tags que piden los distintos servicios
TAGS_KV="Key=Project,Value=${TAG_PROJECT} Key=Owner,Value=${TAG_OWNER} Key=Environment,Value=${TAG_ENV}"          # ec2, iam, ecr
TAGS_ECS="key=Project,value=${TAG_PROJECT} key=Owner,value=${TAG_OWNER} key=Environment,value=${TAG_ENV}"         # ecs (minúsculas)
TAGS_MAP="Project=${TAG_PROJECT},Owner=${TAG_OWNER},Environment=${TAG_ENV}"                                      # logs

# --- Utilidades ---------------------------------------------------------------
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT

c_ok=$'\e[32m'; c_warn=$'\e[33m'; c_err=$'\e[31m'; c_info=$'\e[36m'; c_off=$'\e[0m'
info() { echo "${c_info}==>${c_off} $*"; }
ok()   { echo "${c_ok}[OK]${c_off} $*"; }
warn() { echo "${c_warn}[AVISO]${c_off} $*"; }
die()  { echo "${c_err}[ERROR]${c_off} $*" >&2; exit 1; }
trap 'echo "${c_err}[ERROR]${c_off} Falló la línea ${LINENO}: ${BASH_COMMAND}" >&2' ERR

account_id() { aws sts get-caller-identity --query Account --output text; }
ecr_registry() { echo "$(account_id).dkr.ecr.${AWS_REGION}.amazonaws.com"; }
image_uri() { echo "$(ecr_registry)/${ECR_REPO}:${IMAGE_TAG}"; }
default_vpc_id() {
  aws ec2 describe-vpcs --filters Name=is-default,Values=true --query 'Vpcs[0].VpcId' --output text
}

# Subredes del laboratorio: subredes por defecto (públicas) de la VPC por defecto.
# Se excluye la AZ use1-az3 de us-east-1, que tiene capacidad limitada y no soporta
# todos los tipos de recursos nuevos. Se toman 2 subredes (2 AZ) para que ECS pueda
# elegir dónde colocar la tarea. Resultado: "subnet-aaa,subnet-bbb"
lab_subnets() {
  aws ec2 describe-subnets \
    --filters Name=vpc-id,Values="$(default_vpc_id)" Name=default-for-az,Values=true \
    --query 'Subnets[?AvailabilityZoneId!=`use1-az3`] | sort_by(@,&AvailabilityZone)[:2].SubnetId' \
    --output text | tr '\t' ','
}
sg_id() {
  aws ec2 describe-security-groups \
    --filters Name=vpc-id,Values="$(default_vpc_id)" Name=group-name,Values="${SG_NAME}" \
    --query 'SecurityGroups[0].GroupId' --output text
}
