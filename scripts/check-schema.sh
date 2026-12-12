#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

curl -fsSL --retry 3 "https://raw.githubusercontent.com/spdx/spdx-spec/6f2cb47d13db19b12c23885573b22ef32ec1ada5/schemas/spdx-schema.json" -o "$tmp/schema.json"
crystal run scripts/schema_example.cr > "$tmp/output.json"
check-jsonschema --schemafile "$tmp/schema.json" "$tmp/output.json"
