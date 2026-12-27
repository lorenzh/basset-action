#!/usr/bin/env bash
set -euo pipefail

fail() { echo "::error::$1" >&2; exit 2; }
[[ "$OLD_GATE" == false ]] ||
  fail "The v0 gate policy cannot run here. Migrate and verify the quality check separately before switching."
[[ "$OLD_INPUTS" == false ]] ||
  fail "Remove the v0 inputs. Use a v1 project with profiles, no credentials and no live options."
[[ "$PLAN_ONLY" == true ]] || fail "Set dry-run to true. This Action only checks structure."
[[ "$MODE" == incremental || "$MODE" == full ]] || fail "Use incremental or full. Retry mode is unavailable."
[[ "$SCOPE" == affected || "$SCOPE" == all ]] || fail "Use affected or all for scope."
[[ "$AUTO_RESTORE" == false ]] || fail "Remove latest-main. Supply an approved baseline and its independent digest or omit it."
