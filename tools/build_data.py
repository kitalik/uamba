#!/usr/bin/env python3
"""Словари -> компактные бинарники для движка. Запуск: python3 tools/build_data.py"""
import array, math, os, struct
from collections import Counter
from multiprocessing import Pool
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
ALPHA = {'en': "abcdefghijklmnopqrstuvwxyz'-",
         'ru': "абвгдежзийклмнопрстуфхцчшщъыьэюя'-",
         'uk': "абвгґдеєжзиіїйклмнопрстуфхцчшщьюя'-"}
# Редкие русские формы, которые набираются теми же клавишами, что частые украинские слова.
DROP = {'ru': {'мены'}}
def h64(s):
    h = 0xcbf29ce484222325
    for c in s: h = ((h ^ ord(c)) * 0x100000001b3) & 0xffffffffffffffff
    return h
def norm(w, l):
    w = w.strip().lower().replace('’', "'").replace('ʼ', "'")
    return w.replace('ё', 'е') if l == 'ru' else w
def build(l):
    letters = ALPHA[l]
    words = set()
    for f in (f'data/words/{l}.txt', f'data/extra_{l}.txt'):
        with open(os.path.join(ROOT, f), encoding='utf-8') as fh:
            for line in fh: words.update(norm(w, l) for w in line.split())
    words = {w for w in words if w and all(c in letters for c in w)} - DROP.get(l, set())
    idx = {c: i for i, c in enumerate(letters)}; n = len(letters) + 3   # + ^ $ other
    B, E = n - 3, n - 2
    c3, c2 = Counter(), Counter()
    pref = set()
    for w in words:
        s = [B, B] + [idx[c] for c in w] + [E]
        for i in range(2, len(s)):
            c3[(s[i-2], s[i-1], s[i])] += 1; c2[(s[i-2], s[i-1])] += 1
        for k in range(2, min(9, len(w)) + 1): pref.add(w[:k])
    lm = array.array('f', (math.log((c3[(a, b, c)] + .02) / (c2[(a, b)] + .8))
                           for a in range(n) for b in range(n) for c in range(n)))
    W = array.array('Q', sorted(h64(w) for w in words)); P = array.array('Q', sorted(h64(p) for p in pref))
    out = bytearray(b'LSW1') + struct.pack('<III', len(letters), len(W), len(P))
    out += letters.encode('utf-16-le') + lm.tobytes()
    out += b'\0' * (-len(out) % 8) + W.tobytes() + P.tobytes()
    os.makedirs(os.path.join(ROOT, 'Resources'), exist_ok=True)
    open(os.path.join(ROOT, 'Resources', l + '.bin'), 'wb').write(out)
    print(l, 'слов', len(W), 'начал', len(P), 'МБ', round(len(out) / 1e6, 1))
if __name__ == '__main__':
    with Pool(3) as p: p.map(build, ALPHA)
