# Multi-stage Dockerfile for Catalog Apps with Authentication
# This Dockerfile is designed to work with the build scripts that
# automatically copy the shared auth library into the build context

# Build stage
FROM node:20-alpine AS builder

WORKDIR /app

# Copy shared auth library (will be in build context root)
COPY shared ./shared

# Copy package files
COPY package*.json ./

# Install dependencies
RUN npm ci --only=production && \
    npm ci --only=development

# Copy configuration files
COPY tsconfig*.json ./
COPY vite.config.* ./
COPY index.html ./

# Copy source code
COPY src ./src
COPY public ./public 2>/dev/null || true

# Build args for authentication URLs
# These are injected by build scripts automatically
ARG VITE_LOGIN_URL
ARG VITE_AUTH_API_URL

# Create .env file for build
RUN echo "VITE_LOGIN_URL=${VITE_LOGIN_URL}" > .env && \
    echo "VITE_AUTH_API_URL=${VITE_AUTH_API_URL}" >> .env

# Build the application
RUN npm run build

# Production stage
FROM nginx:alpine

# Copy build artifacts
COPY --from=builder /app/dist /usr/share/nginx/html

# Copy nginx configuration if exists in app
COPY nginx.conf /etc/nginx/conf.d/default.conf 2>/dev/null || true

# Create nginx default config if not provided
RUN if [ ! -f /etc/nginx/conf.d/default.conf ]; then \
    echo 'server {' > /etc/nginx/conf.d/default.conf && \
    echo '    listen 80;' >> /etc/nginx/conf.d/default.conf && \
    echo '    server_name localhost;' >> /etc/nginx/conf.d/default.conf && \
    echo '    root /usr/share/nginx/html;' >> /etc/nginx/conf.d/default.conf && \
    echo '    index index.html;' >> /etc/nginx/conf.d/default.conf && \
    echo '    location / {' >> /etc/nginx/conf.d/default.conf && \
    echo '        try_files $uri $uri/ /index.html;' >> /etc/nginx/conf.d/default.conf && \
    echo '    }' >> /etc/nginx/conf.d/default.conf && \
    echo '}' >> /etc/nginx/conf.d/default.conf; \
    fi

# Expose port
EXPOSE 80

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost/ || exit 1

CMD ["nginx", "-g", "daemon off;"]
