<a href="https://github.com/TechNaom"><picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/TechNaom/TechNaom/main/assets/brand/logo-dark.svg">
  <img src="https://raw.githubusercontent.com/TechNaom/TechNaom/main/assets/brand/logo-light.svg" alt="TechNaom AI R&amp;D Lab" height="44">
</picture></a>

# docker-k8s-terraform-poc

By **Manohar Papasani** ([@TechNaom](https://github.com/TechNaom)), GenAI Solution Architect.

One small API taken through **Docker → Kubernetes → Terraform**, to see how the three fit
together. Everything runs free in a GitHub Codespace; nothing to install locally, no cloud bill.

## The big picture

```mermaid
flowchart LR
    Code["app/main.py<br/>(your code)"] -->|Dockerfile| Image["Image<br/>pocapi:v1"]
    Image -->|docker run| Container["1 container"]
    Image -->|Deployment| Pods["3 pods, self-healing,<br/>rolling updates"]
    Pods --- Service["Service<br/>(one stable address)"]
    TF["Terraform<br/>main.tf"] -.->|creates| Cluster["Kubernetes cluster"]
    TF -.->|deploys| Pods
    Cluster --- Pods
```

| Tool | Question it answers | In this repo |
|---|---|---|
| **Docker** | How do I package my app so it runs the same everywhere? | [app/Dockerfile](app/Dockerfile) |
| **Kubernetes** | How do I keep many copies running, healthy, reachable and up to date? | [k8s/](k8s/) |
| **Terraform** | How do I create all the infrastructure from code, repeatably, and tear it down? | [terraform/main.tf](terraform/main.tf) |

## How to use this repo

You need a free GitHub account and a browser. Click **Code → Codespaces → Create codespace on main**, wait for the setup to finish, then run these in its terminal.

**Level 1, Docker**

```bash
docker build -t pocapi:v1 app
docker run -d --name poc -p 8000:8000 pocapi:v1
curl http://localhost:8000/
docker rm -f poc
```

**Level 2, Kubernetes**

```bash
kind create cluster --name poc --config kind-config.yaml
kind load docker-image pocapi:v1 --name poc
kubectl apply -f k8s/
kubectl -n poc rollout status deployment/pocapi
curl http://localhost:8080/                     # run it a few times and watch the pod name
curl -X POST http://localhost:8080/crash        # then: kubectl -n poc get pods
kubectl -n poc scale deployment/pocapi --replicas=5
```

Roll out a new version, then go back:

```bash
docker build -t pocapi:v2 app
kind load docker-image pocapi:v2 --name poc
sed 's/pocapi:v1/pocapi:v2/; s/"v1"/"v2"/' k8s/20-deployment.yaml | kubectl apply -f -
kubectl -n poc rollout status deployment/pocapi
kubectl -n poc rollout undo deployment/pocapi
```

Delete this cluster before Level 3, because both use port 8080:

```bash
kind delete cluster --name poc
```

**Level 3, Terraform**

```bash
cd terraform
terraform init
terraform apply        # type yes
curl http://localhost:8080/
terraform destroy      # type yes, removes everything
```

When you finish, stop the Codespace from [github.com/codespaces](https://github.com/codespaces) so it does not use up your free hours.

## The app

[app/main.py](app/main.py) is a tiny FastAPI service built to make the infrastructure
visible. Every response says **which pod answered** and **which version** is running:

| Endpoint | Shows |
|---|---|
| `GET /` | greeting (from a ConfigMap), version, pod name, whether the secret is set |
| `GET /healthz` | liveness: Kubernetes restarts the container if this fails |
| `GET /readyz` | readiness: Kubernetes only sends traffic when this passes |
| `POST /crash` | kills the process, to watch Kubernetes bring it back |

## Levels

Open the repo in a Codespace (**Code → Codespaces → Create**); Docker, kind, kubectl and
Terraform come preinstalled.

- **Level 1, Docker:** build the image, run a container, call it.
- **Level 2, Kubernetes:** create a local cluster with kind, deploy 3 replicas, then watch load balancing, self-healing, scaling, a rolling update and a rollback.
- **Level 3, Terraform:** one `terraform apply` builds the image, creates the cluster and deploys the app; `terraform destroy` removes everything.

Each level gets its commands and real output added as we run it.

## License

[Apache 2.0](LICENSE)
