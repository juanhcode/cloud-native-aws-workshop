# ECS vs. EKS: ¿por qué ECS para este laboratorio?

| Criterio | Amazon ECS | Amazon EKS |
|---|---|---|
| Plano de control | Propio de AWS, **sin costo** | Kubernetes administrado, **USD 0,10 por hora por clúster** (~USD 73 al mes) |
| Modelo | Task Definition + Service (API de AWS) | Pods, Deployments, Services (API de Kubernetes) |
| Curva de aprendizaje | Baja: conceptos de AWS que ya conoces (IAM, VPC, CloudWatch) | Alta: Kubernetes, más add-ons (CNI, ingress, IRSA/Pod Identity) |
| Herramientas | AWS CLI, consola, CloudFormation/CDK/Terraform | kubectl, Helm, operadores, todo el ecosistema CNCF |
| Portabilidad | Específico de AWS | Kubernetes estándar: portable entre nubes y on-premises |
| Integración con IAM | Nativa (execution role y task role por tarea) | EKS Pod Identity / IRSA |
| Cómputo | Fargate, EC2, ECS Managed Instances | Fargate, EC2 (nodos administrados), Karpenter, EKS Auto Mode |
| Tiempo hasta la primera app | Minutos | Más largo (clúster, nodos, kubeconfig) |

## Cuándo elegir cada uno
- **ECS:** equipos pequeños o medianos, ya comprometidos con AWS, que quieren operar contenedores con la mínima carga operativa. También microservicios y APIs web.
- **EKS:** organizaciones que ya usan Kubernetes, necesitan portabilidad multinube, quieren el ecosistema CNCF (operadores, service mesh, GitOps con Argo CD) o tienen equipos de plataforma.

## Para este workshop
En 60 minutos queremos que cada participante despliegue algo **real** en su propia cuenta. Con ECS evitamos el costo del plano de control de EKS, el tiempo de creación del clúster (10–15 minutos) y la configuración de kubectl. Los conceptos que aprendes aquí (imagen, registro, definición declarativa, servicio que reconcilia el estado deseado, red awsvpc, roles por tarea) se trasladan directamente a Kubernetes.
