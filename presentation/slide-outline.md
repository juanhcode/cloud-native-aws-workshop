# Guion de diapositivas: Cloud Native en AWS (22 diapositivas)

Archivo: `Cloud-Native-en-AWS-Workshop.pptx` (plantilla oficial AWS Architecture Icons — `Template.pptx` —, iconos y grupos oficiales de AWS). Los comandos de las diapositivas 12–18 son copia literal de `docs/workshop-guide.md` (probados en CloudShell). Cada diapositiva tiene notas completas del presentador con explicación, transiciones y preguntas.

| # | Hora | Bloque | Título | Visual |
|---|---|---|---|---|
| 1 | 2:00 | Introducción | Cloud Native en AWS: Diseña y construye tu primera arquitectura | Portada SBG |
| 2 | 2:03 | Introducción | Al terminar, tu app estará en Internet sobre AWS Fargate | 3 tarjetas: qué, servicios, resultado |
| 3 | 2:06 | Introducción | ¿Qué significa Cloud Native? | 6 principios (Key steps) |
| 4 | 2:10 | Ecosistema | Panorama del ecosistema Cloud Native | CNCF, Kubernetes, Containers, Serverless, Platform Eng., Observabilidad |
| 5 | 2:15 | Ecosistema | Amazon ECS vs. Amazon EKS | Tabla comparativa |
| 6 | 2:20 | Ecosistema | ¿Por qué AWS Fargate? | Costo de nuestra tarea ≈ USD 0,017/h |
| 7 | 2:25 | Arquitectura | La arquitectura que construiremos | Diagrama completo con iconos AWS |
| 8 | 2:30 | Arquitectura | Roadmap: seis pasos, unos 60 minutos | ECR → IAM → ECS → Task Def → Fargate → Validación |
| 9 | 2:32 | Arquitectura | Diseño de red: el camino de un paquete | Internet → IGW → subred → SG → ENI → contenedor |
| 10 | 2:35 | Arquitectura | Flujo de despliegue: Build → Push → Pull → Run → Validate | 5 etapas |
| 11 | 2:37 | Arquitectura | Roles y permisos | Execution Role vs. Task Role |
| 12 | 2:40 | Laboratorio | Preparación de CloudShell | Comandos de la Parte A + punto de control |
| 13 | 2:45 | Laboratorio | Publicar la imagen en Amazon ECR | Parte B |
| 14 | 3:00 | Laboratorio | Rol de ejecución y ECS Cluster | Partes C y D |
| 15 | 3:10 | Laboratorio | Configurar la Task Definition | Extracto del JSON + registro |
| 16 | 3:15 | Laboratorio | Desplegar el servicio en Fargate | Parte E |
| 17 | 3:28 | Laboratorio | Validar la aplicación | Captura real de la app en Fargate |
| 18 | 3:40 | Validación | Logs y troubleshooting | Tabla síntoma → causa |
| 19 | 3:55 | Cierre | De laboratorio a producción (conceptual) | ALB, HTTPS, Auto Scaling, multi-AZ, CI/CD, Secrets Manager |
| 20 | — | Cierre | Novedades 2026 en AWS y Cloud Native | 6 novedades con fuente oficial |
| 21 | 3:57 | Cierre | Recursos y siguientes pasos | QR del repositorio + recordatorio de limpieza |
| 22 | 3:59 | Cierre | ¡Gracias! | Portada de cierre |
