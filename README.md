# E-Catalog

To deploy a new app run: `./scripts/build-deploy.sh <app_name> <tag> <namespace>`.

## Integrated authentication

**IMPORTANT:** All apps requires authentication via `projeto_ltp_labs`.

Each app verifies if the user is authenticated. If he doesn't, he's redirected to:
```
http://$(MINIKUBE_IP):30300/login
```

---

In this file, you'll find:

1. High-level design (quick overview)

2. Minikube + Docker workflow

3. Directory layout (what goes where)

4. The umbrella Helm chart (files you should create)

5. Example per-submodule k8s/values.yaml (what each app must provide)

6. Small helper scripts to build, load images and to deploy a single app

7. How to add a new app or update an existing app

## 1. High-level design (quick overview)

1. `catalog/` repository contains:

    - an umbrella Helm chart (e.g. `charts/catalog/`) which iterates `.Values.apps` and creates k8s `Deployment`, `Service`, and optional `Ingress`.

    - every app is a Git submodule inside `catalog/`.

    - each app submodule includes a `k8s/values.yaml` (the single source of truth per app).

2. A small script assembles the values and calls `helm upgrade --install` to deploy only selected app(s).

1. The Helm templates use Helm's `required` function to force certain variables to exist for every app (e.g., `image`, `port`, `replicas`).

## 2. Minikube & Docker workflow (local)

Use one of these two workflows:

### Option A — Build and load into minikube:
```
# from catalog root
minikube start

# build image (example for app_draft)
docker build -t app_draft:local ./app_draft
minikube image load app_draft:local
```


### Option B — use minikube Docker daemon (build directly into minikube):

```
eval $(minikube docker-env)
docker build -t app_draft:local ./app_draft
# no push needed
```

Then your Helm values will reference image app_draft:local.

## 3. Recommended repo layout (catalog)
```
catalog/
├─ charts/
│  └─ catalog/        # umbrella chart
│     ├─ Chart.yaml
│     ├─ values.yaml
│     └─ templates/
│        ├─ deployment.yaml
│        ├─ service.yaml
│        └─ ingress.yaml      # optional
├─ scripts/
│  ├─ build-and-load-image.sh
│  └─ deploy-app.sh
├─ app_draft/          # git submodule (your react app)
│  ├─ k8s/
│  │  └─ values.yaml   # per-app config — required structure
│  └─ Dockerfile ...
└─ README.md
```

## 4. Umbrella Helm chart — minimal implementation

The **umbrella Helm chart** acts as the centralized deployment mechanism for all applications (submodules) included in the `catalog` repository.
Its purpose is to define a single, reusable chart that dynamically deploys any number of apps by iterating over a shared `.Values.apps` object.
Each app provides its own configuration file (usually `k8s/values.yaml`), and the chart ensures all required fields exist before deploying.

This chart lives under `catalog/charts/catalog/` and contains the following key files:

---

`catalog/charts/catalog/Chart.yaml`

This is the chart metadata file.

It declares the chart’s name, type, version, and a short description.

Helm uses this file to identify and manage the chart.

``` yaml
apiVersion: v2
name: catalog
description: Umbrella chart to deploy apps from submodules
type: application
version: 0.1.0
appVersion: "1.0"
```

**Purpose:**

Defines the chart’s identity and metadata; it does not affect runtime behavior.

---

`catalog/charts/catalog/values.yaml`

This file sets default values for the chart.

By default, it initializes an empty apps: map.

Each submodule (application) will populate this map dynamically when deployed.

``` yaml
apps: {}
global:
  namespace: default
```

**Purpose:**

- Serves as the base values file for Helm.

- Defines the structure Helm expects (apps being the parent object for each app).

- You can place global settings here that apply to all apps (e.g. namespace or labels).

---

`catalog/charts/catalog/templates/deployment.yaml`

This template is responsible for generating Kubernetes Deployment resources for each app.

The file iterates through all entries in `.Values.apps` and creates a deployment for every enabled app.

It also uses Helm’s `required` function to ensure that key values (`image`, `port`) are defined for each app before attempting deployment.

If any required field is missing, Helm will stop and display a clear error message.

Key features:

- Dynamically generates one Deployment per app.

- Validates that each app defines `image` and `port`.

- Allows optional parameters such as environment variables, resources, and replica counts.

**Purpose:**
Turns configuration data into a running `Deployment` object for each submodule while enforcing basic validation rules.

---

`catalog/charts/catalog/templates/service.yaml`

This file defines the Service object for each deployed application.
It exposes the app’s port inside the cluster and optionally defines its access type (`ClusterIP`, `NodePort`, or `LoadBalancer`).

The template loops through `.Values.apps`, creating a Service for every enabled app and linking it to the corresponding Deployment via matching labels.

**Purpose:**
Provides stable, discoverable endpoints for each app inside the Kubernetes cluster.

---

`catalog/charts/catalog/templates/ingress.yaml` (optional)

This optional template creates an Ingress resource for apps that define ingress settings in their values file.

If an app includes fields such as `ingress.host` or `ingress.path`, the chart will automatically generate an ingress rule for it.

This enables external (browser) access to the application when an ingress controller is active in Minikube.

**Purpose:**
Manages HTTP routing for apps that should be accessible outside the cluster.

---

In summary:
This Helm chart provides a flexible, modular structure that can deploy any number of web applications.

It guarantees that each app follows a consistent deployment pattern and that required parameters (image, port, replicas) are always defined.


## 5. Example per-submodule config (`app_draft/k8s/values.yaml`)

Each submodule includes its own Kubernetes configuration file under `k8s/values.yaml`.

This file describes how that specific app should be deployed — its image name, number of replicas, exposed ports, and optional settings such as environment variables and resource limits.

An example structure:

``` yaml
image: app_draft:local
replicas: 1
port: 5173

env:
  NODE_ENV: "production"

resources:
  limits:
    cpu: "500m"
    memory: "256Mi"
  requests:
    cpu: "100m"
    memory: "64Mi"

serviceType: NodePort

ingress:
  host: app-draft.local
  path: /
  class: nginx
```

Purpose:

- Provides all deployment parameters required by the umbrella chart.

- Defines how this specific app should run (container image, port, environment).

- Allows customization without touching the umbrella chart itself.

When deployed, the helper script automatically wraps this file under the Helm path `.Values.apps.<app_name>`.

For example, the `app_draft` configuration above becomes:

```yaml
apps:
  app_draft:
    image: app_draft:local
    port: 5173
    replicas: 1
    ...
```

This structure allows the umbrella Helm chart to iterate over multiple apps and deploy each independently, while maintaining a consistent and predictable configuration format across all submodules.

## 6. Helper scripts

Put these under catalog/scripts/.

### A. Build and load image (for an app) — build-and-load-image.sh

Make it executable: `chmod +x scripts/build-and-load-image.sh`

### B. Deploy a single app script — `deploy-app.sh`


Use it like:

```
# from catalog/scripts
./deploy-app.sh app_draft default
```

What this script does:

- reads `app_draft/k8s/values.yaml`

- wraps it under `apps: {app_draft: <that YAML>}`

- calls `helm upgrade --install` with that merged YAML — only that app will have values in `.Values.apps`, so only those resources are created by the chart.

## 7. How to add a new app and launch it (workflow)

1. Add the new app repository as a submodule inside `catalog/`:

```
git submodule add https://.../new_app.git new_app
```

2. Inside `new_app/`, add `k8s/values.yaml` with at least:

```yaml
image: new_app:local
port: 8080
replicas: 1
```


3. Build and load image to minikube:

From catalog/ root:
```
./scripts/build-and-load-image.sh new_app local
```

4. Deploy with umbrella chart:

From catalog/ root:
```
./scripts/deploy-app.sh new_app default
```

To update an existing app:

- Rebuild Docker image and load into minikube.

- Re-run `deploy-app.sh` — Helm will detect changed image tag or you can `--set apps.app_draft.image=newtag` in the helm command.

If you prefer using image tags, bump image tag in `k8s/values.yaml` or pass `--set apps.app_draft.image=...` when invoking helm.