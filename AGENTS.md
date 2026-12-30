## 真机安装

安装到物理设备一律使用 Release 配置：`./scripts/install-device.sh` 默认即 Release，且拒绝其他 `CONFIGURATION` 值。

## Agent skills

### Issue tracker

Issues and specs live as local markdown under `.scratch/` (current effort: `.scratch/lks-v3/`). See `docs/agents/issue-tracker.md`.

### Triage labels

The five canonical triage roles map to `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context layout: `GLOSSARY.md` at the repo root and `docs/adr/`. See `docs/agents/domain.md`.
