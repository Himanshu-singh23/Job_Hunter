pipeline {
    agent any

    environment {
        APP_NAME        = 'careerconnect'
        IMAGE_TAG       = "${BUILD_NUMBER}"
        AWS_REGION      = 'ap-south-1'
        DOCKER_REGISTRY = credentials('docker-registry-url') // e.g. 123456789012.dkr.ecr.ap-south-1.amazonaws.com
        SECRET_KEY      = credentials('careerconnect-secret-key')
    }

    options {
        timestamps()
        disableConcurrentBuilds()
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Test & Security Check') {
            steps {
                sh '''
                    python3 -m venv .venv
                    . .venv/bin/activate
                    pip install -r requirements.txt
                    python manage.py check
                    python manage.py test
                '''
            }
        }

        stage('Build Docker Image') {
            steps {
                script {
                    dockerImage = docker.build("${DOCKER_REGISTRY}/${APP_NAME}:${IMAGE_TAG}")
                }
            }
        }

        stage('Push Docker Image') {
            steps {
                script {
                    sh "aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${DOCKER_REGISTRY}"
                    dockerImage.push("${IMAGE_TAG}")
                    dockerImage.push('latest')
                }
            }
        }

        stage('Terraform Plan & Apply') {
            steps {
                dir('terraform') {
                    withCredentials([[
                        $class: 'AmazonWebServicesCredentialsBinding',
                        credentialsId: 'aws-credentials'
                    ]]) {
                        sh '''
                            terraform init -input=false
                            terraform validate
                            terraform plan -out=tfplan \
                                -var="app_image=${DOCKER_REGISTRY}/${APP_NAME}:${IMAGE_TAG}" \
                                -var="django_secret_key=${SECRET_KEY}"
                            terraform apply -auto-approve tfplan
                        '''
                    }
                }
            }
        }
    }

    post {
        always {
            sh 'docker image prune -f || true'
            cleanWs()
        }
        success {
            echo "CareerConnect build #${BUILD_NUMBER} deployed successfully."
        }
        failure {
            echo "CareerConnect pipeline failed on build #${BUILD_NUMBER}."
        }
    }
}
