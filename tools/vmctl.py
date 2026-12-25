#!/usr/bin/env python3
"""Drive a VM from vm.sh:  vmctl.py NAME ACTION [ARG...] [ACTION ARG...]
shot FILE | key super-d | type TEXT | click X Y (0-1280,0-800) | rclick X Y (right button) | drag X1 Y1 X2 Y2 | scroll STEPS (down; negative: up) | wait SECONDS | net on/off (network cable) | reset | quit"""
import json, os, socket, struct, sys, time
B = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
name, args = sys.argv[1], sys.argv[2:]
s = socket.socket(socket.AF_UNIX); s.connect(f"{B}/out/vm/{name}/qmp"); f = s.makefile("rw")
def cmd(c, **a):
    f.write(json.dumps({"execute": c, "arguments": a}) + "\n"); f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r: return r["return"]
        if "error" in r: raise SystemExit(f"{c}: {r['error']['desc']}")
f.readline(); cmd("qmp_capabilities")
ALIAS = {"super": "meta_l", "enter": "ret", "space": "spc", "print": "print"}
SYM = {" ": "spc", "-": "minus", "=": "equal", ".": "dot", ",": "comma", "/": "slash", "\\": "backslash", ";": "semicolon",
       "'": "apostrophe", "`": "grave_accent", "[": "bracket_left", "]": "bracket_right", "\n": "ret", "\t": "tab"}
SH = dict(zip('_+><?|:"~{}!@#$%^&*()', "minus equal dot comma slash backslash semicolon apostrophe grave_accent bracket_left bracket_right 1 2 3 4 5 6 7 8 9 0".split()))
def press(keys): cmd("send-key", keys=[{"type": "qcode", "data": k} for k in keys], **{"hold-time": 30}); time.sleep(.13)
def pointer(x, y, btn="left"):
    ev = [{"type": "abs", "data": {"axis": a, "value": int(v * 32767 / m)}} for a, v, m in (("x", x, 1280), ("y", y, 800))]
    cmd("input-send-event", events=ev); time.sleep(.1)
    for d in (True, False):
        cmd("input-send-event", events=[{"type": "btn", "data": {"button": btn, "down": d}}]); time.sleep(.08)
def drag(x1, y1, x2, y2, steps=12):
    at = lambda x, y: cmd("input-send-event", events=[{"type": "abs", "data": {"axis": a, "value": int(v * 32767 / m)}} for a, v, m in (("x", x, 1280), ("y", y, 800))])
    button = lambda down: cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": down}}])
    at(x1, y1); time.sleep(.15); button(True); time.sleep(.15)
    for i in range(1, steps + 1): at(x1 + (x2 - x1) * i / steps, y1 + (y2 - y1) * i / steps); time.sleep(.03)
    time.sleep(.1); button(False); time.sleep(.1)
def vnc_shot(out):
    """With 3D graphics QEMU's own screendump has nothing to show: ask over VNC."""
    from PIL import Image
    v = socket.socket(socket.AF_UNIX); v.settimeout(20); v.connect(f"{B}/out/vm/{name}/vnc"); r = v.makefile("rb")
    r.read(12); v.sendall(b"RFB 003.008\n"); r.read(r.read(1)[0]); v.sendall(b"\1"); r.read(4); v.sendall(b"\1")
    w, h = struct.unpack(">HH", r.read(4)); r.read(16); r.read(struct.unpack(">I", r.read(4))[0])
    v.sendall(struct.pack(">BxxxBBBBHHHBBBxxx", 0, 32, 24, 0, 1, 255, 255, 255, 16, 8, 0) + struct.pack(">BxHi", 2, 1, 0) + struct.pack(">BBHHHH", 3, 0, 0, 0, w, h))
    img = Image.new("RGB", (w, h)); left = w * h
    while left > 0:
        if r.read(1) != b"\0": raise SystemExit("unexpected VNC message")
        for _ in range(struct.unpack(">xH", r.read(3))[0]):
            x, y, a, b, enc = struct.unpack(">HHHHi", r.read(12)); img.paste(Image.frombytes("RGB", (a, b), r.read(a * b * 4), "raw", "BGRX"), (x, y)); left -= a * b
    img.save(out)
i = 0
def nxt():
    global i; i += 1; return args[i - 1]
while i < len(args):
    a = nxt()
    if a == "shot":
        out = f"{B}/out/vm/{name}/{nxt()}.png"
        if os.path.exists(f"{B}/out/vm/{name}/vnc"): vnc_shot(out)
        else: cmd("screendump", filename=out, format="png")
    elif a == "key": press([ALIAS.get(k, k) for k in nxt().split("-")])
    elif a == "type":
        for c in nxt().encode().decode("unicode_escape"):
            if c in SH: press(["shift", SH[c]])
            elif c.isupper(): press(["shift", c.lower()])
            else: press([SYM.get(c, c)])
    elif a in ("click", "rclick"): pointer(float(nxt()), float(nxt()), "left" if a == "click" else "right")
    elif a == "drag": drag(*(float(nxt()) for _ in range(4)))
    elif a == "scroll":
        n = int(nxt())
        for d in (True, False) * abs(n):
            cmd("input-send-event", events=[{"type": "btn", "data": {"button": "wheel-down" if n > 0 else "wheel-up", "down": d}}]); time.sleep(.04)
    elif a == "wait": time.sleep(float(nxt()))
    elif a == "net": cmd("set_link", name="net", up=nxt() == "on")
    elif a == "reset": cmd("system_reset")
    elif a == "quit": cmd("quit")
    else: raise SystemExit("unknown action " + a)
