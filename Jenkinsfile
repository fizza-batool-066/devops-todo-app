pipeline {
  agent any

  options {
    timestamps()
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '10'))
  }

  environment {
    SECRETS = '/run/ci-secrets'
  }

  stages {
    stage('Checkout') {
      steps {
        checkout scm
      }
    }

    stage('Install Dependencies') {
      steps {
        dir('app/backend') { sh 'npm ci' }
        dir('app/frontend') { sh 'npm ci' }
      }
    }

    stage('Build') {
      steps {
        dir('app/frontend') { sh 'npm run build' }
      }
    }

    stage('Test') {
      steps {
        sh 'mkdir -p reports'
        dir('app/backend') {
          sh 'npm run lint'
          sh 'node --test --test-reporter=spec --test-reporter-destination=stdout --test-reporter=junit --test-reporter-destination=../../reports/backend.xml'
        }
        dir('app/frontend') {
          sh 'npm run lint'
          sh 'node --test --test-reporter=spec --test-reporter-destination=stdout --test-reporter=junit --test-reporter-destination=../../reports/frontend.xml'
        }
        sh 'bash tests/run-ui-tests.sh'
      }
    }

    stage('SonarQube Analysis') {
      when { expression { fileExists("${SECRETS}/sonar_token") } }
      steps {
        sh '''
          SONAR_TOKEN="$(cat $SECRETS/sonar_token)" docker run --rm -e SONAR_TOKEN -e SONAR_HOST_URL="$SONAR_URL" \
            -u "$(id -u):$(id -g)" -v "$WORKSPACE:/usr/src" sonarsource/sonar-scanner-cli:latest \
            -Dsonar.qualitygate.wait=true
        '''
      }
    }

    stage('Docker Build') {
      steps {
        sh 'docker build --pull -t todo-backend:$BUILD_NUMBER app/backend'
        sh 'docker build --pull -t todo-frontend:$BUILD_NUMBER app/frontend'
        sh 'docker images --filter "reference=todo-*"'
      }
    }

    stage('Trivy Scan') {
      steps {
        sh 'bash ci/trivy.sh $BUILD_NUMBER'
      }
    }

    stage('Docker Push') {
      when { expression { fileExists("${SECRETS}/dockerhub_token") } }
      steps {
        sh '''
          user="$(cat $SECRETS/dockerhub_user)"
          export DOCKER_CONFIG="$(mktemp -d)"
          trap 'rm -rf "$DOCKER_CONFIG"' EXIT
          docker login -u "$user" --password-stdin < $SECRETS/dockerhub_token
          for name in todo-backend todo-frontend; do
            for tag in $BUILD_NUMBER latest; do
              docker tag $name:$BUILD_NUMBER $user/$name:$tag
              docker push $user/$name:$tag
            done
          done
        '''
      }
    }

    stage('Deploy') {
      steps {
        sh 'SSH_KEY=$SECRETS/deploy_key bash ci/deploy.sh $BUILD_NUMBER'
      }
    }
  }

  post {
    always {
      junit allowEmptyResults: true, testResults: 'reports/*.xml, test-results/*.xml'
      archiveArtifacts allowEmptyArchive: true, artifacts: 'reports/*, test-results/*'
    }
    success { echo "Build ${env.BUILD_NUMBER} passed every stage" }
    failure { echo "Build ${env.BUILD_NUMBER} failed, see the stage log" }
  }
}
