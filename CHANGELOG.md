# Changelog

## v0.2.0

- **Breaking** — Unknown license and exception IDs now fail expression validation and produce a nonzero CLI exit. Malformed references raise parse errors.
- Updated the license list to 3.29.0 and improved SPDX 2.3 snippet, checksum and external reference validation.
- Fixed JSON and tag-value round trips and added BOM handling and optional input limits for documents and expressions.
- Requires Crystal 1.21 or later.

## v0.1.0

- First release. Includes the SPDX license expression parser, embedded SPDX
  license list (727 entries), SPDX 2.3 document model, JSON / Tag-Value parse
  and generate, and the `spdx` CLI.
