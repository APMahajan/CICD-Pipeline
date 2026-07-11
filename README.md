# 🚀 CI/CD Pipeline with Docker, Jenkins & PostgreSQL

A complete CI/CD project demonstrating how to containerize a Node.js application, orchestrate services with Docker Compose, and automate builds using Jenkins.

---

## 📌 Project Overview

This project showcases a modern DevOps workflow by combining:

- Docker for containerization
- Docker Compose for multi-container orchestration
- Jenkins for Continuous Integration
- PostgreSQL as the database
- Node.js as the backend application

The application exposes a health check endpoint to verify that the service is running correctly.

---

## 🛠️ Tech Stack

- Node.js
- Docker
- Docker Compose
- Jenkins
- PostgreSQL
- Git
- GitHub

---

## 📂 Project Structure

```
CICD-Pipeline/
│── src/
│   └── index.js
│
│── scripts/
│   └── rollback.sh
│
│── Dockerfile
│── docker-compose.yml
│── docker-compose.local-jenkins.yml
│── Jenkinsfile
│── package.json
│── project_plan.md
└── README.md
```

---

## ⚙️ Features

- ✅ Dockerized Node.js application
- ✅ Multi-stage Docker build
- ✅ PostgreSQL database container
- ✅ Docker Compose orchestration
- ✅ Jenkins CI pipeline
- ✅ Health check endpoint
- ✅ Rollback script
- ✅ GitHub source control

---

# 🏗️ Architecture

```
                GitHub Repository
                        │
                        ▼
                  Jenkins Pipeline
                        │
          ┌─────────────┴─────────────┐
          ▼                           ▼
    Build Docker Image          Run Pipeline
          │
          ▼
    Docker Compose
          │
     ┌────┴─────┐
     ▼          ▼
 Node.js App   PostgreSQL
     │
     ▼
/health Endpoint
```

---

# 🚀 Getting Started

## Clone Repository

```bash
git clone https://github.com/APMahajan/CICD-Pipeline.git

cd CICD-Pipeline

<img width="1293" height="1062" alt="Screenshot 2026-07-11 123152" src="https://github.com/user-attachments/assets/68bcd17f-9e90-4198-9681-80b8e13b5c33" />

```

---

## Build Docker Image

```bash
docker build -t company/myapp:test .
```

---

## Run Containers

```bash
docker compose up -d
```
<img width="1888" height="1079" alt="Screenshot 2026-07-11 123216" src="https://github.com/user-attachments/assets/f33c7864-e302-4e16-9bbb-63b51b7f9d7f" />

---

## Verify Application

Open:

```
http://localhost:3000/health
```
<img width="1756" height="936" alt="Screenshot 2026-07-11 115931" src="https://github.com/user-attachments/assets/10a93ade-39e8-475a-bf12-68f165f6a807" />
<img width="874" height="997" alt="Screenshot 2026-07-11 120506" src="https://github.com/user-attachments/assets/94eb89cb-c407-4f4e-835d-9559d1a75208" />


or

```bash
curl http://localhost:3000/health
```

Expected Response

```json
{
  "status": "healthy"
}
```

---

## Start Jenkins

```bash
docker compose -f docker-compose.local-jenkins.yml up -d
```
<img width="904" height="992" alt="Screenshot 2026-07-11 120856" src="https://github.com/user-attachments/assets/e540e702-2494-4a78-a79d-a9d451bb0437" />

Open

```
http://localhost:8080
```

Complete Jenkins setup by:

- Installing Suggested Plugins
- Creating an Admin User
- Creating a Pipeline Job

---

## Jenkins Pipeline

This project includes a Jenkins Pipeline defined in:

```
Jenkinsfile
```

Pipeline stages include:

- Source Checkout
- Build
- Docker Image Creation
- Health Verification

---

# 📸 Screenshots

## Docker Containers Running

> Add Screenshot Here

```
images/docker-running.png
```<img width="950" height="972" alt="Screenshot 2026-07-11 122159" src="https://github.com/user-attachments/assets/9677c03b-76d7-4a53-8de8-5f429dbd6b01" />
<img width="1888" height="1079" alt="Screenshot 2026-07-11 123216" src="https://github.com/user-attachments/assets/8417826e-ba0e-47c7-88d2-4036872ac4cb" />


---

## Application Health Check

> Add Screenshot Here

```
images/health-endpoint.png
```

---

## Jenkins Dashboard

> Add Screenshot Here

```
images/jenkins-dashboard.png
```

---

## Successful Jenkins Build

> Add Screenshot Here

```
images/jenkins-success.png
```

---

## GitHub Repository

> Add Screenshot Here

```
images/github-repo.png
```
<img width="1293" height="1062" alt="Screenshot 2026-07-11 123152" src="https://github.com/user-attachments/assets/6fde4ebf-0eea-404e-87ba-a0e5dc9c9089" />

---

# 📈 Learning Outcomes

Through this project I learned:

- Docker image creation
- Multi-stage Docker builds
- Docker Compose networking
- Jenkins installation using Docker
- Jenkins Pipeline configuration
- GitHub integration
- CI/CD concepts
- Health checks
- Container orchestration

---

# 🔮 Future Improvements

- GitHub Webhooks
- Automated Testing
- SonarQube Integration
- AWS EC2 Deployment
- Kubernetes Deployment
- GitHub Actions Pipeline
- Slack Notifications

---

# 👨‍💻 Author

**Atul Mahajan**

GitHub:
https://github.com/APMahajan

LinkedIn:
(Add your LinkedIn URL)

---

# ⭐ If you found this project helpful, please consider giving it a star!
