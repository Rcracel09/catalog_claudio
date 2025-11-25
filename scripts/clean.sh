APP="$1"      # e.g. app_draft
RELEASE_NAME="$2"
TAG="${3:-local}"
NAMESPACE=${4:-default}

if [ -z "$APP" ]; then
  echo "usage: $0 <app_folder> [tag]"
  exit 1
fi


# Uninstall the release (removes Deployment/Service/etc.)
helm uninstall "${RELEASE_NAME}" -n "${NAMESPACE}" --ignore-not-found

# Double-check nothing remains for this app
kubectl delete all -l app="${APP}" -n "${NAMESPACE}" --ignore-not-found
kubectl get all -n "${NAMESPACE}"

# Use minikube's docker to delete the built image
eval $(minikube -p minikube docker-env)
docker image rm -f "${APP}:${TAG}" || true
docker image prune -f

#sudo sed -i.bak '/app-draft\.local/d' /etc/hosts

# Full cluster reset (wipes everything) Linux
# minikube delete
# minikube start

# Full cluster reset (wipes everything) Windows
# minikube delete
# minikube start --driver=docker
# minikube docker-env
# eval $(minikube -p minikube docker-env)