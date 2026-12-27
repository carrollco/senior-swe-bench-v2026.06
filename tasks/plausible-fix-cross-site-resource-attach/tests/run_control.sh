#!/bin/bash
# Whose fault is a run with no result? test.sh calls this last, on every exit.
# When the tests gave no result (a timeout, no report, or a setup that failed), run the same setup and the same tests on
# the untouched project. If they finish there, the machine works and the answer is what broke the run: score it 0.
# If they fail there too, leave the trial invalid. A trial the validation agent broke is never touched.
LOGS=/logs/verifier; CONTROL=$LOGS/control; REPO=/repo/${REPO_NAME:?}
[ -s $LOGS/reward.txt ] && exit 0
has_result() { python3 -c 'import json,sys; sys.exit(bool(json.load(open(sys.argv[1])).get("runner_errors")))' "$1" 2>/dev/null; }
has_result $LOGS/verifier_results.json && exit 0

echo "CONTROL: no result from the answer's run; running the same tests on the untouched project." >&2
mkdir -p $CONTROL
(
    set -eo pipefail
    cd "$REPO"
    git checkout -qf "$(cat /var/lib/devcontainer_base_ref)"
    git clean -fdq
    source /tests/test-setup.sh
    SSB_LOGS_DIR=$CONTROL "$_SYS_PYTHON" /tests/run_verify.py
) > $CONTROL/control.log 2>&1

if has_result $CONTROL/verifier_results.json; then
    echo "CONTROL: the untouched project gave a result, so the answer broke the run: reward 0." >&2
    echo '{"reward": 0.0, "correctness": 0.0}' > $LOGS/reward.json
    echo 0 > $LOGS/reward.txt
else
    echo "CONTROL: the untouched project gave no result either: the trial stays INVALID." >&2
fi
