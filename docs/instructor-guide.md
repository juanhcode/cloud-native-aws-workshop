# Guía del instructor: Cloud Native en AWS

**28 de noviembre de 2026 · 2:00–4:00 p. m. (GMT-5) · Univalle sede Villa Campestre, Tuluá**
Organiza: AWS Student Builder Group – Universidad del Valle

## Antes del evento (checklist)

**Una semana o un día antes**
- [ ] Enviar a los asistentes: "Trae tu portátil y tu cuenta AWS con acceso a la consola (de preferencia un usuario IAM con AdministratorAccess, no el usuario raíz) y verifica que puedes abrir CloudShell en us-east-1".
- [ ] Repositorio público: <https://github.com/juanhcode/cloud-native-aws-workshop>. Preparar un QR del enlace.

**El día del evento (30 minutos antes)**
- [ ] Wi-Fi del salón: abrir `http://<IP>:8080` desde la red de la universidad. Si el puerto 8080 está bloqueado, los asistentes verificarán con `curl` desde CloudShell (que siempre funciona) o con los datos móviles.
- [ ] En tu cuenta: `cndemo-service` corriendo como **demo de respaldo**. Obtener la IP con `./scripts/08-verify-deployment.sh`.
- [ ] Pestañas abiertas: presentación, CloudShell (us-east-1), consola de ECS en `cndemo-cluster`, CloudWatch Logs `/ecs/cndemo` y la guía `docs/workshop-guide.md` en GitHub.
- [ ] Fuente grande en CloudShell (engranaje → Font size: Large) y tema oscuro.
- [ ] 1–2 ayudantes del Core Team circulando durante el laboratorio.

## Agenda (120 minutos)

| Hora | Segmento | Diapositivas | Objetivo |
|---|---|---|---|
| 2:00–2:10 | Bienvenida y contexto | 1–3 | Qué construiremos y qué significa Cloud Native |
| 2:10–2:25 | Ecosistema, ECS vs. EKS y Fargate | 4–6 | Saber elegir la plataforma |
| 2:25–2:40 | Diseño de la arquitectura | 7–11 | Entender cada componente antes de construirlo |
| 2:40–3:40 | **Workshop práctico** | 12–16 | Cada asistente despliega en su cuenta |
| 3:40–3:55 | Validación y troubleshooting | 17–18 | Probar, leer logs y depurar errores reales |
| 3:55–4:00 | Cierre | 19–22 | Evolución a producción, recursos y **limpieza** |

> Las novedades de 2026 (`docs/trends-2026.md`) tienen su propia diapositiva (20) y además se intercalan en la 4 (ecosistema), la 6 (Fargate) y la 19 (producción), y suman 10–12 minutos en total. **No se explica Docker desde cero.**

---

### 2:00–2:10 · Bienvenida y contexto
- **Explicar:** el objetivo es que al final del día cada persona tenga una URL pública servida por su propio contenedor en Fargate.
- **Mostrar:** la app de respaldo corriendo en tu cuenta (diapositiva 2), para que vean el resultado desde el primer minuto.
- **Pedir:** que abran la consola de AWS e inicien CloudShell **ya**. La primera vez tarda 1–2 minutos en aprovisionarse.
- **Pregunta:** "¿Quién ha desplegado un contenedor fuera de su computador? ¿Dónde?"

### 2:10–2:25 · Ecosistema Cloud Native, ECS vs. EKS y Fargate
- **Explicar:** el panorama de la CNCF y dónde encaja cada pieza. ECS frente a EKS según costo del plano de control, curva de aprendizaje y portabilidad. Fargate como cómputo serverless.
- **Novedades 2026 (5 min):** Fargate de 32 vCPU, KubeCon NA 2026 e IA (ver `trends-2026.md`).
- **Preguntas:** "Si tu equipo tiene 3 personas y todo está en AWS, ¿ECS o EKS?" y "¿Qué pierdes al no tener acceso al servidor?"

### 2:25–2:40 · Diseño de la arquitectura
- **Explicar:** el diagrama completo (diapositiva 7), la red (VPC por defecto, subred pública, IGW, SG solo 8080), el flujo build → push → pull → run → validate y los roles.
- **Insistir en:** Task Execution Role ≠ Task Role. Hoy **no** creamos Task Role.
- **Pregunta:** "¿Por qué la tarea necesita IP pública aunque nadie la visitara?" (Respuesta: para descargar la imagen de ECR sin NAT.)
- **Comando en vivo:** A3 + A4 (clonar y `source workshop.env`), mientras se explica la red.

### 2:40–3:40 · Workshop práctico (todos ejecutan)
Proyecta tu CloudShell y **ejecuta cada bloque con ellos**. Ritmo sugerido:

| Min | Parte | Bloques de la guía | Punto de control (pedir que levanten la mano) |
|---|---|---|---|
| 0–5 | A | A2, A5 (preflight) | Ven `[OK] Preflight completo` |
| 5–20 | B | B1–B6 | `describe-images` muestra `v1` |
| 20–27 | C | C1–C4 | `AmazonECSTaskExecutionRolePolicy` asociada |
| 27–37 | D | D1–D4 | `cndemo-task 1 ACTIVE` |
| 37–50 | E | E1–E4 | `Servicio estable` |
| 50–60 | F | F1–F4 | **La app abre en el navegador** 🎉 |

- **Mientras `docker build` y `services-stable` esperan:** muestra la consola de ECS (pestañas Tasks y Events) para que vean los estados de la tarea.
- **Si alguien se atrasa:** que use el atajo de la parte (`./scripts/0X-*.sh`). Los scripts son idempotentes.
- **Plan de rescate total:** `for s in 02 03 04 05 06 07 08; do ./scripts/$s-*.sh || break; done` (en la prueba real tardó ~3 minutos).

### 3:40–3:55 · Validación y troubleshooting
- **Demo en vivo de un error controlado (5 min)** en tu cuenta:
  1. Registra una revisión con una imagen inexistente: `IMAGE_TAG=no-existe` → el script 06 se niega ("La imagen ... no existe en ECR"). Primera lección: validar antes de desplegar.
  2. Elimina la regla del SG (`aws ec2 revoke-security-group-ingress --group-id $SG_ID --protocol tcp --port 8080 --cidr 0.0.0.0/0`) → `curl` da timeout → vuelve a agregarla con `./scripts/07-create-service.sh`.
- **Mostrar:** `./scripts/09-troubleshooting.sh` y `aws logs tail --follow` mientras alguien recarga la página.
- **Reto F6 (opcional):** cambiar el mensaje y desplegar `v2`. Observar el rolling deployment y el **cambio de IP**: esto conecta con el ALB de la diapositiva 19.

### 3:55–4:00 · Cierre
- Arquitectura de producción (ALB, HTTPS, Auto Scaling, multi-AZ, CI/CD, Secrets Manager) y novedades: auto scaling a 20 s, circuit breaker configurable y Express Mode.
- **LIMPIEZA OBLIGATORIA:** `./scripts/10-cleanup.sh` antes de salir del salón (o esa misma noche).
- Recursos, QR del repositorio y foto grupal.

## Errores previsibles y respuesta rápida

| Error | Respuesta |
|---|---|
| CloudShell no abre o la región está vacía | Seleccionar us-east-1 en la consola y abrir una nueva pestaña de CloudShell. |
| Cuenta nueva: `Unable to assume the service linked role` | Paso C1. Ya está incluido en el script 04. |
| `docker: Cannot connect to the Docker daemon` | Acciones → Reiniciar AWS CloudShell. |
| Variables vacías tras inactividad | `cd ~/cloud-native-aws-workshop && source workshop.env` |
| Cuenta con verificación pendiente o suspendida | Que trabaje en pareja con otra persona. |
| `AccessDenied` (cuenta de laboratorio con SCP restrictivas) | Trabajar en pareja; pedir `iam:PassRole` y permisos de ECS. |
| Wi-Fi bloquea el puerto 8080 | `curl` desde CloudShell o datos móviles. |
| Docker Hub `toomanyrequests` | No debería ocurrir: la imagen base viene de ECR Public. |

## Plan de contingencia
1. **Internet lento:** el build solo descarga ~50 MB de capas desde ECR Public. Si falla, trabajar en parejas.
2. **AWS con problemas en us-east-1:** cambiar a `us-east-2`: `export AWS_REGION=us-east-2` y luego `source workshop.env` (los scripts usan la región de la variable).
3. **Muchos asistentes sin cuenta:** demo guiada en tu cuenta. Ellos siguen la guía como lectura y la ejecutan en casa (costo < USD 0,05).
4. **Se acaba el tiempo:** saltar a los atajos desde la Parte C y priorizar llegar a la Parte F y a la limpieza.

## Recursos necesarios
- Proyector y audio; HDMI o USB-C.
- Portátil del instructor con la cuenta `juanhoyos` y la demo corriendo.
- Wi-Fi para unas 40 personas (CloudShell consume poco ancho de banda).
- QR del repositorio y de la encuesta de feedback.
