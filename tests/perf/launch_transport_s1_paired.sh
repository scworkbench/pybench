#!/usr/bin/env bash
set -euo pipefail
set -C

repo="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
base="${PYBENCH_BASELINE_ROOT:?Set PYBENCH_BASELINE_ROOT to the baseline checkout}"
python="${PYBENCH_PYTHON:-$repo/.venv/bin/python}"
parent="${PYBENCH_RUN_ROOT:?Set PYBENCH_RUN_ROOT to an existing run directory}"
work="$parent/quill_s1_baseline_retry03"
logs="$parent/quill_s1_paired_supervisor_retry03"
bootstrap="$parent/quill_s1_paired_bootstrap_retry03.log"

if [[ ! -f "$work/baseline.json" || -e "$logs" || -e "$bootstrap" ]]; then
  printf '%s\n' 'S1 paired run needs the frozen baseline and fresh supervisor paths.' >&2
  exit 1
fi

PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$base/src:$base/tests" \
  nohup setsid "$python" "$repo/tests/perf/transport_s1_supervisor.py" \
  --log-root "$logs" --work-root "$work" --baseline-root "$base" \
  --candidate-root "$repo" -- \
  "$python" "$repo/tests/perf/transport_s1_runner.py" \
  --phase paired --baseline-root "$base" --candidate-root "$repo" \
  --protocols v3,v4 --sizes-mib 64,256 --repetitions 3 \
  --order baseline,candidate/candidate,baseline/baseline,candidate \
  --work-root "$work" --baseline-ledger "$work/baseline.json" \
  --raw "$work/paired.jsonl" \
  >"$bootstrap" 2>&1 </dev/null &

printf 'S1 paired supervisor PID: %s\n' "$!"
printf 'Supervisor status: %s/status.json\n' "$logs"
