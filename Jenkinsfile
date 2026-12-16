// The same checks as .github/workflows/ci.yml, for teams that run Jenkins. Each stage runs in a
// pinned container; the agent needs Docker. Nothing here signs in to a cloud account.
pipeline {
  agent none

  options {
    timestamps()
    timeout(time: 30, unit: 'MINUTES')
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '20'))
  }

  environment {
    TF_IN_AUTOMATION = 'true'
  }

  stages {
    stage('Terraform') {
      matrix {
        axes {
          axis {
            name 'STACK'
            values 'gcp', 'aws', 'azure'
          }
        }
        agent {
          docker {
            image 'hashicorp/terraform:1.17.3'
            args '--entrypoint='
          }
        }
        stages {
          stage('Format, validate and test') {
            steps {
              sh '''
                terraform fmt -check -recursive terraform
                cd terraform/live/${STACK}
                terraform init -backend=false -input=false
                terraform validate
                cd ../../modules/${STACK}-platform
                terraform init -backend=false -input=false
                terraform test
              '''
            }
          }
        }
      }
    }

    stage('Manifests') {
      agent {
        docker {
          image 'alpine/k8s:1.37.4'
          args '--entrypoint='
        }
      }
      steps {
        sh 'scripts/check-manifests.sh'
      }
    }

    stage('Security scan') {
      agent {
        docker {
          image 'aquasec/trivy:0.77.0'
          args '--entrypoint='
        }
      }
      steps {
        sh 'trivy config --severity HIGH,CRITICAL --exit-code 1 --ignorefile .trivyignore .'
      }
    }

    stage('App') {
      agent {
        docker {
          image 'python:3.13-slim'
        }
      }
      steps {
        dir('app') {
          sh 'python -m unittest -v'
        }
      }
    }
  }
}
