# Project Plan: Automated CI/CD Pipeline

## 1. Executive Summary

The Automated CI/CD Pipeline project is designed to transition software delivery from manual, error-prone releases to a fully automated, high-frequency deployment model. By containerizing applications with Docker and orchestrating the build, test, and release processes with Jenkins on Linux agents, this initiative targets a 60% reduction in lead time to production, an increase in deployment frequency from monthly to multiple times per day, and a reduction in deployment failure rates to under 5%. Implementing robust automated testing gates, environment segregation (Dev, Staging, Production), and single-command rollback capabilities will significantly minimize human error, improve system stability, and accelerate time-to-market.

* **Problem Statement:** Our current manual deployment process is slow, prone to human error, lacks consistent environment parity, and has no automated rollback mechanism, which limits release velocity.
* **Solution Statement:** Deploy a fully automated, containerized CI/CD pipeline using Jenkins and Docker across segregated Linux environments with branch-triggered pipelines and automated rollback mechanisms.

---

## 2. Technical Architecture

### Pipeline Architecture Flow
The diagram below illustrates the end-to-end flow from code commit to production deployment, including approval gates and rollback trigger paths.

```mermaid
graph TD
    A[Git Repository] -->|PR Open/Merge| B(Jenkins Webhook Trigger)
    B --> C{Pipeline Stage Gate}
    
    %% CI Stages
    C -->|Build & Test| D[Checkout Source]
    D --> E[Docker Build]
    D --> F[Run Unit Tests]
    F --> G[Static Code Analysis]
    
    %% CD Stages & Registry
    G -->|Pass| H[Tag & Push Docker Image]
    H --> I[(Docker Registry / Artifact Store)]
    
    %% Environment Promotions
    I --> J{Branch Check}
    J -->|develop branch| K[Auto-Deploy to Dev]
    J -->|release/* branch| L[Auto-Deploy to Staging]
    J -->|main branch / tag| M[Hold: Production Approval Gate]
    
    M -->|Approved by Lead| N[Deploy to Production]
    M -->|Rejected| O[Cancel Build]
    
    %% Rollback paths
    K -->|Health Check Fails| P[Trigger Rollback Script]
    L -->|Health Check Fails| P
    N -->|Health Check Fails| P
```

### Environment Topology and Promotion Flow
The diagram below represents our physical network segregation and promotion mechanics between environments.

```mermaid
graph LR
    subgraph Local Developer Environment
        DevEnv[Local Dev: Docker Compose]
    end

    subgraph Git Branch Strategy
        FeatBranch[feature/*] -->|PR open/merge| DevBranch[develop]
        DevBranch -->|Release Cut| ReleaseBranch[release/*]
        ReleaseBranch -->|PR merge / tag| MainBranch[main]
    end

    subgraph Environment Topology
        DevEnvServer[Dev Environment - Auto-Deploy]
        StagingServer[Staging Environment - Auto-Deploy]
        ProdServer[Production Environment - Gate Approval]
    end

    DevBranch -->|Web Hook Auto-Deploy| DevEnvServer
    ReleaseBranch -->|Web Hook Auto-Deploy| StagingServer
    MainBranch -->|Web Hook Trigger + Manual Approval| ProdServer
    
    DevEnvServer -->|Promote / Verify| StagingServer
    StagingServer -->|Promote / Verify| ProdServer
    
    ProdServer -->|Rollback Promo / Fallback| StagingServer
```

### Pipeline Design Decision
For this project, we select a **Declarative Pipeline** over a Scripted Pipeline.

#### Trade-offs & Justification
1. **Structure vs. Flexibility:** Declarative offers a strict, pre-defined structure with clear syntax (e.g. `pipeline`, `agent`, `stages`, `steps`) which makes it easier to read and maintain, whereas Scripted pipeline uses Groovy imperative code which can become complex, spaghetti code.
2. **Built-in Error Handling & Directives:** Declarative has built-in `post` conditions (`success`, `failure`, `always`) and directives like `parameters`, `environment`, and `when` that simplify configuration, whereas Scripted requires manually writing `try-catch-finally` blocks and complex logic.
3. **Syntax Validation & Blue Ocean Integration:** Declarative pipelines can be validated before execution and integrate seamlessly with Jenkins Blue Ocean UI for visualization, whereas Scripted pipelines are harder to validate statically and visualize cleanly in stages.

### Required Jenkins Plugins
* **Git Plugin:** Source code checkout.
* **Docker Pipeline:** Native support for running stages in containers (`docker.build`, `docker.withRegistry`).
* **Credentials Binding Plugin:** Safe handling of API keys, SSH keys, passwords.
* **Blue Ocean / Pipeline: Stage View:** Clean pipeline visualization.
* **Pipeline: Multibranch:** Automatic pipeline detection on multiple branches.
* **SonarQube Scanner:** Static code analysis integration.

### Security Model
* **RBAC (Role-Based Access Control):** Restrict permissions for creating, configuring, and executing pipelines. Lead engineers can approve production deploys and configure pipelines; developers can trigger builds on non-production branches and view logs.
* **Credentials Store:** Store all Docker registry credentials, SSH deploy keys, and API tokens securely in the Jenkins Credentials Store. Never expose them in Jenkinsfiles; bind them using `credentials('credential-id')`.
* **Agent Isolation:** Run build jobs on dedicated Linux build agents instead of the Jenkins master controller. Run jobs inside isolated Docker containers on these agents to prevent workspace contamination and limit host system access.

---

## 3. Infrastructure & Environment Setup

### Linux Build Agent Prerequisites
Execute the following on Ubuntu 22.04 LTS build agents:

```bash
# 1. Update OS packages and install core dependencies
sudo apt-get update && sudo apt-get install -y \
    curl \
    git \
    apt-transport-https \
    ca-certificates \
    software-properties-common \
    openjdk-17-jre-headless

# 2. Add Docker's official GPG key and repository
sudo mkdir -p /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# 3. Install Docker Engine
sudo apt-get update && sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

# 4. Create Jenkins user and configure permissions
sudo useradd -m -s /bin/bash jenkins
sudo usermod -aG docker jenkins

# 5. Verify installation
sudo systemctl enable docker
sudo systemctl start docker
sudo -u jenkins docker run --rm hello-world
```

### Representative Application Dockerfile
This multi-stage Dockerfile builds a Node.js Express service, runs as a non-root user, and includes a health check.

```dockerfile
# Stage 1: Build & Test
FROM node:20-alpine AS builder
WORKDIR /usr/src/app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build && npm prune --production

# Stage 2: Production Release
FROM node:20-alpine
ENV NODE_ENV=production
WORKDIR /usr/src/app

# Copy only production dependencies and built code
COPY --from=builder /usr/src/app/package*.json ./
COPY --from=builder /usr/src/app/node_modules ./node_modules
COPY --from=builder /usr/src/app/dist ./dist

# Run as non-root user
USER node

# Expose application port
EXPOSE 3000

# Define container health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD node -e "require('http').get('http://localhost:3000/health', (r) => { if (r.statusCode === 200) process.exit(0); else process.exit(1); })"

# Run application
CMD ["node", "dist/index.js"]
```

### docker-compose.yml
For local replication of the pipeline's target environment:

```yaml
version: '3.8'

services:
  app:
    image: company/myapp:latest
    build:
      context: .
      dockerfile: Dockerfile
    ports:
      - "3000:3000"
    environment:
      - NODE_ENV=production
      - DATABASE_URL=postgres://db_user:db_password@db:5432/myapp
    depends_on:
      db:
        condition: service_healthy
    restart: always
    healthcheck:
      test: ["CMD", "node", "-e", "require('http').get('http://localhost:3000/health', (r) => { if (r.statusCode === 200) process.exit(0); else process.exit(1); })"]
      interval: 10s
      timeout: 5s
      retries: 3

  db:
    image: postgres:15-alpine
    environment:
      - POSTGRES_USER=db_user
      - POSTGRES_PASSWORD=db_password
      - POSTGRES_DB=myapp
    volumes:
      - pgdata:/var/lib/postgresql/data
    ports:
      - "5432:5432"
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U db_user -d myapp"]
      interval: 10s
      timeout: 5s
      retries: 5

volumes:
  pgdata:
```

#### Transition to Kubernetes (K8s)
Docker Compose is restricted to single-node deployments. Kubernetes should replace Docker Compose in Staging and Production when the project requires:
* **High Availability & Autoscaling:** Dynamically scaling replica sets up or down based on CPU/memory load.
* **Zero-Downtime Rolling Updates:** Built-in canary and blue-green deployment strategies.
* **Self-Healing:** Automatically restarting failed containers or rescheduling them on healthy nodes.
* **Distributed Storage and Secrets Management:** Native support for shared volume claims and encrypted configuration maps.

---

## 4. CI/CD Pipeline & Scripts

### Complete Jenkinsfile (Declarative)

```groovy
pipeline {
    agent {
        label 'linux-docker-agent'
    }
    
    environment {
        REGISTRY_CREDENTIALS_ID = 'docker-registry-credentials'
        REGISTRY_URL           = 'https://index.docker.io/v1/'
        IMAGE_NAME             = 'company/myapp'
        // Define unique image tag based on semantic version or build number and git commit sha
        IMAGE_TAG              = "v${env.BUILD_NUMBER}-${env.GIT_COMMIT.take(7)}"
        DEV_SERVER             = 'dev-server.company.internal'
        STAGE_SERVER           = 'staging-server.company.internal'
        PROD_SERVER            = 'prod-server.company.internal'
        DEPLOY_PATH            = '/opt/myapp'
    }
    
    options {
        timeout(time: 1, unit: 'HOURS')
        buildDiscarder(logRotator(numToKeepStr: '30'))
        disableConcurrentBuilds()
        ansiColor('xterm')
    }
    
    stages {
        stage('Checkout') {
            steps {
                echo 'Checking out source repository...'
                checkout scm
            }
        }
        
        stage('Build Image') {
            steps {
                echo "Building Docker image: ${IMAGE_NAME}:${IMAGE_TAG}"
                script {
                    // Build the Docker image using the Docker Pipeline plugin
                    appImage = docker.build("${IMAGE_NAME}:${IMAGE_TAG}", "-f Dockerfile .")
                }
            }
        }
        
        stage('Unit Test') {
            steps {
                echo 'Running unit tests inside the built container...'
                script {
                    // Run container and execute test script
                    sh "docker run --rm ${IMAGE_NAME}:${IMAGE_TAG} npm run test"
                }
            }
        }
        
        stage('Static Analysis') {
            steps {
                echo 'Running static code analysis...'
                // Run Dockerfile linting (Hadolint) and project linter
                sh "docker run --rm ${IMAGE_NAME}:${IMAGE_TAG} npm run lint"
            }
        }
        
        stage('Publish Artifact') {
            steps {
                echo 'Pushing Docker image to registry...'
                script {
                    docker.withRegistry(REGISTRY_URL, REGISTRY_CREDENTIALS_ID) {
                        appImage.push()
                        appImage.push('latest')
                    }
                }
            }
        }
        
        stage('Deploy to Dev') {
            when {
                branch 'develop'
            }
            steps {
                echo 'Deploying to Development Environment...'
                // SSH to Dev server and pull/restart container
                sshagent(['dev-deploy-key']) {
                    sh """
                        ssh -o StrictHostKeyChecking=no deploy@${DEV_SERVER} '
                            cd ${DEPLOY_PATH} &&
                            sed -i "s|image: ${IMAGE_NAME}.*|image: ${IMAGE_NAME}:${IMAGE_TAG}|g" docker-compose.yml &&
                            docker compose pull &&
                            docker compose up -d &&
                            docker compose ps
                        '
                    """
                }
            }
        }
        
        stage('Deploy to Staging') {
            when {
                branch 'release/*'
            }
            steps {
                echo 'Deploying to Staging Environment...'
                // SSH to Staging server and deploy
                sshagent(['staging-deploy-key']) {
                    sh """
                        ssh -o StrictHostKeyChecking=no deploy@${STAGE_SERVER} '
                            cd ${DEPLOY_PATH} &&
                            sed -i "s|image: ${IMAGE_NAME}.*|image: ${IMAGE_NAME}:${IMAGE_TAG}|g" docker-compose.yml &&
                            docker compose pull &&
                            docker compose up -d &&
                            docker compose ps
                        '
                    """
                }
            }
        }
        
        stage('Production Approval Gate') {
            when {
                branch 'main'
            }
            steps {
                echo 'Awaiting manual approval for Production deployment...'
                timeout(time: 15, unit: 'MINUTES') {
                    input message: "Approve deployment of ${IMAGE_NAME}:${IMAGE_TAG} to Production?", ok: "Approve Deploy"
                }
            }
        }
        
        stage('Deploy to Production') {
            when {
                branch 'main'
            }
            steps {
                echo 'Deploying to Production Environment...'
                sshagent(['prod-deploy-key']) {
                    sh """
                        ssh -o StrictHostKeyChecking=no deploy@${PROD_SERVER} '
                            cd ${DEPLOY_PATH} &&
                            sed -i "s|image: ${IMAGE_NAME}.*|image: ${IMAGE_NAME}:${IMAGE_TAG}|g" docker-compose.yml &&
                            docker compose pull &&
                            docker compose up -d &&
                            docker compose ps
                        '
                    """
                }
            }
        }
    }
    
    post {
        success {
            echo "Pipeline succeeded! Artifact ${IMAGE_NAME}:${IMAGE_TAG} is deployed."
        }
        failure {
            echo "Pipeline failed. Triggering automatic rollback procedure..."
            script {
                // Triggering rollback if deployment failed on specific environments
                if (env.BRANCH_NAME == 'main') {
                    echo "Triggering rollback on Production server..."
                    sshagent(['prod-deploy-key']) {
                        sh "ssh -o StrictHostKeyChecking=no deploy@${PROD_SERVER} 'bash /opt/scripts/rollback.sh myapp_service ${IMAGE_NAME} ${IMAGE_TAG}'"
                    }
                } else if (env.BRANCH_NAME == 'release/*') {
                    echo "Triggering rollback on Staging server..."
                    sshagent(['staging-deploy-key']) {
                        sh "ssh -o StrictHostKeyChecking=no deploy@${STAGE_SERVER} 'bash /opt/scripts/rollback.sh myapp_service ${IMAGE_NAME} ${IMAGE_TAG}'"
                    }
                }
            }
        }
    }
}
```

### Bash Rollback Script (`rollback.sh`)

```bash
#!/usr/bin/env bash

# Enable strict error checking
set -o nounset
set -o errexit
set -o pipefail

# Configuration and arguments
SERVICE_NAME=${1:?"Error: Service name argument (1) is required"}
IMAGE_NAME=${2:?"Error: Image name argument (2) is required"}
FAILED_TAG=${3:?"Error: Failed image tag argument (3) is required"}

LOG_FILE="/var/log/deployments/rollback.log"
mkdir -p "$(dirname "$LOG_FILE")"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO] $1" | tee -a "$LOG_FILE"
}

log_error() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [ERROR] $1" | tee -a "$LOG_FILE" >&2
}

log "Starting rollback process for service: ${SERVICE_NAME} (Failed Tag: ${FAILED_TAG})"

# Step 1: Identify last known-good tag from Docker registry history or local image cache
log "Searching for previous stable Docker image..."
LAST_GOOD_TAG=$(docker images --format "{{.Tag}}" "${IMAGE_NAME}" | grep -v "${FAILED_TAG}" | grep -v "latest" | head -n 1 || true)

if [ -z "$LAST_GOOD_TAG" ]; then
    log_error "No local last known-good image found. Attempting to fall back to 'previous' deployment state..."
    if [ -f "docker-compose.yml.bak" ]; then
        log "Restoring docker-compose.yml from backup..."
        cp docker-compose.yml.bak docker-compose.yml
        LAST_GOOD_TAG="restored-from-backup"
    else
        log_error "Critical: No backup configuration or previous images found. Cannot proceed."
        exit 1
    fi
else
    log "Identified last known-good tag: ${LAST_GOOD_TAG}"
    # Update docker-compose.yml with the last known-good tag
    sed -i.bak "s|image: ${IMAGE_NAME}:${FAILED_TAG}|image: ${IMAGE_NAME}:${LAST_GOOD_TAG}|g" docker-compose.yml
fi

# Step 2: Relaunch container
log "Recreating containers with last known-good image..."
docker compose pull || true
docker compose up -d

# Step 3: Health check
log "Verifying health of rolled-back container..."
HEALTH_URL="http://localhost:3000/health"
MAX_ATTEMPTS=6
SLEEP_INTERVAL=10
ATTEMPT=1
IS_HEALTHY=false

while [ $ATTEMPT -le $MAX_ATTEMPTS ]; do
    log "Health check attempt $ATTEMPT of $MAX_ATTEMPTS..."
    STATUS_CODE=$(curl --write-out "%{http_code}" --silent --output /dev/null "$HEALTH_URL" || true)
    
    if [ "$STATUS_CODE" -eq 200 ]; then
        log "Rollback successful. Container is healthy (HTTP 200)."
        IS_HEALTHY=true
        break
    fi
    
    log "Container not healthy yet (HTTP $STATUS_CODE). Sleeping $SLEEP_INTERVAL seconds..."
    sleep $SLEEP_INTERVAL
    ATTEMPT=$((ATTEMPT + 1))
done

if [ "$IS_HEALTHY" = false ]; then
    log_error "Critical: Rollback failed. Container remains unhealthy after rollback."
    # Fail loop and return exit code for triggering secondary manual intervention/on-call paging
    exit 2
fi

log "Rollback process completed successfully."
exit 0
```

### Release Tagging Strategy
* **Semantic Versioning (SemVer):** Deploys map directly to Git SemVer tags (`vMajor.Minor.Patch`, e.g. `v1.2.3`).
* **Immutable Image Tags:** Images are tagged with `${BUILD_NUMBER}-${GIT_COMMIT_SHA}` to guarantee immutability. Re-deploying existing builds requires referencing this unique tag. The label `latest` is restricted to local development environments.

---

## 5. Branching & Release Management

### Branching Model Decision
We select **Trunk-Based Development** with short-lived feature branches over GitFlow.

#### Justification
* **High Delivery Cadence:** For an 8-week project cadence, developers must avoid complex merge resolutions ("merge hell") common in GitFlow.
* **Continuous Integration:** Changes are integrated into the shared main line frequently, ensuring validation tools run continuously.
* **Reduced Overhead:** Eliminates the need to maintain parallel development and release branches concurrently.

### Automated Triggers

```
[Feature Branch]  -->  Create Pull Request  -->  Triggers PR Verification Build
[Pull Request]     -->  Merge to develop     -->  Auto-Deploys to Dev
[develop Branch]  -->  Merge to release/*   -->  Auto-Deploys to Staging
[release/*]       -->  Merge to main + Tag  -->  Manual Approval Gate to Production
```

* **On PR Open:** Jenkins webhook triggers static analysis, linters, and unit tests on the feature branch. Results are reported back to the Git PR checks.
* **On PR Merge to `develop`:** Jenkins triggers a full build, publishes the development image tag, and auto-deploys to the **Dev** environment.
* **On PR Merge to `release/*`:** Jenkins runs integration tests, tags the image as staging, and auto-deploys to the **Staging** environment.
* **On Tag Creation (`v*`) on `main`:** Triggers the Production pipeline, compiles/tests, halts at the manual approval gate, and deploys upon lead authorization.

### Branch-to-Environment Mapping
* `feature/*` -> Validated in transient Docker container (No physical environment deployment).
* `develop` -> Dev server (auto-deployed).
* `release/*` -> Staging server (auto-deployed).
* `main` / `tags (v*)` -> Production server (holds for manual approval gate).

---

## 6. Quality, Security & Compliance

### Static Code Analysis
* **Tools:** Hadolint (Dockerfiles), SonarQube Scanner (Code quality/reliability), and ESLint (Javascript/Typescript).
* **Pipeline Placement:** Placed immediately post-compile (fail-fast gate) and before the container build/publish stage. Any code quality threshold failures block image publishing.

### Unit/Integration Test Gating Criteria
* **Coverage Gate:** A minimum of **80% code coverage** is strictly enforced.
* **Failure Policy:** Any failing unit test blocks the pipeline step, failing the build.
* **Regression Gate:** PR pipeline checks if coverage drops by >2% compared to the target branch; if so, merging is blocked.

### Secrets Management
* **Secrets Storage:** Hardcoded keys are strictly banned. Secrets are stored within the Jenkins Credentials Store (SSH key pairs, Docker credentials, API keys).
* **Binding:** Handled via the Credentials Binding plugin using standard `withCredentials` blocks or env variables.
* **Masking:** Automated log-masking ensures secrets are redacted with `****` in console logs.

### Access Control Model
* **Lead Engineer / Release Manager:** Only authorized lead roles can approve the Production stage input gate.
* **Developer:** Can view pipeline outputs, trigger builds for `develop` / Staging, and submit Pull Requests.
* **Jenkins Agent System:** Runs on a dedicated build system user `jenkins-agent` with limited POSIX privileges. It has no root permissions on the host system other than the Docker group socket.

---

## 7. Observability & Rollback

### Logging & Metrics Strategy
* **Pipeline Metrics:** Build durations, success/failure ratios, and pipeline queues are tracked using the Prometheus plugin for Jenkins.
* **Application Metrics:** Application container stdout/stderr logs are forwarded to a centralized Loki database using Promtail agents.
* **Health Checks:** Container availability is monitored via system-level Prometheus cAdvisor agents checking resource utilization and container up-times.

### Explicit Rollback Triggers
* **Failing Health Checks:** Deployed container's `/health` endpoint returns a non-200 HTTP code (or fails to respond) for 3 consecutive checks after start-up.
* **Error Rate Thresholds:** Application logs detect an error rate exceeding 5% in HTTP requests over a 2-minute post-deployment evaluation window.
* **Manual Operational Overrides:** An operations engineer initiates a manual rollback in the Jenkins UI.

### Step-by-Step Rollback Procedure
1. **Trigger Detect:** Jenkins detect post-deployment test failure or HTTP 5xx alert triggers from Prometheus.
2. **Execute Script:** Run the rollback script `/opt/scripts/rollback.sh` on the target host (Dev, Staging, or Prod).
3. **Backup Config:** Save a copy of the current configuration: `cp docker-compose.yml docker-compose.yml.bak`.
4. **Identify Version:** Read the local docker image tags to pull the last known-good tag.
5. **Update Version:** Replace the failed tag in the target compose file with the last known-good tag.
6. **Recreate Containers:** Run `docker compose up -d` to restart the service using the previous image.
7. **Monitor Health:** Run the health check routine (polling `/health` up to 60 seconds).
8. **Resolve or Escalate:** If healthy, log completion. If unhealthy, trigger PagerDuty/Slack emergency alert hooks and redirect host proxy (Nginx) to a static error maintenance page.

---

## 8. Documentation & Handover

### Operational Runbook

#### Manual Deployment Steps (Failover)
If Jenkins is offline, execute deployment manually on the target server:
```bash
# 1. SSH into target host
ssh deploy@target-server.company.internal

# 2. Navigate to target workspace
cd /opt/myapp

# 3. Pull target tag from Registry
docker pull company/myapp:v1.2.3-commitsha

# 4. Update the tag in the deployment configuration file
sed -i "s|image: company/myapp:.*|image: company/myapp:v1.2.3-commitsha|g" docker-compose.yml

# 5. Bring up service
docker compose up -d
```

#### Manual Rollback Steps
If automatic rollback fails, manually execute the script on the target host:
```bash
ssh deploy@target-server.company.internal
cd /opt/myapp
bash /opt/scripts/rollback.sh myapp_service company/myapp v1.2.3-failedtag
```

#### Common Failure Modes
* **Registry Auth Error:** Jenkins registry credentials expired. *Resolution:* Update Jenkins Credential ID `docker-registry-credentials`.
* **Database Connection Timeout:** App container fails to start. *Resolution:* Verify DB container network and credentials via `docker network inspect` on the host.

### Onboarding Checklist
* [ ] Request access to Git repositories and Jira.
* [ ] Request access to the Jenkins orchestration UI.
* [ ] Retrieve deployment keys for SSH server access.
* [ ] Install Git, Docker Desktop, and VS Code locally.
* [ ] Perform a mock build by following the Local Getting Started Guide.

### Getting Started Locally
1. Clone the codebase: `git clone <git-repo-url> && cd <repo-dir>`
2. Launch a mock Jenkins master locally using Docker Compose:

```bash
docker compose -f docker-compose.local-jenkins.yml up -d
```

```yaml
# docker-compose.local-jenkins.yml
version: '3.8'
services:
  jenkins:
    image: jenkins/jenkins:lts-jdk17
    ports:
      - "8080:8080"
      - "50000:50000"
    volumes:
      - jenkins_data:/var/jenkins_home
      - /var/run/docker.sock:/var/run/docker.sock
    user: root
    restart: always

volumes:
  jenkins_data:
```

3. Open `http://localhost:8080` in your web browser.
4. Set up a multibranch pipeline pointing to your local Git repository.
5. Commit a change on a feature branch to automatically trigger a build run.

---

## 9. Phased Plan & Milestones (8 Weeks)

| Phase | Weeks | Objectives | Deliverables | Exit Criteria |
| :--- | :--- | :--- | :--- | :--- |
| **Phase 1: Foundation & skeleton** | Weeks 1-2 | - Define repo layout & branching strategy.<br>- Configure Jenkins build agent environment.<br>- Create Dockerfiles for the app. | - Branching strategy doc.<br>- Dockerfile & docker-compose.yml.<br>- Jenkins master/agent setup.<br>- Jenkinsfile skeleton. | - Docker build succeeds locally.<br>- Jenkins agent connects to master.<br>- Git hook triggers skeleton pipeline. |
| **Phase 2: Build, Test & CI Security** | Weeks 3-4 | - Complete CI stages (Compile, Unit Test, Lint).<br>- Set up static code analysis.<br>- Package & publish image. | - Unit testing stage configured.<br>- Linting & SonarQube gates integrated.<br>- Secure Docker registry connection. | - Jenkinsfile successfully runs build, test, and lint.<br>- Failed tests or lints block the build.<br>- Deployed image is pushed to registry. |
| **Phase 3: Deployment & Rollback CD** | Weeks 5-6 | - Deploy container to Dev & Staging.<br>- Create rollback mechanism.<br>- Bind secrets securely. | - Jenkinsfile Deploy stages.<br>- Rollback script (`rollback.sh`).<br>- Jenkins credentials binding configuration. | - Dev/Staging environments automatically update on PR merge.<br>- Failed deployment triggers rollback to previous stable tag. |
| **Phase 4: Multi-Env & Approval Gates** | Weeks 7-8 | - Integrate Production approval gates.<br>- Setup monitoring hooks.<br>- Finalize runbooks & handover. | - Production stage with manual approval.<br>- Prometheus/Loki monitoring hooks.<br>- Completed runbooks & onboarding guide. | - Lead engineer approval required for production deploy.<br>- Monitoring dashboard displays container health.<br>- New engineer onboarded via checklist. |

### MVP Scope (Weeks 1–4)
* End-to-end pipeline setup for a single-app deployment.
* Basic stages implemented: Source checkouts, Docker compile/builds, and unit tests execution.
* Direct publication to a container registry and manual deployment scripts for a target server.

### Enhancement Scope (Weeks 5–8)
* Multi-environment segregation and promotion automation (Dev, Staging, Production).
* Automated post-deploy health checking and execution of `/opt/scripts/rollback.sh` scripts.
* Production manual approval gate.
* Setup centralized Loki logging, Prometheus alerts, and SonarQube security scan blocks.

---

## 10. Risks & Trade-offs

1. **Flaky Unit Tests Blocking the Pipeline**
   * *Rationale:* Intermittent network or timing issues in unit tests can cause builds to fail randomly, eroding trust in the CI process and slowing down releases.
   * *Mitigation:* Implement test quarantining for known unstable tests, enforce strict test isolation (no shared DB state in unit tests), and configure a retry mechanism for transient test failures with logging.

2. **Secret Leakage in Pipeline Logs or Artifacts**
   * *Rationale:* Hardcoding API keys or printing environment variables during debug runs can expose production secrets in Jenkins build logs or Docker image layers.
   * *Mitigation:* Enforce Jenkins Credentials Binding with log masking, run automated secret scanning (e.g., git-secrets or Trufflehog) as a pre-commit hook and CI step, and use multi-stage Docker builds to prevent secrets from being baked into the final image layers.

3. **Agent Capacity Limits and Resource Starvation**
   * *Rationale:* Concurrent builds running multiple Docker containers on the same build agent can exhaust CPU, memory, or disk space, causing build failures and queue delays.
   * *Mitigation:* Implement auto-cleanup steps in the Jenkinsfile (`post { always { cleanWs() } }`), run a cron job to prune dangling Docker images/volumes daily on agents, and set up Jenkins agent resource thresholds or scale agent nodes horizontally.

4. **Silent Rollback Failures**
   * *Rationale:* If the rollback script executes but the previous "stable" version also crashes or fails to connect to a schema-migrated database, the rollback fails without notifying engineers, leaving the service offline.
   * *Mitigation:* The rollback script must poll the `/health` endpoint and verify HTTP 200. If the rollback fails to recover the app within 60 seconds, immediately execute a secondary notification script targeting the PagerDuty API and Slack alerts, and direct traffic to a static maintenance page.

5. **Database Schema Incompatibility during Rollback**
   * *Rationale:* When a deployment fails after a database migration has run, rolling back the application code to an older version may result in crashes due to missing or modified database tables/columns.
   * *Mitigation:* Enforce the practice of backwards-compatible database migrations (Expand-Contract pattern). Database schema modifications must always be split into two releases: first add the new schema (compatible with old code), then deploy the new code, and finally remove the old schema columns in a subsequent migration.
