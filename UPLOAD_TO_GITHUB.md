# Upload this project to GitHub

Target repository: https://github.com/vengadeshkumar123/vscart-ecommerce-gitops

The repository should be empty before the first push. Do not upload the ZIP file itself; upload the extracted folder contents.

## Option A – Git command line (recommended)

1. Extract `vscart-ecommerce-gitops.zip`.
2. Open a terminal inside the extracted `vscart-ecommerce-gitops` folder.
3. Run:

```bash
git init
git branch -M main
git add .
git commit -m "Initial VS Cart e-commerce GitOps project"
git remote add origin https://github.com/vengadeshkumar123/vscart-ecommerce-gitops.git
git push -u origin main
```

4. Authenticate using Git Credential Manager or the GitHub browser sign-in prompt. Do not put a personal access token directly into a command or commit it to a file.

## Option B – GitHub website

1. Open the target repository.
2. Choose **Add file → Upload files**.
3. Extract the ZIP on your computer.
4. Drag the contents inside the `vscart-ecommerce-gitops` folder into the upload area (not the ZIP file itself).
5. Commit the upload to `main`.

## After upload

- Open the repository and confirm `client/`, `server/`, `k8s/`, `scripts/`, `Jenkinsfile`, `README.md` and `DEVOPS.md` are at the repository root.
- Do not run Jenkins or Argo CD yet. First update the real RDS endpoint and DuckDNS hostname, verify database schema and create Kubernetes secrets as described in `DEVOPS.md`.
