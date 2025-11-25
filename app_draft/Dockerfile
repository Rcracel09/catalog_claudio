# Stage 1: Build
FROM node:20-alpine AS builder

WORKDIR /app

# Copy shared auth library (will be in build context root)
COPY shared ./shared

# Copy package files
COPY package*.json ./

# Install dependencies
RUN npm ci

# Copy configuration files
COPY tsconfig*.json ./
COPY vite.config.* ./
COPY index.html ./
COPY eslint.config.js ./ 

# Copy source code and public folder
COPY src ./src
COPY public ./public

# Build args for authentication URLs (injected by build script)
ARG VITE_LOGIN_URL
ARG VITE_AUTH_API_URL

# Create .env file for build
RUN echo "VITE_LOGIN_URL=${VITE_LOGIN_URL}" > .env && \
    echo "VITE_AUTH_API_URL=${VITE_AUTH_API_URL}" >> .env

# Build the application
RUN npm run build

# Stage 2: Production
FROM nginx:alpine

# Copiar build para nginx
COPY --from=builder /app/dist /usr/share/nginx/html

# Configuração nginx
RUN echo 'server { \
    listen 80; \
    location / { \
        root /usr/share/nginx/html; \
        index index.html; \
        try_files $uri $uri/ /index.html; \
    } \
}' > /etc/nginx/conf.d/default.conf

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]