pipeline {
    agent { label 'linux-python' }
    options { skipDefaultCheckout(); disableConcurrentBuilds() }
    triggers { pollSCM('H/2 * * * *') }
    stages {
        stage('Checkout') { steps { deleteDir(); checkout scm } }
        stage('Dependencies') { steps { sh 'python3 -m venv .venv && .venv/bin/pip install -r requirements-dev.txt' } }
        stage('Tests') {
            steps { sh '.venv/bin/python -m pytest -q --junitxml=results.xml' }
            post { always { junit 'results.xml' } }
        }
        stage('Package') {
            steps {
                sh 'mkdir -p dist && tar -czf dist/lifedays.tar.gz app.py calculator.py VERSION requirements.txt templates static'
                archiveArtifacts artifacts: 'dist/lifedays.tar.gz', fingerprint: true
            }
        }
        stage('Deploy') {
            steps {
                withCredentials([sshUserPrivateKey(credentialsId: 'deploy-ssh', keyFileVariable: 'DEPLOY_KEY')]) {
                    sh '''
                        set -eu
                        scp -i "$DEPLOY_KEY" -F "$DEPLOY_SSH_CONFIG" -o BatchMode=yes dist/lifedays.tar.gz "lifedays-deploy:$DEPLOY_BASE/incoming/$BUILD_NUMBER.tar.gz"
                        ssh -i "$DEPLOY_KEY" -F "$DEPLOY_SSH_CONFIG" -o BatchMode=yes lifedays-deploy bash -s -- "$BUILD_NUMBER" < scripts/deploy.sh
                    '''
                }
            }
        }
        stage('Smoke test') {
            steps {
                sh '''
                    set -eu
                    curl -fsS "$DEPLOY_URL/health" -o health.json
                    python3 -c 'import json,pathlib; h=json.load(open("health.json")); assert h == {"status":"ok","version":pathlib.Path("VERSION").read_text().strip()}'
                    curl -fsS "$DEPLOY_URL/" -o home.html
                    grep -q LifeDays home.html
                '''
            }
        }
    }
}
