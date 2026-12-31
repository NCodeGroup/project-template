# Agent Instructions

This repository holds `src/Greeting.ps1`, one PowerShell function, and the Helm chart that ships it, in `chart/`.

## Landing

The gate fails while `version` or `appVersion` in `chart/Chart.yaml` isn't the `version` in `version.json`.

- integrate: pull-request
- release: tag
- pre-release: tracked
- follow-ups: none
- gate: pwsh -NoProfile -File tools/Gate.ps1
- template-feedback: none
