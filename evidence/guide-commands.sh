#!/usr/bin/env bash
# Generado automáticamente: bloques ```bash de docs/workshop-guide.md (Partes A–F, sin F6),
# en el mismo orden. Se usa para la prueba integral: ejecutar la guía LITERAL en CloudShell.
set -o pipefail
trap 'echo "!!! ERROR (línea $LINENO): $BASH_COMMAND"' ERR

echo "######## BLOQUE 1: aws sts get-caller-identity"
aws sts get-caller-identity
echo "Región: $AWS_REGION"
aws --version
docker version --format 'Docker client={{.Client.Version}} engine={{.Server.Version}}'

echo "######## BLOQUE 2: cd ~"
cd ~
git clone https://github.com/juanhcode/cloud-native-aws-workshop.git
cd cloud-native-aws-workshop
ls

echo "######## BLOQUE 3: source workshop.env"
source workshop.env

echo "######## BLOQUE 4: ./scripts/01-preflight.sh"
./scripts/01-preflight.sh

echo "######## BLOQUE 5: aws ecr create-repository \"
aws ecr create-repository \
  --repository-name "$ECR_REPO" \
  --image-scanning-configuration scanOnPush=true \
  --image-tag-mutability MUTABLE \
  --tags Key=Project,Value=CloudNativeWorkshop Key=Environment,Value=workshop

echo "######## BLOQUE 6: aws ecr put-lifecycle-policy --repository-name "\$ECR_REPO" \"
aws ecr put-lifecycle-policy --repository-name "$ECR_REPO" \
  --lifecycle-policy-text '{"rules":[{"rulePriority":1,"description":"Conservar 5 imagenes","selection":{"tagStatus":"any","countType":"imageCountMoreThan","countNumber":5},"action":{"type":"expire"}}]}'

echo "######## BLOQUE 7: aws ecr describe-repositories --repository-names "\$ECR_REPO" \"
aws ecr describe-repositories --repository-names "$ECR_REPO" \
  --query 'repositories[0].repositoryUri' --output text

echo "######## BLOQUE 8: docker build --platform linux/amd64 -t cloud-native-demo:\$IMAGE_TAG ap"
docker build --platform linux/amd64 -t cloud-native-demo:$IMAGE_TAG application/

echo "######## BLOQUE 9: docker images cloud-native-demo"
docker images cloud-native-demo

echo "######## BLOQUE 10: aws ecr get-login-password --region "\$AWS_REGION" \"
aws ecr get-login-password --region "$AWS_REGION" \
  | docker login --username AWS --password-stdin "$REGISTRY"

echo "######## BLOQUE 11: docker tag cloud-native-demo:\$IMAGE_TAG "\$IMAGE_URI""
docker tag cloud-native-demo:$IMAGE_TAG "$IMAGE_URI"
docker push "$IMAGE_URI"

echo "######## BLOQUE 12: aws ecr describe-images --repository-name "\$ECR_REPO" \"
aws ecr describe-images --repository-name "$ECR_REPO" \
  --query 'imageDetails[].{Tag:imageTags[0],Bytes:imageSizeInBytes,Publicada:imagePushedAt}' --output table

echo "######## BLOQUE 13: aws iam get-role --role-name AWSServiceRoleForECS --query Role.Arn --o"
aws iam get-role --role-name AWSServiceRoleForECS --query Role.Arn --output text \
  || aws iam create-service-linked-role --aws-service-name ecs.amazonaws.com

echo "######## BLOQUE 14: cat iam/ecs-tasks-trust-policy.json"
cat iam/ecs-tasks-trust-policy.json
aws iam create-role \
  --role-name "$EXEC_ROLE_NAME" \
  --assume-role-policy-document file://iam/ecs-tasks-trust-policy.json \
  --tags Key=Project,Value=CloudNativeWorkshop Key=Environment,Value=workshop

echo "######## BLOQUE 15: aws iam attach-role-policy --role-name "\$EXEC_ROLE_NAME" \"
aws iam attach-role-policy --role-name "$EXEC_ROLE_NAME" \
  --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy

echo "######## BLOQUE 16: aws iam list-attached-role-policies --role-name "\$EXEC_ROLE_NAME" --ou"
aws iam list-attached-role-policies --role-name "$EXEC_ROLE_NAME" --output table
export EXEC_ROLE_ARN=$(aws iam get-role --role-name "$EXEC_ROLE_NAME" --query Role.Arn --output text)
echo "$EXEC_ROLE_ARN"

echo "######## BLOQUE 17: aws ecs create-cluster \"
aws ecs create-cluster \
  --cluster-name "$CLUSTER_NAME" \
  --capacity-providers FARGATE FARGATE_SPOT \
  --default-capacity-provider-strategy capacityProvider=FARGATE,weight=1 \
  --tags key=Project,value=CloudNativeWorkshop key=Environment,value=workshop

echo "######## BLOQUE 18: aws logs create-log-group --log-group-name "\$LOG_GROUP" --tags Project"
aws logs create-log-group --log-group-name "$LOG_GROUP" --tags Project=CloudNativeWorkshop,Environment=workshop
aws logs put-retention-policy --log-group-name "$LOG_GROUP" --retention-in-days 1

echo "######## BLOQUE 19: aws ecs describe-clusters --clusters "\$CLUSTER_NAME" --query 'clusters"
aws ecs describe-clusters --clusters "$CLUSTER_NAME" --query 'clusters[0].[clusterName,status]' --output text

echo "######## BLOQUE 20: cat task-definition/task-definition.json"
cat task-definition/task-definition.json

echo "######## BLOQUE 21: export EXEC_ROLE_ARN=\$(aws iam get-role --role-name "\$EXEC_ROLE_NAME" "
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

echo "######## BLOQUE 22: export SUBNETS=\$(aws ec2 describe-subnets \"
export SUBNETS=$(aws ec2 describe-subnets \
  --filters Name=vpc-id,Values=$VPC_ID Name=default-for-az,Values=true \
  --query "Subnets[?AvailabilityZoneId!='use1-az3'] | sort_by(@,&AvailabilityZone)[:2].SubnetId" \
  --output text | tr '\t' ',')
echo "$SUBNETS"

echo "######## BLOQUE 23: export SG_ID=\$(aws ec2 create-security-group \"
export SG_ID=$(aws ec2 create-security-group \
  --group-name "$SG_NAME" \
  --description "Workshop Cloud Native - acceso HTTP a cloud-native-demo" \
  --vpc-id "$VPC_ID" \
  --tag-specifications 'ResourceType=security-group,Tags=[{Key=Name,Value=cndemo-sg},{Key=Project,Value=CloudNativeWorkshop},{Key=Environment,Value=workshop}]' \
  --query GroupId --output text)
echo "$SG_ID"

aws ec2 authorize-security-group-ingress --group-id "$SG_ID" \
  --protocol tcp --port "$CONTAINER_PORT" --cidr 0.0.0.0/0

echo "######## BLOQUE 24: export SG_ID=\$(aws ec2 describe-security-groups --filters Name=vpc-id,"
export SG_ID=$(aws ec2 describe-security-groups --filters Name=vpc-id,Values=$VPC_ID Name=group-name,Values=$SG_NAME --query 'SecurityGroups[0].GroupId' --output text)

echo "######## BLOQUE 25: aws ecs create-service \"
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

echo "######## BLOQUE 26: aws ecs wait services-stable --cluster "\$CLUSTER_NAME" --services "\$SE"
aws ecs wait services-stable --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" && echo "Servicio estable"

echo "######## BLOQUE 27: aws ecs describe-services --cluster "\$CLUSTER_NAME" --services "\$SERVI"
aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$SERVICE_NAME" \
  --query 'services[0].{Estado:status,Deseadas:desiredCount,Corriendo:runningCount,Pendientes:pendingCount,Rollout:deployments[0].rolloutState}' --output table

echo "######## BLOQUE 28: export TASK_ARN=\$(aws ecs list-tasks --cluster "\$CLUSTER_NAME" --servi"
export TASK_ARN=$(aws ecs list-tasks --cluster "$CLUSTER_NAME" --service-name "$SERVICE_NAME" --query 'taskArns[0]' --output text)
aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks "$TASK_ARN" \
  --query 'tasks[0].{Estado:lastStatus,Salud:healthStatus,AZ:availabilityZone}' --output table

echo "######## BLOQUE 29: export ENI_ID=\$(aws ecs describe-tasks --cluster "\$CLUSTER_NAME" --tas"
export ENI_ID=$(aws ecs describe-tasks --cluster "$CLUSTER_NAME" --tasks "$TASK_ARN" \
  --query "tasks[0].attachments[0].details[?name=='networkInterfaceId'].value | [0]" --output text)
export PUBLIC_IP=$(aws ec2 describe-network-interfaces --network-interface-ids "$ENI_ID" \
  --query 'NetworkInterfaces[0].Association.PublicIp' --output text)
echo "http://$PUBLIC_IP:$CONTAINER_PORT"

echo "######## BLOQUE 30: curl -s "http://\$PUBLIC_IP:\$CONTAINER_PORT/health"; echo"
curl -s "http://$PUBLIC_IP:$CONTAINER_PORT/health"; echo
curl -s "http://$PUBLIC_IP:$CONTAINER_PORT/info" | python3 -m json.tool

echo "######## BLOQUE 31: aws logs tail "\$LOG_GROUP" --since 15m --format short"
aws logs tail "$LOG_GROUP" --since 15m --format short

echo "######## FIN DE LA GUÍA"
