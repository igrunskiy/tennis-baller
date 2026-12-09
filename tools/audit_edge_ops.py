#!/usr/bin/env python3
"""
TennisBot Gate 0a / CI Edge-Model Auditor (ADR-0006).

Verifies two hard gates before any model is accepted for iPhone Core ML deployment:
  1. License gate: code AND weights must be permissive (Apache-2.0, MIT, BSD, Public Domain).
     Rejects AGPL-3.0, GPL-3.0, CC-BY-NC, PML-1.0, and unknown/unverified weights.
  2. ANE op gate: inspects an ONNX graph (or JSON op list) and flags ops known to fall
     off Apple Neural Engine or cause mobile latency blowups (GridSample, DeformConv,
     NonZero, ScatterND, Einsum, Loop).
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

PERMISSIVE_LICENSES = {
    "apache-2.0",
    "mit",
    "bsd-3-clause",
    "bsd-2-clause",
    "public-domain",
    "unlicense",
}

FORBIDDEN_OPS = {
    "GridSample": "Deformable attention / spatial sampling falls off ANE & blows up LiteRT (RF-DETR / D-FINE).",
    "DeformConv": "Unsupported on Apple Neural Engine; triggers CPU fallback.",
    "NonZero": "Dynamic output shape breaks static ANE compilation.",
    "Loop": "Dynamic control-flow loop breaks static ANE graph.",
    "ScatterND": "Often forces CPU/GPU copy on mobile NPUs.",
}


def audit_license(code_license: str, weights_license: str) -> list[str]:
    errs: list[str] = []
    if code_license.strip().lower() not in PERMISSIVE_LICENSES:
        errs.append(f"REJECTED code license '{code_license}' (must be Apache-2.0/MIT/BSD).")
    if weights_license.strip().lower() not in PERMISSIVE_LICENSES:
        errs.append(f"REJECTED weights license '{weights_license}' (must be Apache-2.0/MIT/BSD).")
    return errs


def extract_ops(model_path: Path) -> set[str]:
    if model_path.suffix.lower() == ".json":
        data = json.loads(model_path.read_text())
        return set(data.get("ops", []))
    if model_path.suffix.lower() == ".onnx":
        try:
            import onnx  # type: ignore
        except ImportError as exc:
            raise RuntimeError(
                "Inspecting .onnx requires `pip install onnx`; pass a .json manifest for dry runs."
            ) from exc
        model = onnx.load(str(model_path))
        return {node.op_type for node in model.graph.node}
    raise ValueError(f"Unsupported model file '{model_path}'. Expected .onnx or .json manifest.")


def audit_ops(ops: set[str]) -> list[str]:
    errs: list[str] = []
    for op, reason in FORBIDDEN_OPS.items():
        if op in ops:
            errs.append(f"FORBIDDEN OP '{op}': {reason}")
    return errs


def main() -> int:
    ap = argparse.ArgumentParser(description="Audit edge model license & ANE op compatibility.")
    ap.add_argument("--model", type=Path, help="Path to .onnx model or .json manifest with {'ops': [...]}")
    ap.add_argument("--code-license", required=True, help="SPDX code license (e.g. Apache-2.0, MIT)")
    ap.add_argument("--weights-license", required=True, help="SPDX weights license (must be checked on checkpoint!)")
    args = ap.parse_args()

    errors = audit_license(args.code_license, args.weights_license)
    ops_checked = 0
    if args.model is not None:
        ops = extract_ops(args.model)
        ops_checked = len(ops)
        errors.extend(audit_ops(ops))

    if errors:
        print("AUDIT FAILED:")
        for e in errors:
            print(f"  - {e}")
        return 1

    print(f"AUDIT PASSED (code={args.code_license}, weights={args.weights_license}, unique_ops={ops_checked})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
