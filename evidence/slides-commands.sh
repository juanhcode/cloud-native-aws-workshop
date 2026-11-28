#!/usr/bin/env bash
# Generado automáticamente: comandos EXACTOS de las diapositivas 12–18 de Cloud-Native-en-AWS-Workshop.pptx,
# en el orden de la presentación. Excluye solo `aws logs tail --follow` (deja la terminal esperando).
set -o pipefail
trap 'echo "!!! ERROR (línea $LINENO): $BASH_COMMAND"' ERR

echo "######## DIAPOSITIVA 12"
# A2. Identidad y región
aws sts get-caller-identity
echo "Región: $AWS_REGION"
# A3. Clonar el repositorio
cd ~
git clone https://github.com/juanhcode/cloud-native-aws-workshop.git
cd cloud-native-aws-workshop
# A4 y A5. Variables y preflight
source workshop.env
./scripts/01-preflight.sh

echo "######## DIAPOSITIVA 13"
# B1. Crear el repositorio
aws ecr create-repository \
  --repository-name "$ECR_REPO" \
  --image-scanning-configuration scanOnPush=true \
  --image-tag-mutability MUTABLE \
  --tags Key=Project,Value=CloudNativeWorkshop Key=Environment,Value=workshop
# B3. Construir
docker build --platform linux/amd64 -t cloud-native-demo:$IMAGE_TAG application/
# B4. Autenticarse
aws ecr get-login-password --region "$AWS_REGION" \
  | docker login --username AWS --password-stdin "$REGISTRY"
# B5. Etiquetar y publicar
docker tag cloud-native-demo:$IMAGE_TAG "$IMAGE_URI"
docker push "$IMAGE_URI"

echo "######## DIAPOSITIVA 14"
# C1. Rol vinculado (solo si falta)
aws iam get-role --role-name AWSServiceRoleForECS --query Role.Arn --output text \
  || aws iam create-service-linked-role --aws-service-name ecs.amazonaws.com
# C2 y C3. Task Execution Role
aws iam create-role \
  --role-name "$EXEC_ROLE_NAME" \
  --assume-role-policy-document file://iam/ecs-tasks-trust-policy.json \
  --tags Key=Project,Value=CloudNativeWorkshop Key=Environment,Value=workshop
aws iam attach-role-policy --role-name "$EXEC_ROLE_NAME" \
  --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy
# D1 y D2. Clúster y log group
aws ecs create-cluster \
  --cluster-name "$CLUSTER_NAME" \
  --capacity-providers FARGATE FARGATE_SPOT \
  --default-capacity-provider-strategy capacityProvider=FARGATE,weight=1 \
  --tags key=Project,value=CloudNativeWorkshop key=Environment,value=workshop
aws logs create-log-group --log-group-name "$LOG_GROUP" --tags Project=CloudNativeWorkshop,Environment=workshop
aws logs put-retention-policy --log-group-name "$LOG_GROUP" --retention-in-days 1

echo "######## DIAPOSITIVA 15"
# D4. Generar desde la plantilla y registrar
export EXEC_ROLE_ARN=$(aws iam get-role --role-name "$EXEC_ROLE_NAME" --query Role.Arn --output text)
sed -e "s|__TASK_FAMILY__|$TASK_FAMILY|g" \
    -e "s|__TASK_CPU__|256|g" \
    -e "s|__TASK_MEMORY__|512|g" \
    -e "s|__EXEC_ROLE_ARN__|$EXEC_ROLE_ARN|g" \
    -e "s|__CONTAINER_NAME__|$CONTAINER_NAME|g" \
    -e "s|__IMAGE_URI__|$IMAGE_URI|g" \
    -e "s|__CONTAINER_PORT__|$CONTAINER_PORT|g" \
    -e "s|__IMAGE_TAG__|$IMAGE_TAG|g" \
    -e "s|__LOG_GROUP__|$LOG_GROUP|g" \
    -e "s|__AWS_REGION__|$AWS_REGION|g" \
    task-definition/task-definition.json > task-definition/task-definition.rendered.json
python3 -m json.tool task-definition/task-definition.rendered.json > /dev/null && echo "JSON válido"
aws ecs register-task-definition \
  --cli-input-json file://task-definition/task-definition.rendered.json \
  --query 'taskDefinition.[family,revision,status]' --output text

echo "######## DIAPOSITIVA 16"
# E1. Subredes públicas (2 AZ)
export SUBNETS=$(aws ec2 describe-subnets \
  --filters Name=vpc-id,Values=$VPC_ID Name=default-for-az,Values=true \
  --query "Subnets[?AvailabilityZoneId!='use1-az3'] | sort_by(@,&AvailabilityZone)[:2].SubnetId" \
  --output text | tr '\t' ',')
echo "$SUBNETS"
# E2. Security Group: solo TCP 8080
export SG_ID=$(aws ec2 create-security-group \
  --group-name "$SG_NAME" \
  --description "Workshop Cloud Native - acceso HTTP a cloud-native-demo" \
  --vpc-id "$VPC_ID" \
  --tag-specifications 'ResourceType=security-group,Tags=[{Key=Name,Value=cndemo-sg},{Key=Project,Value=CloudNativeWorkshop},{Key=Environment,Value=workshop}]' \
  --query GroupId --output text)
echo "$SG_ID"
aws ec2 authorize-security-group-ingress --group-id "$SG_ID" \
  --protocol tcp --port "$CONTAINER_PORT" --cidr 0.0.0.0/0

echo "######## DIAPOSITIVA 16"
# E3. Crear el ECS Service
aws ecs create-service \
  --cluster "$CLUSTER_NAME" \
  --service-name "$SERVICE_NAME" \
  --task-definition "$TASK_FAMILY" \
  --desired-count 1 \
  --launch-type FARGATE \
  --platform-version LATEST \
  --network-configuration "awsvpcConfiguration={subnets=[$SUBNETS],securityGroups=[$SG_ID],assignPublicIp=ENABLED}" \
  --deployment-configuration "deploymentCircuitBreaker={enable=true,rollback=true},maximumPercent=200,minimumHealthyPercent=100" \
  --enable-ecs-managed-tags --propagate-tags SERVICE \
  --tags key=Project,value=CloudNativeWorkshop key=Environment,value=workshop \
  --query 'service.[serviceName,status,desiredCount]' --output text
# E4. Esperar (~60 s en la prueba real)
aws ecs wait services-stable --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" && echo "Servicio estable"

echo "######## DIAPOSITIVA 17"
# F2. Tarea
export TASK_ARN=$(aws ecs list-tasks --cluster "$CLUSTER_NAME" --service-name "$SERVICE_NAME" --query 'taskArns[0]' --output text)
# F3. Tarea → ENI → IP pública
export ENI_ID=$(aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks "$TASK_ARN" \
  --query "tasks[0].attachments[0].details[?name=='networkInterfaceId'].value | [0]" --output text)
export PUBLIC_IP=$(aws ec2 describe-network-interfaces --network-interface-ids "$ENI_ID" \
  --query 'NetworkInterfaces[0].Association.PublicIp' --output text)
echo "http://$PUBLIC_IP:$CONTAINER_PORT"
# F4. Probar
curl -s "http://$PUBLIC_IP:$CONTAINER_PORT/health"; echo
curl -s "http://$PUBLIC_IP:$CONTAINER_PORT/info" | python3 -m json.tool
# F5. Logs
aws logs tail "$LOG_GROUP" --since 15m --format short

echo "######## DIAPOSITIVA 18"
# Diagnóstico completo (solo lectura)
./scripts/09-troubleshooting.sh
# Eventos del servicio (lo primero)
aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" --query 'services[0].events[:5].message' --output text
# Logs en vivo (Ctrl+C para salir)

echo "######## FIN DE LA PRESENTACIÓN"
