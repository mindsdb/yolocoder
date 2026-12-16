#!/bin/sh
# Run FrontierHarness Eval v1.1 against the yolocoder in this checkout.
#
# Builds a static linux/amd64 binary from the working tree, puts it into a
# throwaway clone of the eval repo with a suite that holds only yolocoder,
# and hands every argument to the eval's own launcher, e.g.:
#
#   bench/frontierharness/run.sh --model kimi-k3 --tasks '*/fix-git' --attempts 1
#   bench/frontierharness/run.sh --model kimi-k3 --attempts 1     # baseline
#   bench/frontierharness/run.sh                                  # full v1.1 run
#
# Needs uv, Harbor with Runta ("uv tool install 'harbor[runta]'"), a
# logged-in Runta CLI, RUNTA_MODEL_PROVIDER and PROVIDER_STUB_KEY. See
# README.md beside this script.
set -eu

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
eval_dir="${FHE_DIR:-$root/.bench/frontierharness-eval}"
eval_ref="release/v1.1"

: "${RUNTA_MODEL_PROVIDER:?set RUNTA_MODEL_PROVIDER to your Runta Baseten provider id}"
: "${PROVIDER_STUB_KEY:=not-a-secret}"
export PROVIDER_STUB_KEY RUNTA_CONFIG="${RUNTA_CONFIG:-$HOME/.config/runta/config.toml}"

if [ ! -d "$eval_dir/.git" ]; then
	git clone -q --depth 1 -b "$eval_ref" https://github.com/frontier-harness-eval/eval "$eval_dir"
fi
# The suite file is rewritten below; start from the published one each time.
git -C "$eval_dir" checkout -q -- suites/baseten-eval.json

commit="$(git -C "$root" rev-parse HEAD)"
version="$(git -C "$root" rev-parse --short HEAD)"
if [ -n "$(git -C "$root" status --porcelain -- cmd internal go.mod go.sum)" ]; then
	version="$version-dirty"
fi
mkdir -p "$eval_dir/jobs"
binary="$eval_dir/jobs/yolocoder-linux-amd64"
(cd "$root" && CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath \
	-ldflags "-s -w -X github.com/mindsdb/yolocoder/internal/version.Version=$version -X github.com/mindsdb/yolocoder/internal/version.Commit=$commit" \
	-o "$binary" ./cmd/yolocoder)
sha="$(shasum -a 256 "$binary" | awk '{print $1}')"

python3 - "$eval_dir/suites/baseten-eval.json" "$here/agent.json" "$version" "$sha" <<'PY'
import json, sys
suite_path, agent_path, version, sha = sys.argv[1:]
suite = json.load(open(suite_path))
agent = json.loads(open(agent_path).read().replace('@VERSION@', version).replace('@SHA256@', sha))
suite['agents'] = [agent]
json.dump(suite, open(suite_path, 'w'), indent=2)
PY

echo "yolocoder $version ($sha)"
cd "$eval_dir"
uv sync --locked -q
exec uv run python scripts/run_baseten_eval.py --job-prefix "yolocoder-$version-$(date +%Y%m%d-%H%M%S)" "$@"
