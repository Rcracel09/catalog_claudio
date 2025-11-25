#!/usr/bin/env bash
set -euo pipefail

APP="$1"         # e.g. app_draft
CHART_DIR="charts/"
RELEASE_NAME="catalog-release"
NAMESPACE="${2:-default}"

if [ -z "$APP" ]; then
  echo "usage: $0 <app_folder> [namespace]"
  exit 1
fi

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${BLUE}🚀 Deploying ${APP}${NC}"

APP_DIR="${APP}"
VALUES_FILE="${APP_DIR}/k8s/values.yaml"

if [ ! -f "${VALUES_FILE}" ]; then
  echo -e "${RED}❌ Cannot find per-app values at ${VALUES_FILE}${NC}"
  exit 2
fi

# Get Minikube IP automatically
if command -v minikube &> /dev/null; then
  MINIKUBE_IP=$(minikube ip 2>/dev/null || echo "localhost")
else
  MINIKUBE_IP="localhost"
fi

# Auth configuration
LOGIN_URL="http://${MINIKUBE_IP}:30300/login"
AUTH_API_URL="http://${MINIKUBE_IP}:30300/api/auth"

echo -e "${BLUE}🔐 Auth Configuration:${NC}"
echo -e "   Login URL: ${LOGIN_URL}"
echo -e "   API URL: ${AUTH_API_URL}"
echo -e "   Namespace: ${NAMESPACE}"

# Create a merged helm values file that wraps app values under .Values.apps.<app>
TMP_VALUES="$(mktemp)"
cat > "${TMP_VALUES}" <<EOF
global:
  namespace: ${NAMESPACE}
  auth:
    loginUrl: "${LOGIN_URL}"
    apiUrl: "${AUTH_API_URL}"
    serviceName: "projeto-ltp-labs"
    servicePort: 30300

apps:
  ${APP}:
$(sed 's/^/    /' "${VALUES_FILE}")
EOF

echo -e "${BLUE}📋 Using merged values:${NC}"
cat "${TMP_VALUES}"
echo ""
echo -e "${BLUE}⚙️  Running helm upgrade --install...${NC}"

helm upgrade --install "${RELEASE_NAME}" "${CHART_DIR}" \
  --namespace "${NAMESPACE}" --create-namespace \
  -f "${TMP_VALUES}"

HELM_EXIT_CODE=$?

rm -f "${TMP_VALUES}"

if [ $HELM_EXIT_CODE -ne 0 ]; then
  echo -e "${RED}❌ Deployment failed${NC}"
  exit 1
fi

echo -e "${GREEN}✅ Deployed/updated ${APP} as part of release ${RELEASE_NAME}${NC}"
echo ""
echo -e "${BLUE}📊 Check status:${NC}"
echo -e "   kubectl get pods -n ${NAMESPACE} -l app=${APP//_/-}"
echo -e "   kubectl logs -n ${NAMESPACE} -l app=${APP//_/-}"
echo ""

# Get service info
SERVICE_NAME="${APP//_/-}-svc"
if kubectl get svc "${SERVICE_NAME}" -n "${NAMESPACE}" &>/dev/null; then
  SERVICE_INFO=$(kubectl get svc "${SERVICE_NAME}" -n "${NAMESPACE}" --no-headers)
  echo -e "${BLUE}🌐 Service Info:${NC}"
  echo "${SERVICE_INFO}"
  
  # Try to get NodePort if applicable
  NODE_PORT=$(kubectl get svc "${SERVICE_NAME}" -n "${NAMESPACE}" -o jsonpath='{.spec.ports[0].nodePort}' 2>/dev/null || echo "")
  if [ -n "$NODE_PORT" ]; then
    echo -e "${GREEN}🔗 Access URL: http://${MINIKUBE_IP}:${NODE_PORT}${NC}"
  fi
fi

echo ""
echo -e "${YELLOW}💡 Tip: To view in browser, use:${NC}"
echo -e "   minikube service ${SERVICE_NAME} -n ${NAMESPACE}"
