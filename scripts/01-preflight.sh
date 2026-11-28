#!/usr/bin/env bash
# =============================================================================
# 01-preflight.sh — Verifica que el entorno está listo antes de crear recursos.
# No crea nada. Comprueba: identidad, región, AWS CLI, Docker, VPC por defecto,
# subredes públicas y disponibilidad de Fargate.
# =============================================================================
source "$(dirname "$0")/00-config.sh"

info "Identidad AWS"
aws sts get-caller-identity --query '{Cuenta:Account,Identidad:Arn}' --output table || die "Sin credenciales. En CloudShell esto no debería ocurrir."

info "Región: ${AWS_REGION}"
info "AWS CLI: $(aws --version 2>&1)"

info "Docker"
if command -v docker >/dev/null; then
  docker version --format 'Cliente {{.Client.Version}} | Engine {{.Server.Version}}' 2>/dev/null \
    && ok "Docker Engine disponible" \
    || warn "Docker CLI existe pero el Engine no responde (ver docs/troubleshooting.md, alternativa CodeBuild)"
else
  warn "Docker no está instalado (usa la alternativa CodeBuild: scripts/03b-build-with-codebuild.sh)"
fi

info "VPC por defecto"
VPC_ID="$(default_vpc_id)"
[[ "$VPC_ID" == vpc-* ]] || die "No existe VPC por defecto en ${AWS_REGION}. Créala con: aws ec2 create-default-vpc"
ok "VPC por defecto: ${VPC_ID}"

info "Internet Gateway"
IGW="$(aws ec2 describe-internet-gateways --filters Name=attachment.vpc-id,Values="$VPC_ID" --query 'InternetGateways[0].InternetGatewayId' --output text)"
[[ "$IGW" == igw-* ]] && ok "IGW: ${IGW}" || die "La VPC por defecto no tiene Internet Gateway"

info "Subredes públicas por defecto"
aws ec2 describe-subnets --filters Name=vpc-id,Values="$VPC_ID" Name=default-for-az,Values=true \
  --query 'sort_by(Subnets,&AvailabilityZone)[].{AZ:AvailabilityZone,AZ_ID:AvailabilityZoneId,Subred:SubnetId,IP_publica:MapPublicIpOnLaunch}' --output table
SUBNETS="$(lab_subnets)"
[[ -n "$SUBNETS" ]] || die "No se encontraron subredes por defecto"
ok "Subredes elegidas para el lab: ${SUBNETS}"

info "Fargate"
aws ecs describe-capacity-providers --capacity-providers FARGATE \
  --query 'capacityProviders[0].status' --output text | grep -q ACTIVE \
  && ok "Proveedor de capacidad FARGATE activo en ${AWS_REGION}" || die "Fargate no disponible"

info "Permisos básicos (solo lectura, no crea nada)"
aws ecs list-clusters --max-items 1 >/dev/null && ok "ecs:ListClusters"
aws ecr describe-repositories --max-items 1 >/dev/null && ok "ecr:DescribeRepositories"
aws iam get-role --role-name "${EXEC_ROLE_NAME}" >/dev/null 2>&1 && ok "Rol ${EXEC_ROLE_NAME} ya existe" || ok "iam: el rol ${EXEC_ROLE_NAME} aún no existe (se creará en el paso 04)"

ok "Preflight completo. Siguiente: ./scripts/02-create-ecr.sh"
