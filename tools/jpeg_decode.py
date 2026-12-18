"""Minimal pure-Python JPEG decoder -> RGB bytes.

Supports baseline (SOF0) and progressive (SOF2), 8-bit precision, 1-component
grayscale and 3-component YCbCr, Huffman coding, and restart markers.

Usage:
    python3 jpeg_decode.py input.jpg output.ppm

The public API is:

    frame, comps, qt = decode(path)   # parse + entropy-decode all scans
    rgb = to_rgb(frame, comps, qt)    # -> bytearray of w*h*3 bytes
"""
import struct

ZIGZAG = [
    0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5,
    12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
    35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
    58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63,
]


class Huff:
    def __init__(self, counts, symbols):
        self.lookup = {}
        code = 0
        k = 0
        for length in range(1, 17):
            for _ in range(counts[length - 1]):
                self.lookup[(length, code)] = symbols[k]
                k += 1
                code += 1
            code <<= 1

    def decode(self, br):
        code = 0
        for length in range(1, 17):
            code = (code << 1) | br.bit()
            v = self.lookup.get((length, code))
            if v is not None:
                return v
            if br.eof:
                # Ran out of scan data mid-code: treat as end-of-block.
                return 0
        raise ValueError("bad huffman code")


class BitReader:
    def __init__(self, data, pos):
        self.data = data
        self.pos = pos
        self.buf = 0
        self.cnt = 0
        self.eof = False

    def bit(self):
        if self.cnt == 0:
            if self.pos >= len(self.data):
                self.eof = True
                return 0
            b = self.data[self.pos]
            self.pos += 1
            if b == 0xFF:
                nxt = self.data[self.pos] if self.pos < len(self.data) else 0
                if nxt == 0x00:
                    self.pos += 1
                elif 0xD0 <= nxt <= 0xD7:
                    # restart marker: skip it and read the next data byte
                    self.pos += 1
                    if self.pos >= len(self.data):
                        self.eof = True
                        return 0
                    b = self.data[self.pos]
                    self.pos += 1
                else:
                    # hit a real marker: stop the scan here
                    self.pos -= 1
                    self.eof = True
                    return 0
            self.buf = b
            self.cnt = 8
        self.cnt -= 1
        return (self.buf >> self.cnt) & 1

    def bits(self, n):
        v = 0
        for _ in range(n):
            v = (v << 1) | self.bit()
        return v

    def receive_extend(self, s):
        if s == 0:
            return 0
        v = self.bits(s)
        if v < (1 << (s - 1)):
            v -= (1 << s) - 1
        return v


class _EobOnly:
    """Stand-in AC table for DC-only scans: always yields EOB (0x00)."""

    def decode(self, br):
        return 0


def build_huff(bits, vals):
    return Huff(bits, vals)


def decode(path):
    data = open(path, "rb").read()
    qt = {}
    huff_dc = {}
    huff_ac = {}
    frame = None
    restart_interval = 0
    i = 2
    # component state
    comps = None
    while i < len(data):
        if data[i] != 0xFF:
            i += 1
            continue
        m = data[i + 1]
        if m == 0xD8:
            i += 2
            continue
        if m == 0xD9:
            break
        if 0xD0 <= m <= 0xD7:
            i += 2
            continue
        seglen = struct.unpack(">H", data[i + 2:i + 4])[0]
        seg = data[i + 4:i + 2 + seglen]
        if m == 0xDB:  # DQT
            p = 0
            while p < len(seg):
                pq = seg[p] >> 4
                tq = seg[p] & 15
                p += 1
                if pq == 0:
                    tbl = list(seg[p:p + 64])
                    p += 64
                else:
                    tbl = list(struct.unpack(">64H", seg[p:p + 128]))
                    p += 128
                qt[tq] = tbl
        elif m == 0xC4:  # DHT
            p = 0
            while p < len(seg):
                tc = seg[p] >> 4
                th = seg[p] & 15
                p += 1
                counts = list(seg[p:p + 16])
                p += 16
                n = sum(counts)
                vals = list(seg[p:p + n])
                p += n
                h = build_huff(counts, vals)
                if tc == 0:
                    huff_dc[th] = h
                else:
                    huff_ac[th] = h
        elif m in (0xC0, 0xC1, 0xC2):  # SOF
            prec = seg[0]
            h, w = struct.unpack(">HH", seg[1:5])
            nc = seg[5]
            comps = []
            for c in range(nc):
                cid = seg[6 + c * 3]
                hv = seg[7 + c * 3]
                tq = seg[8 + c * 3]
                comps.append({
                    "id": cid, "h": hv >> 4, "v": hv & 15, "tq": tq,
                    "coefs": None, "dc": 0,
                })
            frame = {"w": w, "h": h, "nc": nc, "progressive": m == 0xC2}
        elif m == 0xDD:  # DRI
            restart_interval = struct.unpack(">H", seg[0:2])[0]
        elif m == 0xDA:  # SOS
            ns = seg[0]
            scomps = []
            for c in range(ns):
                cs = seg[1 + c * 2]
                td = seg[2 + c * 2] >> 4
                ta = seg[2 + c * 2] & 15
                scomps.append((cs, td, ta))
            ss = seg[1 + ns * 2]
            se = seg[2 + ns * 2]
            ah = seg[3 + ns * 2] >> 4
            al = seg[3 + ns * 2] & 15
            # allocate coefficient arrays
            hmax = max(c["h"] for c in comps)
            vmax = max(c["v"] for c in comps)
            for c in comps:
                if c["coefs"] is None:
                    cw = -(-frame["w"] * c["h"] // hmax // 8)
                    ch = -(-frame["h"] * c["v"] // vmax // 8)
                    c["bw"] = cw
                    c["bh"] = ch
                    c["coefs"] = [[0] * 64 for _ in range(cw * ch)]
            # Some encoders omit the AC Huffman table entirely when every
            # block is a single DC coefficient (the 1x1 placeholder assets in
            # this repo do exactly that, while still declaring se=63). Fall
            # back to an EOB-only table so the scan decodes instead of
            # crashing; the AC loop then terminates each block immediately.
            for _cs, _td, _ta in scomps:
                if _ta not in huff_ac:
                    huff_ac[_ta] = _EobOnly()
            scan_start = i + 2 + seglen
            i = scan_scan(data, scan_start, frame, comps, scomps,
                          huff_dc, huff_ac, qt, ss, se, ah, al,
                          restart_interval)
            continue
        i += 2 + seglen
    return frame, comps, qt


def scan_scan(data, pos, frame, comps, scomps, huff_dc, huff_ac, qt,
              ss, se, ah, al, restart_interval):
    hmax = max(c["h"] for c in comps)
    vmax = max(c["v"] for c in comps)
    br = BitReader(data, pos)
    by_id = {c["id"]: c for c in comps}
    scan_comps = []
    for cs, td, ta in scomps:
        c = by_id[cs]
        scan_comps.append((c, huff_dc.get(td), huff_ac.get(ta)))
    # Non-interleaved (single component) scans use the component's own
    # block grid as the MCU grid; interleaved scans use the frame MCU grid.
    if len(scan_comps) == 1:
        c0 = scan_comps[0][0]
        mcus_w = c0["bw"]
        mcus_h = c0["bh"]
        interleaved = False
    else:
        mcus_w = -(-frame["w"] // (8 * hmax))
        mcus_h = -(-frame["h"] // (8 * vmax))
        interleaved = True
    eobrun = 0
    for c, _, _ in scan_comps:
        c["dc"] = 0
    for my in range(mcus_h):
        if br.eof:
            break
        for mx in range(mcus_w):
            if br.eof:
                break
            for c, hdc, hac in scan_comps:
                if interleaved:
                    blocks = [(mx * c["h"] + h, my * c["v"] + v)
                              for v in range(c["v"]) for h in range(c["h"])]
                else:
                    blocks = [(mx, my)]
                for bx, by in blocks:
                        if bx >= c["bw"] or by >= c["bh"]:
                            continue
                        blk = c["coefs"][by * c["bw"] + bx]
                        if ss == 0:
                            # DC coefficient (present in baseline scans too)
                            if ah == 0:
                                s = hdc.decode(br)
                                diff = br.receive_extend(s)
                                c["dc"] += diff
                                blk[0] = c["dc"] << al
                            else:
                                if br.bit():
                                    blk[0] |= (1 << al)
                        if se > 0:
                            # AC scan
                            if ah == 0:
                                if eobrun > 0:
                                    eobrun -= 1
                                    k = se + 1
                                else:
                                    k = ss
                                while k <= se:
                                    if br.eof:
                                        break
                                    rs = hac.decode(br)
                                    r = rs >> 4
                                    s = rs & 15
                                    if s == 0:
                                        if r == 15:
                                            k += 16
                                            continue
                                        # EOB: end of block (baseline) or EOB run
                                        if r > 0:
                                            eobrun = (1 << r) + br.bits(r) - 1
                                        break
                                    k += r
                                    if k > se:
                                        break
                                    blk[ZIGZAG[k]] = br.receive_extend(s) << al
                                    k += 1
                            else:
                                # AC refinement (Ah > 0) -- canonical algorithm
                                k = ss
                                if eobrun > 0:
                                    eobrun -= 1
                                    while k <= se:
                                        idx = ZIGZAG[k]
                                        if blk[idx] != 0 and br.bit():
                                            if (blk[idx] & (1 << al)) == 0:
                                                blk[idx] += (1 << al) if blk[idx] > 0 else -(1 << al)
                                        k += 1
                                else:
                                    while k <= se:
                                        rs = hac.decode(br)
                                        r = rs >> 4
                                        s = rs & 15
                                        if s == 0:
                                            if r < 15:
                                                eobrun = (1 << r) + br.bits(r) - 1
                                                while k <= se:
                                                    idx = ZIGZAG[k]
                                                    if blk[idx] != 0 and br.bit():
                                                        if (blk[idx] & (1 << al)) == 0:
                                                            blk[idx] += (1 << al) if blk[idx] > 0 else -(1 << al)
                                                    k += 1
                                                break
                                            r = 16
                                        # skip r zero-history coefficients, refining
                                        # any nonzero ones encountered on the way
                                        while k <= se and r > 0:
                                            idx = ZIGZAG[k]
                                            if blk[idx] != 0:
                                                if br.bit():
                                                    if (blk[idx] & (1 << al)) == 0:
                                                        blk[idx] += (1 << al) if blk[idx] > 0 else -(1 << al)
                                            else:
                                                r -= 1
                                            k += 1
                                        if s:
                                            if k <= se:
                                                blk[ZIGZAG[k]] = br.receive_extend(s) << al
                                            k += 1
    # find next marker: skip stuffed 0xFF00 and RSTn.
    # br.pos is one past the byte held in br.buf; back up to that byte.
    p = br.pos - 1 if br.cnt > 0 else br.pos
    if p < 0:
        p = 0
    while p < len(data) - 1:
        if data[p] == 0xFF:
            nxt = data[p + 1]
            if nxt == 0x00 or (0xD0 <= nxt <= 0xD7):
                p += 2
                continue
            return p
        p += 1
    return len(data)


import math

# Precomputed 1-D IDCT basis: _COS[x][u] = C(u) * cos((2x+1) * u * pi / 16),
# where C(0) = 1/sqrt(2) and C(u) = 1 otherwise. Building this once avoids
# recomputing 4096 cosines per 8x8 block.
_COS = [
    [
        (1 / math.sqrt(2) if u == 0 else 1.0)
        * math.cos((2 * x + 1) * u * math.pi / 16)
        for u in range(8)
    ]
    for x in range(8)
]


def idct(blk, qt):
    """Simple separable IDCT -> 8x8 list of floats (0..255 range)."""
    out = [0.0] * 64
    tmp = [0.0] * 64
    # Dequantise once, then apply the basis rows.
    dq = [blk[i] * qt[i] for i in range(64)]
    for y in range(8):
        row = y * 8
        for x in range(8):
            cx = _COS[x]
            s = 0.0
            for u in range(8):
                s += cx[u] * dq[row + u]
            tmp[row + x] = s / 2
    for x in range(8):
        for y in range(8):
            cy = _COS[y]
            s = 0.0
            for v in range(8):
                s += cy[v] * tmp[v * 8 + x]
            out[y * 8 + x] = s / 2 + 128
    return out


def to_rgb(frame, comps, qt):
    w, h = frame["w"], frame["h"]
    hmax = max(c["h"] for c in comps)
    vmax = max(c["v"] for c in comps)
    planes = []
    for c in comps:
        pw = c["bw"] * 8
        ph = c["bh"] * 8
        plane = [0] * (pw * ph)
        q = qt[c["tq"]]
        for by in range(c["bh"]):
            for bx in range(c["bw"]):
                blk = c["coefs"][by * c["bw"] + bx]
                pix = idct(blk, q)
                for yy in range(8):
                    row = (by * 8 + yy) * pw + bx * 8
                    for xx in range(8):
                        v = pix[yy * 8 + xx]
                        plane[row + xx] = 0 if v < 0 else (255 if v > 255 else int(v))
        planes.append((plane, pw, ph, c["h"], c["v"]))
    rgb = bytearray(w * h * 3)
    if len(planes) == 1:
        # Grayscale: replicate the single plane into R, G and B.
        plane, pw, ph, ch, cv = planes[0]
        for y in range(h):
            for x in range(w):
                v = plane[y * pw + x]
                o = (y * w + x) * 3
                rgb[o] = rgb[o + 1] = rgb[o + 2] = v
        return rgb
    for y in range(h):
        for x in range(w):
            vals = []
            for plane, pw, ph, ch, cv in planes:
                sx = x * ch // hmax
                sy = y * cv // vmax
                vals.append(plane[sy * pw + sx])
            Y, Cb, Cr = vals[0], vals[1] - 128, vals[2] - 128
            r = Y + 1.402 * Cr
            g = Y - 0.344136 * Cb - 0.714136 * Cr
            b = Y + 1.772 * Cb
            o = (y * w + x) * 3
            rgb[o] = 0 if r < 0 else (255 if r > 255 else int(r))
            rgb[o + 1] = 0 if g < 0 else (255 if g > 255 else int(g))
            rgb[o + 2] = 0 if b < 0 else (255 if b > 255 else int(b))
    return rgb


def main(argv):
    if len(argv) != 3:
        print("usage: %s input.jpg output.ppm" % argv[0])
        return 2
    frame, comps, qt = decode(argv[1])
    rgb = to_rgb(frame, comps, qt)
    w, h = frame["w"], frame["h"]
    with open(argv[2], "wb") as f:
        f.write(b"P6\n%d %d\n255\n" % (w, h))
        f.write(bytes(rgb))
    print("decoded %dx%d -> %s" % (w, h, argv[2]))
    return 0


if __name__ == "__main__":
    import sys
    raise SystemExit(main(sys.argv))
