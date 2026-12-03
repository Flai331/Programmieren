#!/usr/bin/env python3
"""Erzeugt Freischalt-Codes (Vollversion) für den Rettungshunde Theorie-Trainer.

Aufbau: 2 Byte Seriennummer + die ersten 4 Byte von HMAC-SHA256(_SECRET, Seriennummer),
Base32 (A-Z, 2-7), Format XXXXX-XXXXX. Passt zu verifyCode() in build_html.py.

  python gen_codes.py 5          # 5 Codes, Seriennummern zufällig
  python gen_codes.py --von 1 --bis 20   # Seriennummern 1 bis 20 (fortlaufend)
"""
import argparse, hashlib, hmac, secrets

# Muss genau gleich sein wie _SECRET in build_html.py!
SECRET = b'RHTT-v1::Rettungshunde-Theorie::change-before-release'
ALPHA = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'

def b32(data: bytes) -> str:
    buf = bits = 0; out = ''
    for x in data:
        buf = (buf << 8) | x; bits += 8
        while bits >= 5:
            bits -= 5; out += ALPHA[(buf >> bits) & 31]
    if bits: out += ALPHA[(buf << (5 - bits)) & 31]
    return out

def make_code(serial: int) -> str:
    s = serial.to_bytes(2, 'big')
    mac = hmac.new(SECRET, s, hashlib.sha256).digest()[:4]
    c = b32(s + mac)  # 10 Zeichen
    return f'{c[:5]}-{c[5:]}'

if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('anzahl', nargs='?', type=int, default=1)
    p.add_argument('--von', type=int); p.add_argument('--bis', type=int)
    a = p.parse_args()
    serials = range(a.von, a.bis + 1) if a.von is not None else \
        [secrets.randbelow(65536) for _ in range(a.anzahl)]
    for n in serials:
        print(f'{n:5d}  {make_code(n)}')
