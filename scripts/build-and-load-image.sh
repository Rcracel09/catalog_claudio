#!/usr/bin/env bash
set -euo pipefail

APP="$1"      # e.g. app_draft
TAG="${2:-local}"

if [ -z "$APP" ]; then
  echo "usage: $0 <app_folder> [tag]"
  exit 1
fi

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${BLUE}🚀 Building ${APP}:${TAG}${NC}"

# Make sure minikube is running
if ! minikube status | grep -q "Running"; then
    echo -e "${BLUE}🚀 Starting Minikube...${NC}"
    minikube start
else
    echo -e "${GREEN}✓ Minikube is already running${NC}"
fi

# Get Minikube IP for auth configuration
MINIKUBE_IP=$(minikube ip)
echo -e "${BLUE}📡 Minikube IP: ${MINIKUBE_IP}${NC}"

# Auth URLs
LOGIN_URL="http://${MINIKUBE_IP}:30300/login"
AUTH_API_URL="http://${MINIKUBE_IP}:30300/api/auth"

echo -e "${BLUE}🔐 Auth Configuration:${NC}"
echo -e "   Login URL: ${LOGIN_URL}"
echo -e "   API URL: ${AUTH_API_URL}"

# Create temporary build context
BUILD_CONTEXT=$(mktemp -d)
echo -e "${BLUE}📁 Build context: ${BUILD_CONTEXT}${NC}"

# Copy shared auth library if it exists
if [ -d "shared" ]; then
  echo -e "${BLUE}📦 Copying shared auth library...${NC}"
  cp -r shared "${BUILD_CONTEXT}/"
fi

# Copy app files
echo -e "${BLUE}📋 Copying app files...${NC}"
cp -r "${APP}"/* "${BUILD_CONTEXT}/"

# Check if Dockerfile exists
if [ ! -f "${BUILD_CONTEXT}/Dockerfile" ]; then
  echo -e "${YELLOW}⚠️  No Dockerfile found in ${APP}, checking for Dockerfile...${NC}"
  
  if [ -f "Dockerfile" ]; then
    cp Dockerfile "${BUILD_CONTEXT}/Dockerfile"
    # Adjust COPY paths in Dockerfile
    sed -i 's|COPY ../shared|COPY shared|g' "${BUILD_CONTEXT}/Dockerfile" 2>/dev/null || \
      sed -i '' 's|COPY ../shared|COPY shared|g' "${BUILD_CONTEXT}/Dockerfile"
  else
    echo -e "${YELLOW}⚠️  Building without Dockerfile - using app's Dockerfile${NC}"
  fi
fi

# Use minikube's docker daemon
echo -e "${BLUE}🐳 Switching to Minikube Docker daemon...${NC}"
eval $(minikube -p minikube docker-env)

# Build the image with auth build args
echo -e "${BLUE}🔨 Building image...${NC}"
docker build \
  --build-arg VITE_LOGIN_URL="${LOGIN_URL}" \
  --build-arg VITE_AUTH_API_URL="${AUTH_API_URL}" \
  -t "${APP}:${TAG}" \
  "${BUILD_CONTEXT}"

BUILD_EXIT_CODE=$?

# Cleanup
rm -rf "${BUILD_CONTEXT}"

if [ $BUILD_EXIT_CODE -ne 0 ]; then
  echo -e "${RED}❌ Build failed${NC}"
  exit 1
fi

echo -e "${GREEN}✅ Built and loaded ${APP}:${TAG} into minikube${NC}"
echo -e "${BLUE}📋 Verify with: minikube image ls | grep ${APP}${NC}"
