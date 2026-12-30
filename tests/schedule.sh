#!/usr/bin/env bash
set -e
source "$(dirname "$0")/../hideploy.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
JOBS_DIR="$tmp/jobs"
PROJECTS_DIR="$tmp/projects"
domain=example.org
mkdir -p "$PROJECTS_DIR/$domain"
echo CONTAINER_NAME=example-app > "$PROJECTS_DIR/$domain/.deploy.env"
jobs_install() { :; }
logger() { echo "$*" >> "$tmp/log"; }
nf_emit() { echo "$*" >> "$tmp/events"; }
docker() { echo container-id; }
timeout() {
    [[ "$2" = docker && "$3" = exec ]]
    if [[ "$4" = -i ]]; then
        echo "$8" >> "$tmp/calls"
        node - "$8" < <(echo 'process.env.CRON_SECRET="fixture"; globalThis.fetch=async (url,opts)=>{if(url!=="http://127.0.0.1:3000/api/cron/"+process.argv[2]||opts.headers.Authorization!=="Bearer fixture"||opts.redirect!=="error")throw Error();return Response.json({sent:1,dueSoonFailed:Number(process.env.BAD||0)})}'; cat)
    else
        cat "$tmp/manifest"
    fi
}
for invalid in '60 * job' '0 24 job' '* * ../test' '* * job extra' '*/0 * job' '* * $(id)' $'* * dup\n5 1 dup'; do
    if jobs_parse <<< "$invalid" >/dev/null; then exit 1; fi
done
cat > "$tmp/manifest" <<'JOBS'
# UTC
* * minute
*/15 * quarter
15 3 daily
JOBS
jobs_manage enable "$domain"
jobs_project "$domain" 15 3 202612300315
jobs_project "$domain" 15 3 202612300315
[[ $(wc -l < "$tmp/calls") = 3 ]]
jobs_project "$domain" 16 3 202612300316
[[ $(wc -l < "$tmp/calls") = 4 ]]
export BAD=1
if jobs_project "$domain" 17 3 202612300317; then exit 1; fi
if jobs_project "$domain" 18 3 202612300318; then exit 1; fi
unset BAD
jobs_project "$domain" 19 3 202612300319
[[ $(wc -l < "$tmp/events") = 2 ]]
grep -q KIND=resolved "$tmp/events"
exec 8>> "$JOBS_DIR/$domain/minute.slot.lock"
flock 8
jobs_project "$domain" 20 3 202612300320
grep -q SKIPPED "$tmp/log"
jobs_manage disable "$domain"
jobs_tick
[[ $(wc -l < "$tmp/calls") = 7 ]]
echo "Schedule tests passed"
