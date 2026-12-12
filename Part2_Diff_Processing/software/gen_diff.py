"""Stimulus, expected outputs and accuracy analysis for Part 2 (differential frames).

Usage:
  python gen_diff.py                                   # synthetic frames + random weights
  python gen_diff.py --frames X0.txt X1.txt X2.txt X3.txt [--w w_int.npy]
      frames: the provided input batch, 2048 decimal values each, [8, 16, 16] (C, H, W), 0..255
      w_int.npy: [8, 8, 3, 3] integer weights [oc, ic, ky, kx] (-7..7), the same W as Part 1

Stimulus (324 lines each, one padded pixel (18 x 18) per line, row7..row0, 4 bits per row):
  act_x0_high.txt, act_x0_low.txt   X0 nibbles (unsigned)
  act_dx1.txt .. act_dx3.txt        dXi = Xi - X0, saturated to 4-bit signed (-8..7)
  act_x{1,2,3}_{high,low}.txt       nibbles of X1..X3, only for the conventional run
  weight_itile0_otile0_kij0..8.txt  same format as Part 1
  acc_address.txt                   kij*324 + nij, 9 per output pixel (relative to the pass)
Expected outputs (256 lines, col7..col0, 32 bits per column):
  y0.txt                            Y0 = W x X0 (from the two nibble passes)
  y1.txt .. y3.txt                  Yi = Y0 + W x dXi (differential, with saturation)
  yconv0.txt .. yconv3.txt          W x Xi with the full 8-bit Xi (conventional)
"""
import argparse
import numpy as np

ROW = COL = 8
K = 3
H = W = 16
HP, WP = H + 2, W + 2
LEN_NIJ = HP * WP
LEN_ONIJ = H * W


def bits(v, n):
    return format(int(v) & ((1 << n) - 1), '0{}b'.format(n))


def load_frame(path):
    if path.endswith('.npy'):
        return np.load(path).reshape(ROW, H, W).astype(np.int64)
    tokens = [t for line in open(path) if not line.strip().startswith('#') for t in line.replace(',', ' ').split()]
    if all(set(t) <= {'0', '1'} and len(t) == 8 * ROW for t in tokens):          # one binary line per pixel
        pix = np.array([[int(t[8 * (ROW - 1 - r): 8 * (ROW - r)], 2) for r in range(ROW)] for t in tokens]).T
        n = pix.shape[1]
        if n == LEN_NIJ:
            return pix.reshape(ROW, HP, WP)[:, 1:1 + H, 1:1 + W]
        return pix.reshape(ROW, H, W)
    vals = np.array([int(t) for t in tokens], dtype=np.int64)
    if vals.size == ROW * LEN_NIJ:
        return vals.reshape(ROW, HP, WP)[:, 1:1 + H, 1:1 + W]
    return vals.reshape(ROW, H, W)


def pad_flat(x):
    xp = np.zeros((ROW, HP, WP), dtype=np.int64)
    xp[:, 1:1 + H, 1:1 + W] = x
    return xp.reshape(ROW, LEN_NIJ)


def conv(w, x):
    """W x X for one frame: [COL, LEN_ONIJ]"""
    xp = pad_flat(x).reshape(ROW, HP, WP)
    out = np.zeros((COL, H, W), dtype=np.int64)
    for oy in range(H):
        for ox in range(W):
            out[:, oy, ox] = np.einsum('cikl,ikl->c', w, xp[:, oy:oy + K, ox:ox + K])
    return out.reshape(COL, LEN_ONIJ)


def write_act(name, x):
    xp = pad_flat(x)
    with open(name, 'w') as f:
        f.write('#each_line_is_one_time_step_(nij)#\n#row7[msb-lsb],row6,...,row0[msb-lsb]#\n#................#\n')
        for nij in range(LEN_NIJ):
            f.write(''.join(bits(xp[r, nij], 4) for r in reversed(range(ROW))) + '\n')


def write_out(name, y, comment):
    with open(name, 'w') as f:
        f.write('#{}#\n#col7[msb-lsb],col6,...,col0[msb-lsb]#\n#................#\n'.format(comment))
        for o in range(LEN_ONIJ):
            f.write(''.join(bits(y[c, o], 32) for c in reversed(range(COL))) + '\n')


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--frames', nargs=4)
    p.add_argument('--w')
    p.add_argument('--seed', type=int, default=0)
    a = p.parse_args()
    rng = np.random.default_rng(a.seed)

    if a.frames:
        X = [load_frame(f) for f in a.frames]
    else:   # synthetic video: X0 plus small changes that grow with i
        x0 = rng.integers(0, 256, (ROW, H, W))
        X = [x0] + [np.clip(x0 + np.rint(rng.normal(0, 2.5 * i, x0.shape)), 0, 255).astype(np.int64) for i in (1, 2, 3)]
    w = np.load(a.w).astype(np.int64) if a.w else rng.integers(-7, 8, (COL, ROW, K, K))
    assert all(x.shape == (ROW, H, W) and x.min() >= 0 and x.max() <= 255 for x in X)
    assert w.shape == (COL, ROW, K, K) and w.min() >= -8 and w.max() <= 7

    x0h, x0l = X[0] >> 4, X[0] & 15
    dX_raw = [X[i] - X[0] for i in (1, 2, 3)]
    dX = [np.clip(d, -8, 7) for d in dX_raw]

    write_act('act_x0_high.txt', x0h)
    write_act('act_x0_low.txt', x0l)
    for i in (1, 2, 3):
        write_act('act_dx{}.txt'.format(i), dX[i - 1])
        write_act('act_x{}_high.txt'.format(i), X[i] >> 4)
        write_act('act_x{}_low.txt'.format(i), X[i] & 15)
    for kij in range(K * K):
        with open('weight_itile0_otile0_kij{}.txt'.format(kij), 'w') as f:
            f.write('#line_c_is_output_channel_c#\n#row7[msb-lsb],row6,...,row0[msb-lsb]#\n#................#\n')
            for c in range(COL):
                f.write(''.join(bits(w[c, r, kij // K, kij % K], 4) for r in reversed(range(ROW))) + '\n')
    with open('acc_address.txt', 'w') as f:
        f.write('#psum_sram_address=kij*324+nij#\n#9_lines_per_output_pixel#\n#................#\n')
        for o in range(LEN_ONIJ):
            oy, ox = o // W, o % W
            for kij in range(K * K):
                f.write(bits(kij * LEN_NIJ + (oy + kij // K) * WP + ox + kij % K, 12) + '\n')

    Y0 = 16 * conv(w, x0h) + conv(w, x0l)
    exact = [conv(w, x) for x in X]
    assert (Y0 == exact[0]).all()
    Yd = [Y0 + conv(w, d) for d in dX]
    write_out('y0.txt', Y0, 'Y0=16*(W*X0_high)+W*X0_low')
    for i in (1, 2, 3):
        write_out('y{}.txt'.format(i), Yd[i - 1], 'Y{0}=Y0+W*dX{0}'.format(i))
    for i in range(4):
        write_out('yconv{}.txt'.format(i), exact[i], 'W*X{}_with_8-bit_X'.format(i))
    assert max(np.abs(y).max() for y in Yd + exact) < 2 ** 31

    lines = ['Frame  dX saturated   max|err|        MSE      SQNR(dB)   (Yi differential vs. W x Xi with 8-bit Xi)']
    for i in (1, 2, 3):
        err = Yd[i - 1] - exact[i]
        sat = np.mean(dX_raw[i - 1] != dX[i - 1])
        mse = np.mean(err.astype(float) ** 2)
        sig = np.mean(exact[i].astype(float) ** 2)
        sqnr = float('inf') if mse == 0 else (10 * np.log10(sig / mse) if sig > 0 else float('nan'))
        lines.append('X{}     {:7.2f} %   {:10d}  {:12.2f}   {:10.2f}'.format(i, 100 * sat, int(np.abs(err).max()), mse, sqnr))
    lines.append('dX range before saturation: {} .. {}'.format(min(d.min() for d in dX_raw), max(d.max() for d in dX_raw)))
    lines.append('max |Y| = {} (needs {} bits signed)'.format(int(max(np.abs(y).max() for y in exact)),
                                                         int(max(np.abs(y).max() for y in exact)).bit_length() + 1))
    open('analysis.txt', 'w').write('\n'.join(lines) + '\n')
    print('\n'.join(lines))


if __name__ == '__main__':
    main()
