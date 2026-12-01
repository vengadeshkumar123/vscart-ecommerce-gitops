# VS Cart DevOps Runbook – Single Repository GitOps

## 0. Important architecture rule
- One GitHub repository contains app code, Jenkinsfile and Kubernetes manifests.
- Jenkins: test/build images, push ECR images, commit updated image references.
- Argo CD: watches `k8s/overlays/production` and deploys the desired state.
- Do not add `kubectl apply` or SSH deployment commands to the Jenkins pipeline.
- Jenkins image update commits include `[skip ci]`; the pipeline guard skips them to avoid an infinite loop.

## 1. AWS values
- Account: `113056210430`
- Region: `ap-south-1`
- ECR repositories: `vscart-frontend`, `vscart-backend`
- Existing RDS database: `vscart`
- Keep existing Kubernetes EC2 instances, Calico and Argo CD.

Confirm the real RDS endpoint and database schema before changing anything. Take an RDS snapshot before any schema/migration work. The application expects the camelCase schema currently created by `server/config/db.js` (`users.isAdmin`, `products.countInStock`, `orders.userId`, `orders.items` JSON, etc.). The SQL file is aligned to those models. Do not apply a different snake_case schema to the existing database.

## 2. Create ECR repositories if missing
From a terminal with AWS CLI configured for account 113056210430:

```bash
aws sts get-caller-identity
AWS_REGION=ap-south-1 bash scripts/create-ecr-repositories.sh
```

Jenkins agent needs Docker daemon access and ECR push permissions. Prefer an EC2 instance profile/IAM role over long-lived AWS access keys. Review `iam/jenkins-ecr-push-policy.json` and attach the equivalent policy to the Jenkins EC2 role. The Kubernetes node role needs pull permissions from `iam/kubernetes-ecr-pull-policy.json` to refresh the namespace pull secret.

## 3. Jenkins
Requirements on the Jenkins agent:
- Git, Docker CLI + daemon, AWS CLI v2, Node.js 20/npm.
- IAM role with ECR push permissions.
- Jenkins credential `github-repo-write`: type Username with password; username = GitHub username, password = fine-grained GitHub PAT. Grant repository Contents read/write for this repo.
- Jenkins pipeline configured from this repository's `Jenkinsfile`.
- Configure GitHub webhook to trigger on push, or use periodic polling if webhook cannot reach Jenkins.

First run builds both images and commits versioned image tags into `k8s/base/frontend-deployment.yaml` and `k8s/base/backend-deployment.yaml`. That commit is marked `[skip ci]`.

## 4. Kubernetes prerequisites
Check current cluster first:

```bash
kubectl get nodes -o wide
kubectl get pods -A
kubectl get ingressclass
kubectl get crd | grep cert-manager || true
```

Do not install duplicate ingress or cert-manager components. If absent, review and run:
```bash
bash scripts/install-ingress-nginx.sh
bash scripts/install-cert-manager.sh
```

The ingress-nginx script uses host networking so the ingress controller can receive public HTTP/HTTPS on standard ports 80/443. It will need to run on the worker node and that node's EC2 Security Group must allow inbound TCP 80 and 443. Verify there is no existing service/process binding those ports first. For a cluster using an existing ALB or another ingress controller, adapt the Ingress class/controller instead of installing a second one.

## 5. DuckDNS and TLS
1. Register a subdomain at https://www.duckdns.org/ and obtain its update token.
2. Associate the subdomain with the public IPv4 of the worker node that receives ingress traffic. An Elastic IP is recommended. Do not paste the DuckDNS token into GitHub or chat.
3. On the host that will update DNS:
   ```bash
   export DUCKDNS_TOKEN='set-in-your-shell-only'
bash scripts/update-duckdns.sh your-subdomain
   ```
4. Confirm DNS resolves to the ingress node and ports 80/443 are reachable externally.
5. Replace all `REPLACE_WITH_DUCKDNS_HOSTNAME` placeholders with the full hostname, without `https://`.
6. cert-manager ClusterIssuer uses the supplied email `vengadeshk134@gmail.com`.
7. Start with `letsencrypt-staging` for validation. After HTTP-01 succeeds, change the Ingress annotation to `letsencrypt-prod` and let cert-manager issue the trusted certificate.

Let's Encrypt HTTP-01 requires the hostname to resolve publicly to the ingress and TCP port 80 to be reachable. Do not expect certificate issuance while the hostname/IP/port path is incorrect.

## 6. Create secrets (never commit values)
After Jenkins has pushed the first images, create the namespace and app secret from a trusted terminal with kubectl:

```bash
bash scripts/create-k8s-secrets.sh
```

The script prompts for existing RDS username/password and a new JWT secret. It writes only to Kubernetes Secret `vscart-db-secret`. The namespace is `vscart`.

ECR image pulls:
- The manifests reference `imagePullSecrets: ecr-registry-secret`.
- ECR authorization tokens expire after 12 hours.
- Refresh before deployment using:
  ```bash
  AWS_REGION=ap-south-1 bash scripts/refresh-ecr-pull-secret.sh
  ```
- The command must run with an IAM identity allowed to retrieve an ECR token and a kubectl context for the cluster. For example, on the control-plane host, schedule it every 6 hours with cron after verifying the script path and IAM role: `0 */6 * * * AWS_REGION=ap-south-1 /absolute/path/scripts/refresh-ecr-pull-secret.sh >> /var/log/vscart-ecr-refresh.log 2>&1`. Do not assume a static ECR token will remain valid.

Update the non-secret ConfigMap values in `k8s/base/configmap.yaml`:
- `DB_HOST`: exact existing RDS endpoint
- `CLIENT_URL`: `https://your-subdomain.duckdns.org`

## 7. Bootstrap Argo CD
After a successful Jenkins build has replaced `:bootstrap` image references and the required Kubernetes secrets exist:

```bash
kubectl apply -f k8s/argocd/application.yaml
kubectl -n argocd get applications
kubectl -n vscart get pods,svc,ingress
```

Argo CD auto-sync is enabled. It watches `main` at `k8s/overlays/production`.

## 8. Validation
```bash
kubectl -n vscart rollout status deployment/vscart-frontend
kubectl -n vscart rollout status deployment/vscart-backend
kubectl -n vscart get pods -o wide
kubectl -n vscart get ingress
kubectl -n vscart describe certificate vscart-tls
```

Test:
- `/api/health` returns 200
- `/api/ready` returns 200 when RDS is reachable
- storefront and product catalogue load
- register/login, cart, checkout demo, orders and admin workflows work
- HTTPS certificate is Ready
- Search Console verifies ownership and sitemap submission

## 9. Remove the old gocart deployment (only after the new VS Cart app is healthy)
First inspect the old application and resources:
```bash
kubectl -n argocd get applications
kubectl -n vscart get deployments,services
```
If the old Argo CD Application is still named `gocart`, remove that old application only after confirming the new `vscart` application is Healthy and the public site works:
```bash
kubectl -n argocd delete application gocart
# If old resources remain (check their names/labels first), remove only the old gocart Deployment/Service.
kubectl -n vscart get all -l app=gocart
```
Do not delete the namespace, RDS instance, or shared ECR pull secret.

## 10. Rollback
Revert the Jenkins image-tag commit in GitHub. Argo CD sees the previous desired image tags and syncs them. Kubernetes Deployment revisions are also retained for operational rollback, but Git should remain the source of truth.

## 11. Current limitations
- Payment is simulated; no real card processing.
- Product catalogue data and brands are fictional demo content.
- External category images require outbound internet and may change; use owned images/object storage for production.
- The existing RDS schema must be verified before first rollout; `CREATE TABLE IF NOT EXISTS` does not transform an existing incompatible schema.
