# Imagen de cloud-native-demo
# La imagen base se descarga desde Amazon ECR Public (mirror oficial de Docker Hub)
# para evitar los límites de descarga anónima de Docker Hub durante el workshop.
FROM public.ecr.aws/docker/library/node:22-alpine

ENV NODE_ENV=production \
    PORT=8080

WORKDIR /app

# Primero solo los manifiestos: aprovecha la caché de capas si el código cambia.
COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

COPY index.js ./

# Nunca ejecutar como root: la imagen oficial ya trae el usuario "node".
USER node

EXPOSE 8080
CMD ["node", "index.js"]
