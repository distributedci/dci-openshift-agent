# Queue resource state fixture

Exercises `plays/queue-state.yml` against `stub/dci-queue`, which records
each invocation in `$QUEUE_LOG` instead of touching a real queue store.

Run the whole scenario set from a checkout:

```console
cd tests/queue-state
./run.sh
```

Or run a single playbook by hand:

```console
cd tests/queue-state
PATH=$PWD/stub:$PATH DCI_QUEUE=sno DCI_QUEUE_RES=server09-sno \
    QUEUE_LOG=/tmp/q.log ansible-playbook -i localhost, -c local playbook.yml
cat /tmp/q.log
```

The playbook asserts that the resource is declared not usable before the
simulated destructive step and ready only afterwards. `STUB_RC=1` makes the
stub fail so the playbook must abort before the destructive step, and an unset
`DCI_QUEUE`/`DCI_QUEUE_RES` leaves the log empty. When the `dci_topic`
variable is omitted, the topic is taken from `job_info.job.topic.name`
(`-e qs_no_topic_var=true -e qs_job_topic=true`), and with neither source the
playbook fails before writing anything.
