pipeline {
  agent any
  options {
    timestamps()
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '20'))
  }
  environment {
    AWS_REGION = 'ap-south-1'
    AWS_ACCOUNT_ID = '113056210430'
    ECR_REGISTRY = '113056210430.dkr.ecr.ap-south-1.amazonaws.com'
    FRONTEND_REPO = 'vscart-frontend'
    BACKEND_REPO = 'vscart-backend'
    GITHUB_REPOSITORY = 'https://github.com/vengadeshkumar123/vscart-ecommerce-gitops.git'
    DEPLOY_BRANCH = 'main'
  }
  stages {
    stage('Checkout and CI loop guard') {
      steps {
        checkout scm
        script {
          env.GIT_SHA = sh(script: 'git rev-parse --short=12 HEAD', returnStdout: true).trim()
          env.COMMIT_MESSAGE = sh(script: 'git log -1 --pretty=%B', returnStdout: true).trim()
          env.SKIP_CI = env.COMMIT_MESSAGE.contains('[skip ci]') ? 'true' : 'false'
          env.IMAGE_TAG = "${env.BUILD_NUMBER}-${env.GIT_SHA}"
          env.FRONTEND_IMAGE = "${env.ECR_REGISTRY}/${env.FRONTEND_REPO}:${env.IMAGE_TAG}"
          env.BACKEND_IMAGE = "${env.ECR_REGISTRY}/${env.BACKEND_REPO}:${env.IMAGE_TAG}"
          echo "Commit ${env.GIT_SHA}; skip CI=${env.SKIP_CI}; image tag=${env.IMAGE_TAG}"
        }
      }
    }
    stage('Validate source') {
      when { expression { env.SKIP_CI != 'true' } }
      steps {
        sh '''
          set -eu
          node --check server/server.js
          for file in server/config/*.js server/models/*.js server/routes/*.js server/middleware/*.js server/seed.js; do
            node --check "$file"
          done
          npm install --prefix server --no-package-lock --no-audit --no-fund
          npm install --prefix client --no-package-lock --no-audit --no-fund
          npm run build --prefix client
        '''
      }
    }
    stage('Build container images') {
      when { expression { env.SKIP_CI != 'true' } }
      steps {
        sh '''
          set -eu
          docker build --pull -f client/Dockerfile -t "$FRONTEND_IMAGE" .
          docker build --pull -f server/Dockerfile -t "$BACKEND_IMAGE" .
        '''
      }
    }
    stage('Push images to Amazon ECR') {
      when { expression { env.SKIP_CI != 'true' } }
      steps {
        sh '''
          set -eu
          aws ecr get-login-password --region "$AWS_REGION" |
            docker login --username AWS --password-stdin "$ECR_REGISTRY"
          docker push "$FRONTEND_IMAGE"
          docker push "$BACKEND_IMAGE"
        '''
      }
    }
    stage('Update Kubernetes image tags in this repository') {
      when { expression { env.SKIP_CI != 'true' } }
      steps {
        withCredentials([usernamePassword(
          credentialsId: 'github-repo-write',
          usernameVariable: 'GITHUB_USER',
          passwordVariable: 'GITHUB_TOKEN'
        )]) {
          sh '''
            set -eu
            sed -i "s#image: .*vscart-frontend:.*#image: ${FRONTEND_IMAGE}#" k8s/base/frontend-deployment.yaml
            sed -i "s#image: .*vscart-backend:.*#image: ${BACKEND_IMAGE}#" k8s/base/backend-deployment.yaml

            git config user.name "vscart-jenkins"
            git config user.email "vscart-jenkins@users.noreply.github.com"
            git add k8s/base/frontend-deployment.yaml k8s/base/backend-deployment.yaml

            if git diff --cached --quiet; then
              echo "No image manifest changes to commit."
            else
              git commit -m "chore(gitops): deploy ${IMAGE_TAG} [skip ci]"
              cat > .git-askpass.sh <<'ASKPASS'
#!/bin/sh
case "$1" in
  *Username*) printf '%s\n' "$GITHUB_USER" ;;
  *Password*) printf '%s\n' "$GITHUB_TOKEN" ;;
  *) exit 1 ;;
esac
ASKPASS
              chmod 700 .git-askpass.sh
              GIT_ASKPASS="$WORKSPACE/.git-askpass.sh" GIT_TERMINAL_PROMPT=0 \
                git push "$GITHUB_REPOSITORY" HEAD:"$DEPLOY_BRANCH"
              rm -f .git-askpass.sh
            fi
          '''
        }
      }
    }
    stage('Deployment hand-off') {
      when { expression { env.SKIP_CI != 'true' } }
      steps {
        echo "CI published ${env.IMAGE_TAG}. Argo CD watches k8s/overlays/production and performs deployment."
      }
    }
    stage('Skip GitOps-generated commit') {
      when { expression { env.SKIP_CI == 'true' } }
      steps {
        echo 'This commit was created by Jenkins with [skip ci]. Skipping build to prevent a CI loop.'
      }
    }
  }
  post {
    always { sh 'docker image prune -f || true' }
    success { echo 'Pipeline completed.' }
    failure { echo 'Pipeline failed; check the stage logs. No kubectl deployment is performed by Jenkins.' }
  }
}
