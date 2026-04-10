#!/usr/bin/env bash
echo "=== Verifying n8n Migration Toolkit Structure ==="

echo ""
echo "--- Core Files ---"
for f in \
  "CLAUDE.md" \
  ".claude/settings.json" \
  ".claude/hooks/pre-bash-safety.sh"
do
  if [ -f "$f" ]; then echo "  ✓ $f"; else echo "  ✗ MISSING: $f"; fi
done

echo ""
echo "--- Skills ---"
for f in \
  ".claude/skills/discovering-n8n-instance/SKILL.md" \
  ".claude/skills/analyzing-workflows/SKILL.md" \
  ".claude/skills/collecting-test-credentials/SKILL.md" \
  ".claude/skills/translating-workflows/SKILL.md" \
  ".claude/skills/translating-workflows/references/translation-patterns.md" \
  ".claude/skills/testing-translated-code/SKILL.md" \
  ".claude/skills/benchmarking-resources/SKILL.md" \
  ".claude/skills/planning-zero-downtime-migration/SKILL.md"
do
  if [ -f "$f" ]; then echo "  ✓ $f"; else echo "  ✗ MISSING: $f"; fi
done

echo ""
echo "--- Commands ---"
for f in \
  ".claude/commands/start.md" \
  ".claude/commands/status.md" \
  ".claude/commands/resume.md" \
  ".claude/commands/take-notes.md"
do
  if [ -f "$f" ]; then echo "  ✓ $f"; else echo "  ✗ MISSING: $f"; fi
done

echo ""
echo "--- Directories ---"
for d in \
  "migration-state/discovery/workflows" \
  "migration-state/analysis" \
  "migration-state/benchmarks" \
  "migration-state/notes" \
  "workspace/src/routers" \
  "workspace/src/services" \
  "workspace/src/models" \
  "workspace/tests" \
  "workspace/config" \
  "workspace/scripts" \
  "workspace/docs"
do
  if [ -d "$d" ]; then echo "  ✓ $d/"; else echo "  ✗ MISSING: $d/"; fi
done

echo ""
echo "--- Hook Executable ---"
if [ -x ".claude/hooks/pre-bash-safety.sh" ]; then
  echo "  ✓ pre-bash-safety.sh is executable"
else
  echo "  ✗ pre-bash-safety.sh is NOT executable — run: chmod +x .claude/hooks/pre-bash-safety.sh"
fi

echo ""
echo "=== Verification Complete ==="
