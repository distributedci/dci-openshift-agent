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
