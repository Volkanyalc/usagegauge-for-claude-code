#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""UsageGauge statusLine hook for Claude Code.

Reads Claude Code's statusLine JSON payload from stdin, writes strictly
allow-listed rate_limits fields to ~/.usagegauge/quota.json atomically with
owner-only permissions (0600), and prints a concise status line summary.
Zero extra API calls or token usage — only consumes local data already provided
by Claude Code.

Setup (~/.claude/settings.json):
  "statusLine": {
    "type": "command",
    "command": "python3 \"$HOME/.usagegauge/usage_statusline.py\""
  }
"""
import json
import math
import os
import sys
import tempfile
import time

MAX_STDIN_BYTES = 1_048_576
QF = os.path.abspath(
    os.path.expanduser(os.environ.get('USAGEGAUGE_QUOTA_PATH', '~/.usagegauge/quota.json'))
)


def _finite_number(val):
    if isinstance(val, bool) or not isinstance(val, (int, float)):
        return None
    return val if math.isfinite(val) else None


def _clean_window(obj):
    if not isinstance(obj, dict):
        return {}
    out = {}
    pct = _finite_number(obj.get('used_percentage'))
    if pct is not None:
        out['used_percentage'] = max(0.0, min(100.0, float(pct)))
    resets = _finite_number(obj.get('resets_at'))
    if resets is not None and resets > 0:
        out['resets_at'] = resets
    return out


def _clean_sub(d):
    raw = d.get('subscription')
    if not raw and isinstance(d.get('account'), dict):
        raw = d['account'].get('subscription_type')
    if isinstance(raw, str):
        s = raw.strip()[:32]
        return s or None
    return None


try:
    raw_in = sys.stdin.read(MAX_STDIN_BYTES)
    d = json.loads(raw_in) if raw_in else {}
    if not isinstance(d, dict):
        d = {}
except Exception:
    d = {}

rl = d.get('rate_limits') if isinstance(d.get('rate_limits'), dict) else {}
fh = _clean_window(rl.get('five_hour'))
sd = _clean_window(rl.get('seven_day'))

if rl:
    rec = {
        'captured_at': int(time.time()),
        'five_hour': fh,
        'seven_day': sd,
        'subscription': _clean_sub(d),
    }
    tmp_path = None
    try:
        qdir = os.path.dirname(QF)
        os.makedirs(qdir, mode=0o700, exist_ok=True)
        with tempfile.NamedTemporaryFile(
            mode='w', encoding='utf-8', dir=qdir, prefix='.quota.', suffix='.tmp', delete=False
        ) as f:
            tmp_path = f.name
            json.dump(rec, f)
        os.chmod(tmp_path, 0o600)
        os.replace(tmp_path, QF)
        tmp_path = None
    except Exception:
        if tmp_path and os.path.exists(tmp_path):
            try:
                os.unlink(tmp_path)
            except OSError:
                pass

model_obj = d.get('model') if isinstance(d.get('model'), dict) else {}
model = model_obj.get('display_name') if isinstance(model_obj.get('display_name'), str) else 'Claude'
model = model.strip()[:48] or 'Claude'
parts = [model]
if 'used_percentage' in fh:
    parts.append(f"5h {fh['used_percentage']:.0f}%")
if 'used_percentage' in sd:
    parts.append(f"7d {sd['used_percentage']:.0f}%")
print(' · '.join(parts))
