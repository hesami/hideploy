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
jobs_project "$domain" 202612300315 0
jobs_project "$domain" 202612300315 0
[[ $(wc -l < "$tmp/calls") = 3 ]]
jobs_project "$domain" 202612300316 0
[[ $(wc -l < "$tmp/calls") = 4 ]]
export BAD=1
if jobs_project "$domain" 202612300317 0; then exit 1; fi
if jobs_project "$domain" 202612300318 0; then exit 1; fi
unset BAD
jobs_project "$domain" 202612300319 0
[[ $(wc -l < "$tmp/events") = 2 ]]
grep -q KIND=resolved "$tmp/events"
exec 8>> "$JOBS_DIR/$domain/minute.slot.lock"
flock 8
jobs_project "$domain" 202612300320 0
grep -q SKIPPED "$tmp/log"
printf 'TZ=Asia/Tehran\n30 2 tehran\n' > "$tmp/manifest"
jobs_project "$domain" 202612292300 "$(date -ud '2026-12-29 23:00' +%s)"
jobs_project "$domain" 202612300230 "$(date -ud '2026-12-30 02:30' +%s)"
[[ $(grep -c '^tehran$' "$tmp/calls") = 1 ]]
[[ $(cat "$JOBS_DIR/$domain/tehran.slot") = 202612292300 ]]
printf 'TZ=invalid\n30 2 other\n' > "$tmp/manifest"
if jobs_manifest dummy >/dev/null; then exit 1; fi
timed_cron "$tmp/sample" 02:30 '*' /bin/date "$tmp/result"
grep -qx TZ=Asia/Tehran "$tmp/sample"
line=$(tail -1 "$tmp/sample")
line=${line#*root }
line=$(echo "$line" | sed 's/\\%/%/g')
for clock in 3-02:30 3-02:29 3-06:00; do
    bash -c "date() { echo $clock; }; $line"
done
[[ $(wc -l < "$tmp/result") = 1 ]]
jobs_manage disable "$domain"
jobs_tick
[[ $(wc -l < "$tmp/calls") = 8 ]]
echo "Schedule tests passed"
