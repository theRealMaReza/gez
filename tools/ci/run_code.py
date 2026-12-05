#!/usr/bin/env python3
"""Phase 19: a join code from a CI run id, so the Mac host and the Windows
guest of the "Multiplayer through Epic" job find each other without talking.
Same alphabet as JoinCode (no 0/O, 1/I/L)."""
import hashlib
import sys

ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
digest = hashlib.sha256(sys.argv[1].encode()).digest()
chars = [ALPHABET[b % len(ALPHABET)] for b in digest[:6]]
print("".join(chars[:3]) + "-" + "".join(chars[3:]))
