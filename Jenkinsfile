pipeline {
    agent any

    stages {

        stage('Terraform Init') {
            steps {
                sh 'cd terraform && terraform init'
            }
        }

        stage('Terraform Apply') {
            steps {
                sh 'cd terraform && terraform apply -auto-approve'
            }
        }

        stage('Deploy Application') {
            steps {
                sh 'echo Deploying app...'
            }
        }
    }
}