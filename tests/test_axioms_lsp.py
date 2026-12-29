#!/usr/bin/env python3
"""Unit tests for strengthened contract checks in tools/dit-axioms.py
and upgraded LSP features in tools/dit-lsp.py.
"""

import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AXIOMS_PATH = os.path.join(REPO_ROOT, "tools", "dit-axioms.py")
LSP_PATH = os.path.join(REPO_ROOT, "tools", "dit-lsp.py")
CONTRACTS_EXAMPLE = os.path.join(REPO_ROOT, "examples", "contracts.dt")
SQLITE_FFI_EXAMPLE = os.path.join(REPO_ROOT, "examples", "sqlite_ffi.dt")


def _load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


axioms = _load_module("dit_axioms", AXIOMS_PATH)
lsp = _load_module("dit_lsp", LSP_PATH)


def _encode_lsp(msg):
    body = json.dumps(msg, separators=(",", ":")).encode("utf-8")
    return f"Content-Length: {len(body)}\r\n\r\n".encode("ascii") + body


def _decode_lsp_stream(data):
    msgs = []
    pos = 0
    while pos < len(data):
        header_end = data.find(b"\r\n\r\n", pos)
        if header_end == -1:
            break
        header_text = data[pos:header_end].decode("ascii")
        length = 0
        for line in header_text.split("\r\n"):
            if line.lower().startswith("content-length:"):
                length = int(line.split(":", 1)[1].strip())
        body_start = header_end + 4
        body_end = body_start + length
        msgs.append(json.loads(data[body_start:body_end].decode("utf-8")))
        pos = body_end
    return msgs


class TestDitAxioms(unittest.TestCase):
    def _write_temp_dt(self, content):
        tmp = tempfile.NamedTemporaryFile(
            mode="w", suffix=".dt", delete=False, encoding="utf-8"
        )
        tmp.write(content)
        tmp.close()
        self.addCleanup(lambda: os.path.exists(tmp.name) and os.unlink(tmp.name))
        return tmp.name

    def test_examples_contracts_and_sqlite_ffi(self):
        res = subprocess.run(
            [sys.executable, "-B", AXIOMS_PATH, "--strict", "--json", CONTRACTS_EXAMPLE],
            capture_output=True,
            text=True,
        )
        self.assertEqual(res.returncode, 0, res.stderr)
        data = json.loads(res.stdout)
        self.assertTrue(data["ok"])
        self.assertIn("checks", data)
        self.assertTrue(any(c["kind"] == "total" and c["status"] == "pass" for c in data["checks"]))
        self.assertTrue(any(c["kind"] == "req_test" and c["status"] == "pass" for c in data["checks"]))
        self.assertTrue(any(c["kind"] == "ens_test" and c["status"] == "pass" for c in data["checks"]))

        res_ffi = subprocess.run(
            [sys.executable, "-B", AXIOMS_PATH, "--json", SQLITE_FFI_EXAMPLE],
            capture_output=True,
            text=True,
        )
        self.assertEqual(res_ffi.returncode, 0, res_ffi.stderr)
        ffi_data = json.loads(res_ffi.stdout)
        self.assertTrue(ffi_data["ok"])
        self.assertEqual(ffi_data["effects"], ["f", "i"])
        syms = {x["symbol"] for x in ffi_data["ffi_declared"]}
        self.assertIn("sqlite3_open", syms)
        self.assertIn("sqlite3_close", syms)

    def test_named_and_arithmetic_contracts_pass(self):
        path = self._write_temp_dt(
            "# @total\n"
            "# @req arg0 > 0\n"
            "# @req arg1 != 0\n"
            "# @req arg0 + 1 >= 2\n"
            "# @ens ret >= 0\n"
            "# @ens ret * 2 >= 0\n"
            "f1 ii>i / 0 1\n"
            "t0 1 #10 #2 #5\n"
            "\n"
            "f2 >i c1 #8 #2\n"
        )
        report = axioms.audit(path)
        self.assertTrue(report["ok"], report["violations"])
        call_checks = [c for c in report["checks"] if c["kind"] == "req_call"]
        self.assertEqual(len(call_checks), 3)
        self.assertTrue(all(c["status"] == "pass" for c in call_checks))

        contracts_text = axioms.format_report(report, contracts_only=True)
        self.assertIn("@req arg0 > 0", contracts_text)
        self.assertIn("@req arg1 != 0", contracts_text)
        self.assertIn("@ens ret >= 0", contracts_text)
        self.assertIn("checks:", contracts_text)

    def test_literal_call_site_violations_exit_4(self):
        path = self._write_temp_dt(
            "# @total\n"
            "# @req arg0 > 0\n"
            "# @req arg1 != 0\n"
            "f1 ii>i / 0 1\n"
            "\n"
            "f2 >i c1 #0 #0\n"
            "f3 >i c1 #-3 #2\n"
        )
        res = subprocess.run(
            [sys.executable, "-B", AXIOMS_PATH, "--strict", "--json", path],
            capture_output=True,
            text=True,
        )
        self.assertEqual(res.returncode, 4)
        report = json.loads(res.stdout)
        self.assertFalse(report["ok"])
        call_viols = [v for v in report["violations"] if v["kind"] == "req_call_violated"]
        self.assertEqual(len(call_viols), 3)
        msgs = "\n".join(v["message"] for v in call_viols)
        self.assertIn("f2 calls c1 with arg0=0", msgs)
        self.assertIn("f2 calls c1 with arg1=0", msgs)
        self.assertIn("f3 calls c1 with arg0=-3", msgs)

    def test_non_literal_call_site_is_unverified_not_violation(self):
        path = self._write_temp_dt(
            "# @req arg0 > 0\n"
            "f1 i>i 0\n"
            "\n"
            "f2 i>i c1 0\n"
        )
        report = axioms.audit(path)
        self.assertTrue(report["ok"])
        unver = [c for c in report["checks"] if c["kind"] == "req_call" and c["status"] == "unverified"]
        self.assertEqual(len(unver), 1)

    def test_malformed_contract_emits_warning(self):
        path = self._write_temp_dt(
            "# @req bad syntax here\n"
            "# @ens also_bad\n"
            "f1 i>i 0\n"
        )
        report = axioms.audit(path)
        self.assertTrue(report["ok"])
        warn_kinds = [w["kind"] for w in report["warnings"]]
        self.assertEqual(warn_kinds, ["contract_parse_warning", "contract_parse_warning"])

    def test_total_violations_recorded_in_checks(self):
        path = self._write_temp_dt(
            "# @total\n"
            "f1 i>i@i W 0 0\n"
            "# @total\n"
            "f2 i>i c2 0\n"
        )
        report = axioms.audit(path)
        self.assertFalse(report["ok"])
        kinds = {v["kind"] for v in report["violations"]}
        self.assertIn("total_effect", kinds)
        self.assertIn("total_loop", kinds)
        self.assertIn("total_recursion", kinds)
        fail_checks = {c["kind"] for c in report["checks"] if c["status"] == "fail"}
        self.assertTrue({"total_effect", "total_loop", "total_recursion"}.issubset(fail_checks))


class TestDitLsp(unittest.TestCase):
    SAMPLE_DOC = (
        "# @total\n"
        "# @req arg0 > 0\n"
        "# @ens ret >= 0\n"
        "f1 i>i 0\n"
        "\n"
        "f2 >i c1 #5\n"
        "f3 >v@i \n"
    )
    URI = "file:///tmp/sample_lsp.dt"

    def _run_lsp_session(self, requests):
        payload = b"".join(_encode_lsp(req) for req in requests)
        proc = subprocess.run(
            [sys.executable, "-B", LSP_PATH],
            input=payload,
            capture_output=True,
            timeout=10,
        )
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8", errors="replace"))
        return _decode_lsp_stream(proc.stdout)

    def test_lsp_definition_completion_hover_jsonrpc(self):
        messages = [
            {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
            {"jsonrpc": "2.0", "method": "initialized", "params": {}},
            {
                "jsonrpc": "2.0",
                "method": "textDocument/didOpen",
                "params": {
                    "textDocument": {
                        "uri": self.URI,
                        "languageId": "dit",
                        "version": 1,
                        "text": self.SAMPLE_DOC,
                    }
                },
            },
            # Definition on call site c1 (line 5, char 6)
            {
                "jsonrpc": "2.0",
                "id": 2,
                "method": "textDocument/definition",
                "params": {
                    "textDocument": {"uri": self.URI},
                    "position": {"line": 5, "character": 7},
                },
            },
            # Definition on header f1 (line 3, char 1)
            {
                "jsonrpc": "2.0",
                "id": 3,
                "method": "textDocument/definition",
                "params": {
                    "textDocument": {"uri": self.URI},
                    "position": {"line": 3, "character": 1},
                },
            },
            # Completion with empty prefix
            {
                "jsonrpc": "2.0",
                "id": 4,
                "method": "textDocument/completion",
                "params": {
                    "textDocument": {"uri": self.URI},
                    "position": {"line": 6, "character": 8},
                },
            },
            # Completion with "@i" prefix
            {
                "jsonrpc": "2.0",
                "id": 5,
                "method": "textDocument/completion",
                "params": {
                    "textDocument": {"uri": self.URI},
                    "position": {"line": 6, "character": 7},
                },
            },
            # Hover on call site c1
            {
                "jsonrpc": "2.0",
                "id": 6,
                "method": "textDocument/hover",
                "params": {
                    "textDocument": {"uri": self.URI},
                    "position": {"line": 5, "character": 7},
                },
            },
            # Hover on header f1
            {
                "jsonrpc": "2.0",
                "id": 7,
                "method": "textDocument/hover",
                "params": {
                    "textDocument": {"uri": self.URI},
                    "position": {"line": 3, "character": 1},
                },
            },
            {"jsonrpc": "2.0", "id": 8, "method": "shutdown", "params": None},
            {"jsonrpc": "2.0", "method": "exit", "params": None},
        ]

        responses = {m["id"]: m for m in self._run_lsp_session(messages) if "id" in m}

        # Initialize advertises completionProvider
        caps = responses[1]["result"]["capabilities"]
        self.assertTrue(caps["definitionProvider"])
        self.assertTrue(caps["hoverProvider"])
        self.assertIn("completionProvider", caps)

        # Definition from c1 and from f1 both jump to f1 on line 3
        for req_id in (2, 3):
            loc = responses[req_id]["result"]
            self.assertIsNotNone(loc)
            self.assertEqual(loc["uri"], self.URI)
            self.assertEqual(loc["range"]["start"], {"line": 3, "character": 0})
            self.assertEqual(loc["range"]["end"], {"line": 3, "character": 2})

        # Full completion includes opcodes, effects, and declared functions
        all_labels = {item["label"] for item in responses[4]["result"]["items"]}
        for expected in ("S", "L", "W", "~", "H", "V", "D", "k", "M", "X", "Q", "C!", "C#", "C@"):
            self.assertIn(expected, all_labels)
        for eff in ("@i", "@f", "@t", "@n", "@m"):
            self.assertIn(eff, all_labels)
        for fn in ("f1", "f2", "f3"):
            self.assertIn(fn, all_labels)

        # Prefix completion on "@i" narrows to @i
        at_labels = {item["label"] for item in responses[5]["result"]["items"]}
        self.assertEqual(at_labels, {"@i"})

        # Hover on both c1 and f1 includes attached contracts
        for req_id in (6, 7):
            hover = responses[req_id]["result"]
            self.assertIsNotNone(hover)
            val = hover["contents"]["value"]
            self.assertIn("# @total", val)
            self.assertIn("# @req arg0 > 0", val)
            self.assertIn("# @ens ret >= 0", val)

    def test_completion_prefix_c_and_f(self):
        docs = {self.URI: self.SAMPLE_DOC + "C\nf\n"}
        c_res = lsp.get_completion(self.URI, {"line": 7, "character": 1}, docs)
        c_labels = {item["label"] for item in c_res["items"]}
        self.assertEqual(c_labels, {"C!", "C#", "C@"})

        f_res = lsp.get_completion(self.URI, {"line": 8, "character": 1}, docs)
        f_labels = {item["label"] for item in f_res["items"]}
        self.assertTrue({"f", "f1", "f2", "f3"}.issubset(f_labels))


if __name__ == "__main__":
    unittest.main()
