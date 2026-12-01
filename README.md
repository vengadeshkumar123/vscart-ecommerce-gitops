# VS Cart – E-commerce with Jenkins CI/CD and Argo CD GitOps

A full-stack demo e-commerce application using React + Vite, Node.js + Express and MySQL. The delivery design uses **one GitHub repository** for application source, Jenkins pipeline and Kubernetes desired state.

## Repository
`https://github.com/vengadeshkumar123/vscart-ecommerce-gitops`

## Architecture

```text
Developer push
    |
    v
GitHub (this single repository)
    |
    v
Jenkins CI
  - validate backend JavaScript
  - build frontend
  - build frontend + backend Docker images
  - push immutable tags to Amazon ECR
  - update image tags under k8s/base/
  - commit with [skip ci] to prevent a pipeline loop
    |
    v
GitHub main branch (Kubernetes desired state)
    |
    v
Argo CD (watches k8s/overlays/production)
    |
    v
Existing kubeadm Kubernetes cluster on AWS EC2
    |
    +--> frontend Pods (NGINX + React)
    +--> backend Pods (Express API)
    +--> existing Amazon RDS MySQL
```

Jenkins performs CI and publishes GitOps changes. **Argo CD alone reconciles Kubernetes**; Jenkins does not SSH to nodes or run `kubectl apply` for application deployment.

## Application features
- Product catalogue with 48 fictional sample/demo products across 12 categories
- Product descriptions, brands, MRP, selling price, discounts, stock, ratings and category images
- Registration/login with JWT
- Product search/filtering, shopping cart, checkout and order history
- Admin product and order management

Product names/brands and reviews in the seed data are demonstration data, not real retailer listings. The payment workflow is simulated; no real card payment is processed.

## Project structure

```text
vscart-ecommerce-gitops/
├── client/                 # React + Vite storefront
├── server/                 # Express API, models, routes and MySQL access
├── k8s/
│   ├── base/               # Deployments, Services, ConfigMap, Ingress
│   ├── overlays/production # Argo CD sync target
│   ├── argocd/             # Argo CD Application
│   └── platform/           # cert-manager ClusterIssuer
├── scripts/                # ECR, secrets, DNS and cluster setup helpers
├── Jenkinsfile             # CI + GitOps image tag update
├── README.md
└── DEVOPS.md
```

## Existing AWS resources to reuse
- AWS account: `113056210430`
- Region: `ap-south-1`
- Existing self-managed Kubernetes control-plane and worker EC2 instances
- Existing Amazon RDS MySQL database `vscart` (confirm endpoint/schema before rollout)
- ECR repositories: `vscart-frontend` and `vscart-backend` (create only if missing)

Do not recreate RDS or run destructive SQL. Back up the existing database before any schema change. The checked-in runtime schema uses the camelCase columns expected by current models/routes. `CREATE TABLE IF NOT EXISTS` does not alter tables that already exist.

## Local development
Requirements: Node.js 20+, npm and a MySQL database.

```bash
cp .env.example server/.env
# Edit server/.env with your DB endpoint/user/password and a strong JWT_SECRET. For RDS, set DB_SSL=true.
npm run install:all
npm run dev:server
# In another terminal:
npm run dev:client
```

Frontend: http://localhost:5173  
API health: http://localhost:5000/api/health

## Seed sample products safely
Set `SEED_ADMIN_PASSWORD` and `SEED_CUSTOMER_PASSWORD` in the environment before running:

```bash
npm run seed
```

The seed inserts missing products and demo accounts. It does **not** delete existing users, products or orders. Existing rows with matching product names are left unchanged. Do not use demo passwords outside a local/demo environment.

## CI/CD setup overview

IAM policy examples for the Jenkins ECR push role and Kubernetes ECR pull role are in `iam/`. Review and attach the appropriate policy to the existing EC2 IAM roles; do not create unnecessary long-lived access keys.

1. Create the empty public GitHub repository with this name/URL.
2. Upload the contents of this ZIP to its `main` branch.
3. Configure Jenkins multibranch/pipeline job for this repository and add a GitHub push webhook.
4. Give the Jenkins agent Docker, AWS CLI v2, Git and Node.js 20.
5. Attach an EC2 IAM role or AWS credentials with ECR push permissions for account `113056210430`.
6. Add Jenkins username/password credential ID `github-repo-write` (GitHub username + fine-grained PAT with Contents: Read and write on this repository).
7. Confirm the two ECR repositories exist.
8. Run the first successful Jenkins build; it creates image tags and commits them to `k8s/base/`.
9. Create the Kubernetes DB Secret and ECR pull secret; update the ConfigMap with the real RDS endpoint.
10. Apply `k8s/argocd/application.yaml` once to the existing Argo CD installation.

See [DEVOPS.md](DEVOPS.md) for commands and order.

## Domain, TLS and Google
- Register a free DuckDNS subdomain, e.g. `vscart-demo.duckdns.org`.
- Point its A record to the public IP of the worker node hosting ingress. Prefer an Elastic IP so it does not change.
- Install ingress-nginx and cert-manager using the scripts only after checking the cluster does not already have them.
- Open inbound TCP 80 and 443 to the ingress node in its AWS Security Group.
- Replace `REPLACE_WITH_DUCKDNS_HOSTNAME` in `k8s/base/ingress.yaml`, `k8s/base/configmap.yaml`, `client/index.html`, `client/public/robots.txt` and `client/public/sitemap.xml`.
- Verify HTTP-01 challenge using the staging issuer first, then use `letsencrypt-prod`.
- Verify the final HTTPS site in Google Search Console and submit `/sitemap.xml`. Google Search Console and indexing are free; indexing/ranking is not guaranteed or immediate.

## Security and production caveats
This is a portfolio/learning project, not a production payment platform. Before serving real customers, add a real payment gateway, robust authorization tests, password reset/email verification, database backups and restore drills, image vulnerability scanning, Kubernetes NetworkPolicies, monitoring/alerts, secret management and reviewed schema migrations. Rotate any credential that was ever committed. Never commit `.env`, DB passwords, JWT secrets, GitHub tokens, DuckDNS tokens or AWS access keys.
