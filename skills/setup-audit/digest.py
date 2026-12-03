#!/usr/bin/env python3
"""Digest recent Claude Code sessions and the current setup for /setup-audit.

Reads the newest N session transcripts under ~/.claude/projects/ and prints a
markdown digest: what the owner typed (deduplicated), lines repeated across
sessions, how often each skill, command, agent and MCP server shows up, and an
inventory of the setup with sizes. Read-only: it never writes anything.

    python3 -I -B digest.py [--sessions 30] [--claude-home ~/.claude] [--max-prompt 400]

Stdlib only, so it runs on any machine with python3.
"""
import argparse
import json
import os
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path


def newest_sessions(projects: Path, n: int):
    files = [p for p in projects.glob("*/*.jsonl") if p.is_file()]
    files.sort(key=lambda p: p.stat().st_mtime, reverse=True)
    return files[:n]


def typed_text(entry):
    """The text a person typed in a user entry, or None for tool results and meta rows."""
    if entry.get("type") != "user" or entry.get("isMeta"):
        return None
    msg = entry.get("message") or {}
    content = msg.get("content")
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        parts = [b.get("text", "") for b in content if isinstance(b, dict) and b.get("type") == "text"]
        if any(isinstance(b, dict) and b.get("type") == "tool_result" for b in content):
            return None
        return "\n".join(parts) if parts else None
    return None


def tool_uses(entry):
    msg = entry.get("message") or {}
    content = msg.get("content")
    if entry.get("type") != "assistant" or not isinstance(content, list):
        return []
    return [b for b in content if isinstance(b, dict) and b.get("type") == "tool_use"]


NOISE = re.compile(r"^(<command-|<local-command|<system-reminder|Caveat:)")


def norm_line(line: str) -> str:
    return re.sub(r"\s+", " ", line.strip().lower())


def size(path: Path) -> str:
    try:
        return f"{path.stat().st_size // 1024 or 1} KB"
    except OSError:
        return "?"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sessions", type=int, default=30)
    ap.add_argument("--claude-home", default=os.path.expanduser("~/.claude"))
    ap.add_argument("--max-prompt", type=int, default=400)
    args = ap.parse_args()

    home = Path(args.claude_home)
    sessions = newest_sessions(home / "projects", args.sessions)
    if not sessions:
        print(f"No session transcripts found under {home / 'projects'}.")
        return 0

    prompts = []  # (project, text)
    line_sessions = defaultdict(set)
    slash = Counter()
    skills_used = Counter()
    agents_used = Counter()
    tools = Counter()
    mcp = Counter()
    denials = Counter()
    projects = Counter()

    for f in sessions:
        project = f.parent.name
        projects[project] += 1
        try:
            lines = f.read_text(errors="replace").splitlines()
        except OSError:
            continue
        for raw in lines:
            try:
                entry = json.loads(raw)
            except ValueError:
                continue
            text = typed_text(entry)
            if text:
                for m in re.finditer(r"<command-name>/?([\w:-]+)</command-name>", text):
                    slash[m.group(1)] += 1
                if not NOISE.match(text.strip()):
                    prompts.append((project, text.strip()))
                    for line in text.splitlines():
                        n = norm_line(line)
                        if len(n) >= 25:
                            line_sessions[n].add(f.name)
            for t in tool_uses(entry):
                name = t.get("name", "")
                tools[name] += 1
                inp = t.get("input") or {}
                if name == "Skill":
                    skills_used[str(inp.get("skill", "?"))] += 1
                elif name in ("Task", "Agent"):
                    agents_used[str(inp.get("subagent_type", "general-purpose"))] += 1
                elif name.startswith("mcp__"):
                    mcp[name.split("__")[1]] += 1
            # Tool results that report a refusal or a hook block.
            msg = entry.get("message") or {}
            content = msg.get("content")
            if entry.get("type") == "user" and isinstance(content, list):
                for b in content:
                    if isinstance(b, dict) and b.get("type") == "tool_result" and b.get("is_error"):
                        c = b.get("content")
                        s = c if isinstance(c, str) else json.dumps(c)[:300]
                        if re.search(r"hook|denied|blocked|permission", s, re.I):
                            denials[norm_line(s)[:140]] += 1

    out = []
    w = out.append

    def counts(c, limit=None):
        rows = c.most_common(limit)
        if not rows:
            w("- none")
        for k, n in rows:
            w(f"- {k}: {n}")

    w(f"# Setup audit digest\n\n{len(sessions)} newest sessions across {len(projects)} projects.\n")
    w("## Projects\n")
    for p, n in projects.most_common():
        w(f"- {p}: {n}")

    w("\n## Lines typed in 3 or more sessions\n")
    repeated = sorted(((len(s), l) for l, s in line_sessions.items() if len(s) >= 3), reverse=True)
    if repeated:
        for n, l in repeated[:40]:
            w(f"- ({n} sessions) {l[:200]}")
    else:
        w("- none")

    w("\n## Slash commands typed\n")
    counts(slash)
    w("\n## Skills invoked by Claude\n")
    counts(skills_used)
    w("\n## Subagents used\n")
    counts(agents_used)
    w("\n## MCP servers used (tool calls)\n")
    counts(mcp)
    w("\n## Hook blocks and permission refusals\n")
    if not denials:
        w("- none")
    for c, n in denials.most_common(20):
        w(f"- ({n}x) {c}")

    w("\n## Setup inventory\n")
    for label, sub in (("Skills", "skills"), ("Commands", "commands"), ("Agents", "agents"), ("Output styles", "output-styles")):
        d = home / sub
        items = sorted(p.name for p in d.iterdir()) if d.is_dir() else []
        w(f"- {label} ({len(items)}): {', '.join(items) or 'none'}")
    claude_md = home / "CLAUDE.md"
    if claude_md.exists():
        w(f"- Global CLAUDE.md: {size(claude_md)}")
    settings = home / "settings.json"
    try:
        s = json.loads(settings.read_text())
        hooks = s.get("hooks") or {}
        w(f"- Hooks: " + ", ".join(f"{k} ({len(v)})" for k, v in hooks.items()) if hooks else "- Hooks: none")
        plugins = s.get("enabledPlugins") or {}
        on = [k for k, v in plugins.items() if v]
        w(f"- Enabled plugins ({len(on)}): {', '.join(sorted(on)) or 'none'}")
        dirs = (s.get("env") or {}).get("CLAUDE_CODE_PLUGIN_DIRS", "")
        w(f"- Mod folders: {dirs or 'none'}")
        w(f"- Permission rules: allow {len((s.get('permissions') or {}).get('allow', []))}, ask {len((s.get('permissions') or {}).get('ask', []))}, deny {len((s.get('permissions') or {}).get('deny', []))}")
    except (OSError, ValueError):
        w("- settings.json: unreadable")
    try:
        cj = json.loads((Path(os.path.expanduser("~")) / ".claude.json").read_text())
        servers = sorted((cj.get("mcpServers") or {}).keys())
        w(f"- MCP servers, user scope ({len(servers)}): {', '.join(servers) or 'none'}")
    except (OSError, ValueError):
        pass

    w("\n## Everything typed, newest sessions first (trimmed)\n")
    seen = set()
    for project, text in prompts:
        key = norm_line(text)[:120]
        if key in seen:
            continue
        seen.add(key)
        t = text if len(text) <= args.max_prompt else text[: args.max_prompt] + " [...]"
        w(f"- [{project}] {t}".replace("\n", " / "))

    print("\n".join(out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
