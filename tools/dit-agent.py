#!/usr/bin/env python3
"""dit-agent.py — Zero-dependency BYOK closed-loop AI agent harness for Dit.

Supports any OpenAI-compatible endpoint (OpenAI, OpenRouter, Groq, DeepSeek,
Gemini OpenAI-compat, Ollama/vLLM). API keys are read strictly from environment
variables (DIT_LLM_KEY or OPENAI_API_KEY) and are never logged or written to disk.

Workflow:
  context -> BYOK LLM -> check-fix -> sandbox -> diff (effect escalation) -> fuzz -> write
"""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIT_BIN = os.environ.get("DIT", os.path.join(ROOT, "build", "dit"))


def run_cmd(cmd: list[str]) -> tuple[int, str]:
    p = subprocess.run(cmd, capture_output=True, text=True)
    return p.returncode, (p.stdout + p.stderr).strip()


def extract_dt(text: str) -> str:
    m = re.search(r"```(?:dit|dt)?\s*\n(.*?)```", text, flags=re.DOTALL)
    return (m.group(1) if m else text).strip() + "\n"


def get_context(target: str, budget: int) -> str:
    if not os.path.exists(target):
        return ""
    rc, out = run_cmd([sys.executable, "-B", os.path.join(ROOT, "tools", "dit-context.py"), target, "--budget", str(budget)])
    return out if rc == 0 else open(target, "r", encoding="utf-8").read()


def call_llm(url: str, key: str, model: str, messages: list[dict[str, str]]) -> str:
    payload = json.dumps({"model": model, "messages": messages, "temperature": 0.1}).encode("utf-8")
    headers = {"Content-Type": "application/json"}
    if key:
        headers["Authorization"] = f"Bearer {key}"
    req = urllib.request.Request(url, data=payload, headers=headers, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            return data["choices"][0]["message"]["content"]
    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", errors="replace")[:400]
        raise RuntimeError(f"LLM HTTP {e.code}: {body}") from e


def token_summary(path: str) -> str:
    rc, out = run_cmd([sys.executable, "-B", os.path.join(ROOT, "tools", "dit-tokens.py"), path])
    return out if rc == 0 else ""


def verify_candidate(
    cand_path: str,
    orig_path: str,
    allow: str | None,
    deny: str | None,
    allow_escalation: bool,
    fuzz_fn: int | None,
    replay_snap: str | None = None,
) -> tuple[bool, str]:
    # 1. Static check with AI fix hints
    env = dict(os.environ, DIT=DIT_BIN)
    p = subprocess.run(
        [sys.executable, "-B", os.path.join(ROOT, "tools", "dit-fixhint.py"), cand_path],
        capture_output=True,
        text=True,
        env=env,
    )
    if p.returncode != 0:
        return False, f"check-fix failed:\n{(p.stdout + p.stderr).strip()}"

    # 2. Capability sandbox (if specified)
    if allow or deny:
        cmd = [sys.executable, "-B", os.path.join(ROOT, "tools", "dit-sandbox.py"), cand_path]
        if allow:
            cmd.append(f"--allow={allow}")
        if deny:
            cmd.append(f"--deny={deny}")
        rc, out = run_cmd(cmd)
        if rc != 0:
            return False, f"sandbox blocked (exit {rc}):\n{out}"

    # 3. Effect-escalation guard against original file
    if os.path.exists(orig_path) and not allow_escalation:
        rc, out = run_cmd([sys.executable, "-B", os.path.join(ROOT, "tools", "dit-diff.py"), orig_path, cand_path])
        if "ESCALATION" in out or "escalation" in out.lower():
            return False, f"effect escalation detected (pass --allow-escalation to permit):\n{out}"

    # 4. Optional property-based fuzzing
    if fuzz_fn is not None:
        rc, out = run_cmd([sys.executable, "-B", os.path.join(ROOT, "tools", "dit-fuzz.py"), cand_path, "--fn", str(fuzz_fn), "--iters", "100"])
        if rc != 0:
            return False, f"fuzz failed:\n{out}"

    # 5. Optional deterministic replay verification
    if replay_snap:
        rc, out = run_cmd([sys.executable, "-B", os.path.join(ROOT, "tools", "dit-replay.py"), "verify", cand_path, replay_snap])
        if rc != 0:
            return False, f"replay verify failed:\n{out}"

    return True, "ok"


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="dit-agent", description="BYOK closed-loop AI agent harness for Dit")
    ap.add_argument("prompt", help="Task instruction, or mode keyword: 'fix' | 'harden'")
    ap.add_argument("file", help="Target .dt file to create, fix, or harden")
    ap.add_argument("--budget", type=int, default=1200, help="Context token budget (default: 1200)")
    ap.add_argument("--max-iters", type=int, default=3, help="Max verify-and-fix iterations (default: 3)")
    ap.add_argument("--allow", default=None, help="Allowed effects, e.g. i,f")
    ap.add_argument("--deny", default=None, help="Denied effects, e.g. n,m")
    ap.add_argument("--allow-escalation", action="store_true", help="Permit new effects vs existing file")
    ap.add_argument("--fuzz", type=int, default=None, help="Fuzz function ID after check passes")
    ap.add_argument("--replay", default=None, help="Verify deterministic SHA-256 snapshot JSON")
    ap.add_argument("--show-tokens", action="store_true", help="Print byte/token cost summary after pass")
    ap.add_argument("--render", action="store_true", help="Print human-readable Rust-like view after pass")
    ap.add_argument("--dry-run", action="store_true", help="Verify without overwriting target file")
    ap.add_argument("--mock-response", default=None, help="Offline test: read candidate .dt from file instead of LLM API")
    args = ap.parse_args(argv)

    mode = args.prompt.strip().lower()
    if mode == "harden" and args.fuzz is None:
        args.fuzz = 0

    url = os.environ.get("DIT_LLM_URL", "https://api.openai.com/v1/chat/completions")
    key = os.environ.get("DIT_LLM_KEY") or os.environ.get("OPENAI_API_KEY") or ""
    model = os.environ.get("DIT_LLM_MODEL", "gpt-4o-mini")

    if not args.mock_response and not key and "127.0.0.1" not in url and "localhost" not in url:
        sys.stderr.write("dit-agent: set DIT_LLM_KEY or OPENAI_API_KEY (or use localhost Ollama / --mock-response)\n")
        return 2

    # Pre-flight diagnostic for 'fix' / 'harden' modes
    pre_diag = ""
    if mode == "fix" and os.path.exists(args.file):
        env = dict(os.environ, DIT=DIT_BIN)
        p = subprocess.run([sys.executable, "-B", os.path.join(ROOT, "tools", "dit-fixhint.py"), args.file], capture_output=True, text=True, env=env)
        if p.returncode == 0:
            print(f"[dit-agent] fix: {args.file} already passes check-fix")
            return 0
        pre_diag = f"\n\nCurrent check-fix diagnostic:\n{(p.stdout + p.stderr).strip()}"
    elif mode == "harden" and os.path.exists(args.file):
        rc, out = run_cmd([sys.executable, "-B", os.path.join(ROOT, "tools", "dit-fuzz.py"), args.file, "--fn", str(args.fuzz), "--iters", "100"])
        if rc == 0:
            print(f"[dit-agent] harden: {args.file} f{args.fuzz} already passes fuzz (0 traps)")
            return 0
        pre_diag = f"\n\nCurrent fuzz traps to eliminate safely:\n{out}"

    task_prompt = (
        "Fix the compiler/type/effect error reported below while keeping existing behavior."
        if mode == "fix"
        else "Eliminate all fuzzing traps (div-by-zero, negative alloc, overflow, OOB) safely."
        if mode == "harden"
        else args.prompt
    )

    guide_rc, guide_out = run_cmd([DIT_BIN, "guide"]) if os.path.exists(DIT_BIN) else (1, "")
    ctx = get_context(args.file, args.budget)
    sys_msg = (
        "You are an expert Dit systems programmer. Output ONLY valid canonical Dit (.dt) code. "
        "No prose. Preserve required effects (@i,@f,@t,@n,@m).\n"
        + (guide_out[:1200] if guide_rc == 0 else "")
    )
    messages = [
        {"role": "system", "content": sys_msg},
        {"role": "user", "content": f"Task: {task_prompt}{pre_diag}\n\nCurrent context ({args.file}):\n{ctx}"},
    ]

    for attempt in range(1, args.max_iters + 1):
        if args.mock_response:
            raw = open(args.mock_response, "r", encoding="utf-8").read()
        else:
            raw = call_llm(url, key, model, messages)
        code = extract_dt(raw)

        fd, tmp = tempfile.mkstemp(suffix=".dt")
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                f.write(code)
            ok, report = verify_candidate(
                tmp, args.file, args.allow, args.deny, args.allow_escalation, args.fuzz, args.replay
            )
            if ok:
                if args.dry_run:
                    sys.stdout.write(code)
                    print(f"[dit-agent] dry-run PASS (attempt {attempt}/{args.max_iters})", file=sys.stderr)
                else:
                    os.replace(tmp, args.file)
                    tmp = ""
                    print(f"[dit-agent] PASS (attempt {attempt}/{args.max_iters}) -> {args.file}")
                tok_path = tmp if args.dry_run and tmp else args.file
                if args.show_tokens and os.path.exists(tok_path):
                    ts = token_summary(tok_path)
                    if ts:
                        print(f"[dit-agent] tokens: {ts}", file=sys.stderr)
                if args.render and os.path.exists(tok_path) and os.path.exists(DIT_BIN):
                    rrc, rout = run_cmd([DIT_BIN, "render", tok_path])
                    if rrc == 0:
                        print(f"--- human view (dit render) ---\n{rout}", file=sys.stderr)
                return 0
            print(f"[dit-agent] attempt {attempt}/{args.max_iters} rejected:\n{report}", file=sys.stderr)
            if args.mock_response:
                return 1
            messages.append({"role": "assistant", "content": code})
            messages.append({"role": "user", "content": f"Verification failed. Fix and return ONLY valid .dt code:\n{report}"})
        finally:
            if tmp and os.path.exists(tmp):
                os.unlink(tmp)

    print(f"[dit-agent] failed after {args.max_iters} attempts", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
