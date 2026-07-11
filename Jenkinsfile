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
