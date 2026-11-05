# Root entry points. Each folder owns its own targets; this file only fans out.
.DEFAULT_GOAL := help

# Component folders: the umbrella's own plus every cloned domain repo's (repos.json, ADR-015).
FOLDERS := $(shell node scripts/repos.mjs folders)

.PHONY: help up down test lint docs check-tools hooks sync-skills clone pull status lock checkout-lock

help:
	@printf '%s\n' 'Paper-trading platform root targets:'
	@printf '%-14s %s\n' 'help' 'Show this target list (default).'
	@printf '%-14s %s\n' 'check-tools' 'Show required development tools and versions.'
	@printf '%-14s %s\n' 'up' 'Start the local development stack (planned).'
	@printf '%-14s %s\n' 'down' 'Stop the local development stack (planned).'
	@printf '%-14s %s\n' 'test' 'Run tests in every project folder.'
	@printf '%-14s %s\n' 'lint' 'Run lint checks in every project folder.'
	@printf '%-14s %s\n' 'docs' 'Check project documentation links and structure.'
	@printf '%-14s %s\n' 'clone' 'Clone the domain repos listed in repos.json into their folders.'
	@printf '%-14s %s\n' 'pull' 'Fast-forward the umbrella and every domain repo.'
	@printf '%-14s %s\n' 'status' 'Branch and clean/dirty state of every repo.'
	@printf '%-14s %s\n' 'lock' 'Write repos.lock.json (exact commit of every domain repo).'
	@printf '%-14s %s\n' 'checkout-lock' 'Check out the locked commits (comparisons, e2e).'
	@printf '%-14s %s\n' 'hooks' 'Enable the git hooks in the umbrella and every domain repo (once per clone).'
	@printf '%-14s %s\n' 'sync-skills' 'Copy project skills from .claude/skills to .agents/skills (Codex).'

up:
	@$(MAKE) --no-print-directory -C deploy up

down:
	@$(MAKE) --no-print-directory -C deploy down

docs:
	@node .claude/skills/project-docs/scripts/check-docs.mjs .

check-tools:
	@set -e; \
	tool() { \
		name=$$1; shift; \
		if command -v "$$name" >/dev/null 2>&1; then \
			printf '%-10s %s\n' "$$name" "$$($$name "$$@" 2>&1 | head -n 1)"; \
		else \
			printf '%-10s %s\n' "$$name" 'MISSING'; \
		fi; \
	}; \
	printf '%-10s %s\n' 'Tool' 'Version'; \
	printf '%-10s %s\n' '----------' '--------------------'; \
	tool git --version; \
	tool docker --version; \
	tool make --version; \
	tool node --version; \
	tool dotnet --version; \
	tool go version; \
	tool python --version; \
	tool uv --version; \
	missing=0; \
	for name in git docker make node; do \
		command -v "$$name" >/dev/null 2>&1 || missing=1; \
	done; \
	test "$$missing" -eq 0

test:
	@for d in $(FOLDERS); do \
		if ! $(MAKE) --no-print-directory -C $$d test; then \
			printf '%s\n' "test failed in $$d" >&2; \
			exit 1; \
		fi; \
	done

lint:
	@for d in $(FOLDERS); do \
		if ! $(MAKE) --no-print-directory -C $$d lint; then \
			printf '%s\n' "lint failed in $$d" >&2; \
			exit 1; \
		fi; \
	done

hooks:
	@node scripts/repos.mjs hooks

clone pull status lock checkout-lock:
	@node scripts/repos.mjs $@

# Project skills (not from agent-kit): .claude/skills is the source, .agents/skills the copy for Codex.
PROJECT_SKILLS := wp

sync-skills:
	@set -e; for s in $(PROJECT_SKILLS); do rm -rf .agents/skills/$$s; mkdir -p .agents/skills; cp -R .claude/skills/$$s .agents/skills/$$s; printf 'synced %s\n' "$$s"; done
