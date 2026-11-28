# AWS Fargate explicado

**Fargate** es un motor de cómputo *serverless* para contenedores. Tú defines **CPU, memoria, imagen y red**, y AWS aprovisiona, parchea y escala la infraestructura subyacente. No hay instancias EC2 que administrar, ni AMIs, ni agentes de ECS que actualizar.

## Modelo de ejecución
- Cada **tarea** corre en su propio entorno aislado (microVM): no comparte kernel con tareas de otros clientes.
- Red `awsvpc`: cada tarea recibe su **propia ENI** dentro de tu subred, con IP privada y, si lo pides, IP pública. Los Security Groups se aplican **por tarea**.
- Se paga **por segundo** (mínimo 1 minuto) de vCPU y GB solicitados, desde que empieza la descarga de la imagen hasta que la tarea termina.
- Combinaciones válidas: desde 0,25 vCPU/0,5 GB hasta 32 vCPU/244 GB.
- Almacenamiento efímero de 20 GB por tarea (ampliable a 200 GB).

## Ventajas
- Cero gestión de servidores: sin parches del sistema operativo, sin escalar el clúster.
- Seguridad: aislamiento por tarea y menor superficie de ataque.
- Pago exacto por lo que la tarea solicita.

## Consideraciones
- Por vCPU-hora es más caro que EC2 con buena utilización. Para cargas estables y grandes, conviene evaluar EC2, ECS Managed Instances o Savings Plans.
- No hay acceso al host: no admite contenedores privilegiados ni GPU (para eso se usa EC2).
- **Fargate Spot:** hasta un 70 % más barato, pero AWS puede interrumpir la tarea con un aviso de 2 minutos. Sirve para cargas tolerantes a interrupciones.

## Costo del laboratorio (us-east-1, Linux x86)
`0,25 vCPU × USD 0,04048 + 0,5 GB × USD 0,004445 ≈ USD 0,0123 por hora`, más la IPv4 pública (USD 0,005 por hora): **unos USD 0,017 por hora**.
