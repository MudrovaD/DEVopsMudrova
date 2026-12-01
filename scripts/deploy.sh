#!/usr/bin/env bash
set -euo pipefail
# Виконується на VM4 під deploy; номер надає Jenkins.
build=${1:?build number required}
[[ "$build" =~ ^[0-9]+$ ]]
base=${DEPLOY_BASE:-/opt/lifedays}
restart_app() {
    if [[ -n ${LIFEDAYS_SUPERVISOR_CONFIG:-} ]]; then
        supervisorctl -c "$LIFEDAYS_SUPERVISOR_CONFIG" restart lifedays
    else
        sudo -n /usr/bin/systemctl restart lifedays.service
    fi
}
release="$base/releases/$build"
previous=$(readlink "$base/current" || true)
mkdir -p "$release"
tar -xzf "$base/incoming/$build.tar.gz" -C "$release"
python3 -m venv "$release/.venv"
"$release/.venv/bin/pip" install -r "$release/requirements.txt"
ln -sfn "$release" "$base/current.next"
mv -Tf "$base/current.next" "$base/current"
if restart_app && curl -fsS --retry 5 --retry-connrefused --retry-delay 1 "${DEPLOY_URL:-http://127.0.0.1}/health"; then
    rm -f "$base/incoming/$build.tar.gz"
else
    if [[ -n "$previous" ]]; then
        ln -sfn "$previous" "$base/current.next"
        mv -Tf "$base/current.next" "$base/current"
        restart_app
    else
        rm -f "$base/current"
    fi
    exit 1
fi
