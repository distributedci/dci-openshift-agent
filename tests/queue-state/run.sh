#!/bin/bash
# Exercise plays/queue-state.yml against a recording stub of dci-queue.
set -euo pipefail

cd "$(dirname "$0")"

export PATH="$PWD/stub:$PATH"
export DCI_QUEUE=sno
export DCI_QUEUE_RES=server09-sno

workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT

run_playbook() {
    ansible-playbook -i localhost, -c local playbook.yml "$@"
}

echo "== success: not usable < wipe < ready < demote =="
export QUEUE_LOG="$workdir/success.log"
run_playbook >/dev/null
cat "$QUEUE_LOG"
grep -q 'installed=true' "$QUEUE_LOG"

echo "== non-ipi/upi/sno/abi install type: declared not usable and ready =="
export QUEUE_LOG="$workdir/acm.log"
run_playbook -e qs_case=acm -e install_type=acm >/dev/null
cat "$QUEUE_LOG"
grep -q 'installed=true' "$QUEUE_LOG"

echo "== upgrade: refresh version attributes without asserting usability =="
export QUEUE_LOG="$workdir/upgrade.log"
run_playbook -e qs_case=upgrade -e dci_main=upgrade >/dev/null
cat "$QUEUE_LOG"
grep -q 'ocp_version=4.18.6' "$QUEUE_LOG"
if grep -q 'installed=' "$QUEUE_LOG"; then
    echo "an upgrade must not assert usability" >&2
    exit 1
fi
if grep -q -- '--unset' "$QUEUE_LOG"; then
    echo "an upgrade must not demote the resource" >&2
    exit 1
fi

echo "== topic from the DCI job when dci_topic is not provided =="
export QUEUE_LOG="$workdir/pipeline.log"
run_playbook -e qs_no_topic_var=true -e qs_job_topic=true >/dev/null
cat "$QUEUE_LOG"
grep -q 'dci_topic=OCP-4.18$' "$QUEUE_LOG"

echo "== upgrade: topic from the DCI job when dci_topic is not provided =="
export QUEUE_LOG="$workdir/pipeline-upgrade.log"
run_playbook -e qs_case=upgrade -e dci_main=upgrade \
    -e qs_no_topic_var=true -e qs_job_topic=true >/dev/null
cat "$QUEUE_LOG"
grep -q 'dci_topic=OCP-4.18$' "$QUEUE_LOG"

echo "== no topic source: fail closed before any write =="
export QUEUE_LOG="$workdir/no-topic.log"
if run_playbook -e qs_case=upgrade -e dci_main=upgrade \
    -e qs_no_topic_var=true >/dev/null 2>&1; then
    echo "playbook should have failed without a resolvable topic" >&2
    exit 1
fi
if [ -s "$QUEUE_LOG" ]; then
    echo "the queue was written without a resolvable topic:" >&2
    cat "$QUEUE_LOG" >&2
    exit 1
fi

echo "== failing stub: abort before the destructive step =="
export QUEUE_LOG="$workdir/failure.log"
if STUB_RC=1 run_playbook >/dev/null 2>&1; then
    echo "playbook should have failed" >&2
    exit 1
fi
if grep -q '^wipe$' "$QUEUE_LOG"; then
    echo "the destructive step ran after a failed declaration" >&2
    exit 1
fi
if [ "$(wc -l < "$QUEUE_LOG")" -ne 1 ]; then
    echo "expected exactly one invocation, got:" >&2
    cat "$QUEUE_LOG" >&2
    exit 1
fi

echo "== no queue configured: no invocation =="
export QUEUE_LOG="$workdir/noop.log"
unset DCI_QUEUE DCI_QUEUE_RES
run_playbook -e qs_expect=noop >/dev/null
if grep -q 'set-attr' "$QUEUE_LOG"; then
    echo "the queue was written without DCI_QUEUE/DCI_QUEUE_RES:" >&2
    cat "$QUEUE_LOG" >&2
    exit 1
fi

echo "OK"
