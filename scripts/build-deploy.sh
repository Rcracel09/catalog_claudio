#!/usr/bin/env bash
# Complete deployment script: builds, loads, and deploys app with authentication
set -euo pipefail

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

APP="${1:-}"
TAG="${2:-local}"
NAMESPACE="${3:-default}"

if [ -z "$APP" ]; then
  echo -e "${RED}Usage: $0 <app_folder> [tag] [namespace]${NC}"
  echo ""
  echo "Examples:"
  echo "  $0 app_draft"
  echo "  $0 app_draft latest"
  echo "  $0 app_draft v1.0.0 production"
  exit 1
fi

echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  Catalog App Builder & Deployer                           ║${NC}"
echo -e "${BLUE}║  with Integrated Authentication                           ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}📦 App:       ${GREEN}${APP}${NC}"
echo -e "${BLUE}🏷️  Tag:       ${GREEN}${TAG}${NC}"
echo -e "${BLUE}📍 Namespace: ${GREEN}${NAMESPACE}${NC}"
echo ""

# Verify app directory exists
if [ ! -d "$APP" ]; then
  echo -e "${RED}❌ Directory ${APP} not found${NC}"
  exit 1
fi

# Verify k8s/values.yaml exists
if [ ! -f "${APP}/k8s/values.yaml" ]; then
  echo -e "${RED}❌ ${APP}/k8s/values.yaml not found${NC}"
  echo -e "${YELLOW}💡 Each app needs a k8s/values.yaml file for deployment${NC}"
  exit 1
fi

# Check if shared auth library exists
if [ ! -d "shared/auth" ]; then
  echo -e "${RED}❌ shared/auth library not found${NC}"
  echo -e "${YELLOW}   Authentication library is required${NC}"
  exit 1
fi

# Auto-configure authentication if needed
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}Step 0: Checking Authentication Setup${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo ""

NEEDS_SETUP=false

# Check if vite.config has @shared alias
if [ -f "${APP}/vite.config.ts" ] || [ -f "${APP}/vite.config.js" ]; then
  VITE_CONFIG="${APP}/vite.config.ts"
  [ ! -f "$VITE_CONFIG" ] && VITE_CONFIG="${APP}/vite.config.js"
  
  if ! grep -q "@shared" "$VITE_CONFIG" 2>/dev/null; then
    echo -e "${YELLOW}⚠️  vite.config missing @shared alias${NC}"
    NEEDS_SETUP=true
  fi
fi

# Check if tsconfig has @shared paths
if [ -f "${APP}/tsconfig.app.json" ]; then
  if ! grep -q "@shared" "${APP}/tsconfig.app.json" 2>/dev/null; then
    echo -e "${YELLOW}⚠️  tsconfig.app.json missing @shared paths${NC}"
    NEEDS_SETUP=true
  fi
fi

# Check if main.tsx has AuthGuard
if [ -f "${APP}/src/main.tsx" ]; then
  if ! grep -q "AuthGuard" "${APP}/src/main.tsx" 2>/dev/null; then
    echo -e "${YELLOW}⚠️  main.tsx missing AuthGuard${NC}"
    NEEDS_SETUP=true
  fi
fi

if [ "$NEEDS_SETUP" = true ]; then
  echo -e "${BLUE}🔧 Auto-configuring authentication...${NC}"
  echo ""
  
  # Get Minikube IP
  MINIKUBE_IP=$(minikube ip 2>/dev/null || echo "192.168.49.2")
  
  # Add @shared alias to vite.config if needed
  if [ -f "${APP}/vite.config.ts" ]; then
    if ! grep -q "@shared" "${APP}/vite.config.ts"; then
      echo -e "${BLUE}  📝 Adding @shared alias to vite.config.ts${NC}"
      
      # Check if already imports path
      if ! grep -q "import path from 'path'" "${APP}/vite.config.ts"; then
        sed -i "1i import path from 'path'" "${APP}/vite.config.ts"
      fi
      
      # Add resolve.alias if not exists
      if ! grep -q "resolve:" "${APP}/vite.config.ts"; then
        sed -i "/plugins:/a\  resolve: {\n    alias: {\n      '@shared': path.resolve(__dirname, '../shared')\n    }\n  }," "${APP}/vite.config.ts"
      elif ! grep -q "alias:" "${APP}/vite.config.ts"; then
        sed -i "/resolve:/a\    alias: {\n      '@shared': path.resolve(__dirname, '../shared')\n    }," "${APP}/vite.config.ts"
      fi
    fi
  fi
  
  # Update tsconfig.app.json
  if [ -f "${APP}/tsconfig.app.json" ]; then
    if ! grep -q "@shared" "${APP}/tsconfig.app.json"; then
      echo -e "${BLUE}  📝 Adding @shared paths to tsconfig.app.json${NC}"
      
      # Create backup
      cp "${APP}/tsconfig.app.json" "${APP}/tsconfig.app.json.backup"
      
      # Add paths using python/node if available, otherwise manual
      if command -v python3 &> /dev/null; then
        python3 << 'PYTHON_SCRIPT'
import json, sys
with open(sys.argv[1], 'r') as f:
    config = json.load(f)
if 'compilerOptions' not in config:
    config['compilerOptions'] = {}
if 'baseUrl' not in config['compilerOptions']:
    config['compilerOptions']['baseUrl'] = '.'
if 'paths' not in config['compilerOptions']:
    config['compilerOptions']['paths'] = {}
config['compilerOptions']['paths']['@shared/*'] = ['../shared/*']
if 'include' in config and '../shared' not in config['include']:
    config['include'].append('../shared')
with open(sys.argv[1], 'w') as f:
    json.dump(config, f, indent=2)
PYTHON_SCRIPT
      fi
    fi
  fi
  
  # Add AuthGuard to main.tsx if not present
  if [ -f "${APP}/src/main.tsx" ]; then
    if ! grep -q "AuthGuard" "${APP}/src/main.tsx"; then
      echo -e "${BLUE}  📝 Adding AuthGuard to main.tsx${NC}"
      
      # Backup
      cp "${APP}/src/main.tsx" "${APP}/src/main.tsx.backup"
      
      # Add import
      if ! grep -q "from '@shared/auth'" "${APP}/src/main.tsx"; then
        sed -i "/import.*from 'react'/a import { AuthGuard } from '@shared/auth'" "${APP}/src/main.tsx"
      fi
      
      # Wrap App with AuthGuard (simple approach)
      sed -i 's/<App \/>/<AuthGuard>\n      <App \/>\n    <\/AuthGuard>/g' "${APP}/src/main.tsx"
    fi
  fi
  
  echo -e "${GREEN}  ✅ Authentication setup completed${NC}"
  echo ""
else
  echo -e "${GREEN}✅ Authentication already configured${NC}"
  echo ""
fi

# Step 1: Build and Load
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}Step 1/2: Building and Loading Image${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo ""

if ! ./scripts/build-and-load-image.sh "$APP" "$TAG"; then
  echo -e "${RED}❌ Build failed${NC}"
  exit 1
fi

echo ""
echo -e "${GREEN}✅ Build completed successfully${NC}"
echo ""

# Step 2: Deploy
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}Step 2/2: Deploying to Kubernetes${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo ""

if ! ./scripts/deploy-app.sh "$APP" "$NAMESPACE"; then
  echo -e "${RED}❌ Deployment failed${NC}"
  exit 1
fi

echo ""
echo -e "${GREEN}✅ Deployment completed successfully${NC}"
echo ""

# Summary
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}🎉 Deployment Summary${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo ""

# Get Minikube IP
MINIKUBE_IP=$(minikube ip 2>/dev/null || echo "localhost")

# Get pod status
POD_STATUS=$(kubectl get pods -n "$NAMESPACE" -l "app=${APP//_/-}" --no-headers 2>/dev/null | head -1 || echo "")

if [ -n "$POD_STATUS" ]; then
  echo -e "${BLUE}📊 Pod Status:${NC}"
  echo "   $POD_STATUS"
  echo ""
fi

# Get service and NodePort
SERVICE_NAME="${APP//_/-}-svc"
NODE_PORT=$(kubectl get svc "$SERVICE_NAME" -n "$NAMESPACE" -o jsonpath='{.spec.ports[0].nodePort}' 2>/dev/null || echo "")

if [ -n "$NODE_PORT" ]; then
  echo -e "${GREEN}🌐 App URL: http://${MINIKUBE_IP}:${NODE_PORT}${NC}"
  echo ""
fi

# Auth info
echo -e "${BLUE}🔐 Authentication:${NC}"
echo -e "   Login URL: ${GREEN}http://${MINIKUBE_IP}:30300/login${NC}"
echo -e "   Status: ${GREEN}Automatically configured${NC}"
echo ""

# Useful commands
echo -e "${BLUE}📋 Useful Commands:${NC}"
echo -e "   View logs:    ${YELLOW}kubectl logs -n ${NAMESPACE} -l app=${APP//_/-} -f${NC}"
echo -e "   View pods:    ${YELLOW}kubectl get pods -n ${NAMESPACE} -l app=${APP//_/-}${NC}"
echo -e "   Describe:     ${YELLOW}kubectl describe pod -n ${NAMESPACE} -l app=${APP//_/-}${NC}"
echo -e "   Open browser: ${YELLOW}minikube service ${SERVICE_NAME} -n ${NAMESPACE}${NC}"
echo ""

# Check if authentication service is accessible
echo -e "${BLUE}🔍 Verifying authentication service...${NC}"
if curl -s -o /dev/null -w "%{http_code}" "http://${MINIKUBE_IP}:30300/api/auth" 2>/dev/null | grep -q "405\|200"; then
  echo -e "   ${GREEN}✅ Authentication service is accessible${NC}"
else
  echo -e "   ${YELLOW}⚠️  Warning: Authentication service may not be running${NC}"
  echo -e "   ${YELLOW}   Make sure projeto_ltp_labs is deployed and accessible${NC}"
fi

echo ""
echo -e "${GREEN}🚀 All done! Your app is ready.${NC}"
