# Novedades y tendencias Cloud Native (noviembre de 2026)

Segmento de **10–15 minutos**. Solo anuncios **disponibles** (GA) y publicados en fuentes oficiales. Fecha de consulta: 28 de noviembre de 2026.

## 1. ECS: Auto Scaling más rápido (métricas de 20 segundos)
- **Qué es:** el target tracking por CPU y memoria de los servicios ECS admite métricas con resolución de 20 s, en lugar de 60 s.
- **Por qué importa:** en el benchmark de AWS, el tiempo para disparar un scale-out bajó de 363 s a 86 s.
- **Qué resuelve:** picos de tráfico que llegaban antes que las tareas nuevas.
- **Relación con el lab:** nuestro servicio tiene `desired-count 1`. En la arquitectura de producción, el paso siguiente es Service Auto Scaling sobre ese mismo servicio.
- **Fuente:** <https://aws.amazon.com/about-aws/whats-new/2026/06/amazon-ecs-faster-autoscaling/>

## 2. Despliegues ECS más controlables: circuit breaker configurable, Early Success y pausa
- **Qué es:** en 2026, ECS añadió umbrales configurables al deployment circuit breaker (por cantidad o porcentaje de tareas, julio), *Early Success Criteria* para completar un rolling deployment con un porcentaje de tareas sanas (septiembre) y el hook `PAUSE` con la API `ContinueServiceDeployment` (mayo).
- **Por qué importa:** los despliegues seguros se vuelven configuración, no scripts propios.
- **Qué resuelve:** rollbacks lentos o despliegues que se atascan.
- **Relación con el lab:** nuestro `create-service` ya activa `deploymentCircuitBreaker={enable=true,rollback=true}`, y en el reto F6 vemos el rolling deployment real.
- **Fuentes:** <https://aws.amazon.com/about-aws/whats-new/2026/07/amazon-ecs-circuit-breaker-settings/> · <https://aws.amazon.com/about-aws/whats-new/2026/09/amazon-ecs-deployments-early-success/> · <https://aws.amazon.com/about-aws/whats-new/2026/05/amazon-ecs-pause-continue-deployments/>

## 3. Amazon ECS Express Mode con Task Definitions propias
- **Qué es:** Express Mode crea un servicio listo para producción (balanceador, HTTPS, auto scaling) a partir de una imagen. Desde julio de 2026 acepta Task Definitions personalizadas.
- **Por qué importa:** reduce la configuración necesaria para pasar de "un contenedor" a "un servicio con URL y HTTPS".
- **Qué resuelve:** el trabajo repetitivo de montar ALB, listeners, target groups y escalado.
- **Relación con el lab:** hoy construimos cada pieza a mano para entenderla. Express Mode automatiza la evolución hacia producción que mostramos al final.
- **Fuente:** <https://aws.amazon.com/about-aws/whats-new/2026/07/amazon-ecs-express-mode-custom-task-def/>

## 4. Fargate crece: tareas de 32 vCPU y montajes tmpfs
- **Qué es:** tareas Fargate de hasta 32 vCPU con 60, 120 o 244 GiB, en x86 y ARM (junio de 2026), y montajes `tmpfs` en memoria (enero de 2026).
- **Por qué importa:** cargas grandes (procesamiento por lotes, inferencia en CPU) ya caben en Fargate sin administrar EC2, y `tmpfs` permite usar un root filesystem de solo lectura.
- **Relación con el lab:** usamos la tarea más pequeña (0,25 vCPU, 0,5 GB). El mismo modelo escala hasta 32 vCPU cambiando dos campos de la Task Definition.
- **Fuentes:** <https://aws.amazon.com/about-aws/whats-new/2026/06/amazon-ecs-fargate-32vcpu/> · <https://aws.amazon.com/about-aws/whats-new/2026/01/amazon-ecs-tmpfs-mounts-aws-fargate-managed-instances/>

## 5. CNCF (KubeCon NA 2026, Salt Lake City): infraestructura abierta para IA y agentes
- **Qué es:** CNCF anunció la graduación de Kubeflow, la versión 1.0 de llm-d, HAMi en incubación y nuevos proyectos sandbox orientados a inferencia y agentes autónomos. El programa añadió un track de *AI Inference + Agentic*.
- **Por qué importa:** el ecosistema Cloud Native se está convirtiendo en la plataforma estándar para ejecutar cargas de IA en producción.
- **Relación con el lab:** los mismos principios (contenedores inmutables, orquestación declarativa, observabilidad) son la base para desplegar modelos y agentes.
- **Fuente:** <https://www.cncf.io/announcements/2026/11/10/cncf-hits-major-milestones-with-global-community-growth-record-industry-investment-and-a-new-generation-of-projects-to-build-ai-systems-in-production/>
