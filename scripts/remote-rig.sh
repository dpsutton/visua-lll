#!/usr/bin/env bash
# A throwaway remote lll server for the onboarding gate (task 013, decision D12). Director-owned.
#   scripts/remote-rig.sh up DIR     start the container; writes DIR/url and DIR/token (a viewer token); prints the url
#   scripts/remote-rig.sh down DIR   stop and remove the container and DIR
# Needs: docker running, the image lll-remote-test:1.9.0 (lll 1.9.0 linux binary, LLL_BIND=0.0.0.0, `lll up --port 8100`),
# the local lll CLI, python3. The container is named after DIR so two rigs can coexist. Everything is self-cleaning:
# `down` removes the container and DIR; `up` removes a stale container of the same name first.
set -u
cmd="${1:?usage: remote-rig.sh up|down DIR}"; dir="${2:?usage: remote-rig.sh up|down DIR}"
name="visua-rig-$(printf '%s' "$dir" | cksum | cut -d' ' -f1)"
case "$cmd" in
  down)
    docker rm -f "$name" >/dev/null 2>&1
    rm -rf "$dir"
    exit 0 ;;
  up) ;;
  *) echo "usage: remote-rig.sh up|down DIR"; exit 2 ;;
esac
docker info >/dev/null 2>&1 || { echo "docker is not running"; exit 3; }
docker image inspect lll-remote-test:1.9.0 >/dev/null 2>&1 || { echo "image lll-remote-test:1.9.0 missing"; exit 3; }
docker rm -f "$name" >/dev/null 2>&1
rm -rf "$dir"; mkdir -p "$dir/data" "$dir/cwd" "$dir/admin" || exit 1
chmod 777 "$dir/data"
docker run -d --name "$name" -e LLL_BOARD_TOKEN=rigboardtoken -e LLL_TEAM=RIG \
  -p 127.0.0.1:0:8100 -v "$dir/data:/data" lll-remote-test:1.9.0 >/dev/null || exit 1
port=$(docker port "$name" 8100 | head -1 | sed 's/.*://')
url="http://127.0.0.1:$port"
for _ in $(seq 1 60); do curl -fsS "$url/api/health" >/dev/null 2>&1 && break; sleep 0.5; done
curl -fsS "$url/api/health" >/dev/null 2>&1 || { echo "rig did not come up"; docker logs "$name" 2>&1 | tail -5; exit 1; }
for _ in $(seq 1 20); do [ -s "$dir/data/pb_data/.lll-admin.json" ] && break; sleep 0.5; done
pw=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["password"])' "$dir/data/pb_data/.lll-admin.json") || exit 1
cd "$dir/cwd" || exit 1
export LLL_AUTO_UPDATE=0; unset LLL_URL LLL_TOKEN LLL_TEAM LLL_WEB_URL
# A read-write member (the viewer identity lll recommends needs a browser step; a minted token is the CLI way).
printf 'viewer-password-1\n' | LLL_CONFIG_HOME="$dir/admin" lll --json-errors login --url "$url" --email viewer@rig.test \
  --create --name visua-viewer --password - --admin-email admin@local.dev --admin-password "$pw" >/dev/null 2>"$dir/create.err" \
  || { echo "member create failed"; tail -2 "$dir/create.err"; exit 1; }
LLL_CONFIG_HOME="$dir/admin" LLL_URL="$url" lll --json-errors token create visua-viewer \
  --admin-email admin@local.dev --admin-password "$pw" 2>/dev/null | head -1 | sed 's/^LLL_TOKEN=//' > "$dir/token"
[ -s "$dir/token" ] || { echo "token create failed"; exit 1; }
printf '%s\n' "$url" > "$dir/url"
echo "$url"
