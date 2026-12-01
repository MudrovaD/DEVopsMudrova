#!/usr/bin/env bash
# Run in a clean, disposable Linux lab; stop all services with Ctrl+C.
set -eu
umask 077
root=$(cd "$(dirname "$0")/.." && pwd)
: "${JENKINS_WAR:?Set JENKINS_WAR to the absolute path of jenkins.war}"
: "${PLUGIN_DIR:?Set PLUGIN_DIR to the directory containing the downloaded .jpi plugins}"
export LAB_DIR=${LAB_DIR:-$(mktemp -d)}
mkdir -p "$LAB_DIR"
cd "$LAB_DIR"
[[ ! -e home && ! -e password ]] || { echo 'Choose an empty LAB_DIR'; exit 1; }
export JENKINS_HOME="$LAB_DIR/home" DEPLOY_BASE="$LAB_DIR/deploy" DEPLOY_URL=http://127.0.0.1:18080 DEPLOY_SSH_CONFIG="$LAB_DIR/client.conf"
export LAB_SCM=${LAB_SCM:-git://127.0.0.1:19418/source.git}
mkdir -p home/{init.groovy.d,plugins} agent deploy/{incoming,releases}
cp "$PLUGIN_DIR"/*.jpi home/plugins/
cp "$root/lab/bootstrap.groovy" home/init.groovy.d/
openssl rand -hex 24 >password
ssh-keygen -q -t ed25519 -N '' -f hostkey
ssh-keygen -q -t ed25519 -N '' -f clientkey
awk '{print "[127.0.0.1]:22224 "$1" "$2}' hostkey.pub >known_hosts
cat >client.conf <<CFG
Host lifedays-deploy
    HostName 127.0.0.1
    Port 22224
    User $(id -un)
    UserKnownHostsFile $LAB_DIR/known_hosts
    StrictHostKeyChecking yes
CFG
python3 -m venv tools
tools/bin/pip install supervisor
mkdir wheels
tools/bin/pip download -d wheels -r "$root/requirements-dev.txt"
export PIP_NO_INDEX=1 PIP_FIND_LINKS="$LAB_DIR/wheels"
cat >sshd.conf <<CFG
Port 22224
ListenAddress 127.0.0.1
HostKey $LAB_DIR/hostkey
PidFile $LAB_DIR/sshd.pid
AuthorizedKeysFile $LAB_DIR/clientkey.pub
PasswordAuthentication no
KbdInteractiveAuthentication no
UsePAM no
AllowUsers $(id -un)
Subsystem sftp internal-sftp
SetEnv DEPLOY_BASE=$DEPLOY_BASE DEPLOY_URL=$DEPLOY_URL LIFEDAYS_SUPERVISOR_CONFIG=$LAB_DIR/supervisor.conf PATH=$LAB_DIR/tools/bin:$PATH PIP_NO_INDEX=1 PIP_FIND_LINKS=$PIP_FIND_LINKS
CFG
cat >supervisor.conf <<CFG
[inet_http_server]
port=127.0.0.1:19001
username=lab
password=$(cat password)
[supervisord]
logfile=$LAB_DIR/supervisor.log
pidfile=$LAB_DIR/supervisor.pid
[rpcinterface:supervisor]
supervisor.rpcinterface_factory=supervisor.rpcinterface:make_main_rpcinterface
[supervisorctl]
serverurl=http://127.0.0.1:19001
username=lab
password=$(cat password)
[program:lifedays]
directory=$DEPLOY_BASE/current
command=$DEPLOY_BASE/current/.venv/bin/gunicorn --bind 127.0.0.1:18080 app:app
autostart=false
autorestart=unexpected
CFG
pids=()
trap 'kill "${pids[@]}" 2>/dev/null || true' EXIT
trap 'exit 130' INT TERM
/usr/sbin/sshd -D -e -f "$LAB_DIR/sshd.conf" >sshd.log 2>&1 & pids+=($!)
tools/bin/supervisord -n -c supervisor.conf >supervisor-console.log 2>&1 & pids+=($!)
if [[ $LAB_SCM == git://127.0.0.1:19418/source.git ]]; then
    git clone --bare "$root" source.git
    git daemon --listen=127.0.0.1 --port=19418 --export-all --base-path="$LAB_DIR" "$LAB_DIR/source.git" & pids+=($!)
fi
java -Djenkins.install.runSetupWizard=false -jar "$JENKINS_WAR" --httpListenAddress=127.0.0.1 --httpPort=18081 >controller.log 2>&1 & pids+=($!)
for i in {1..180}; do [[ -s agent.secret ]] && break; sleep 1; done
test -s agent.secret || { tail -60 controller.log; exit 1; }
curl -fsS --retry 12 --retry-all-errors --retry-delay 1 http://127.0.0.1:18081/jnlpJars/agent.jar -o agent.jar
java -jar agent.jar -url http://127.0.0.1:18081/ -secret @agent.secret -name agent-linux -webSocket -workDir "$LAB_DIR/agent" >agent.log 2>&1 & pids+=($!)
echo "Jenkins http://127.0.0.1:18081/   Login: student   Password file: $LAB_DIR/password"
wait
