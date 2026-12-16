# FrontierHarness Eval

Runs [FrontierHarness Eval v1.1](https://github.com/frontier-harness-eval/eval/tree/release/v1.1)
(62 Terminal-Bench tasks, five open models on Baseten) against the yolocoder
built from this checkout, as one more `command-agent` harness beside the 22
on the [leaderboard](https://frontierharness.org/leaderboard/v1.1/).

## Once

```sh
uv tool install "harbor[runta]"
brew install runta-dev/tap/runta     # Linux: npm install -g @runta/runta-cli
runta login
export RUNTA_MODEL_PROVIDER=<runta-baseten-provider-id>
```

## Each run

```sh
bench/frontierharness/run.sh --model kimi-k3 --tasks '*/fix-git' --attempts 1   # smoke test
bench/frontierharness/run.sh --model kimi-k3 --attempts 1                     # baseline: 62 trials
bench/frontierharness/run.sh                                                  # the published run: 1,240 trials
harbor view jobs                                                              # from .bench/frontierharness-eval
```

Add `--dry-run` to check a run without starting it. Arguments go straight to
the eval's `scripts/run_baseten_eval.py`.

`run.sh` builds a static linux/amd64 binary from the working tree (a `-dirty`
version when `cmd/`, `internal/` or `go.mod` have uncommitted changes),
clones the eval into `.bench/frontierharness-eval/`, and replaces its suite's
agents with the single entry in `agent.json`. Results land in that clone's
`jobs/`, one job per model, prefixed with the yolocoder version.

The agent runs `yolocoder --llm-from-env-vars` on the task text in the task's
own working folder, against the LiteLLM proxy every runtime starts on
`127.0.0.1:4011`. Auto-update is off, so the build under test stays the one
that was uploaded.
