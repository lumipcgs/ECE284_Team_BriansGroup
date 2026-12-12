"""Generate testbench stimulus/golden files for one conv layer of the squeezed VGG16.

  python gen_layer.py --layer 27 --ckpt model_best_pth.tar --out l27
  python gen_layer.py --layer 24 --ckpt model_best_pth.tar --out l24 --image cat.jpg
  python gen_layer.py --layer 30 --ckpt model_best_pth.tar --out l30 --cifar ./data --index 3
"""
import argparse, os, sys
import torch
import torch.nn as nn
import torch.nn.functional as F

BW, PSUM_BW, ROW, COL = 4, 16, 8, 8
ACC_BASE, RELU_BASE = 512, 768
MEAN = (0.4914, 0.4822, 0.4465)
STD = (0.2470, 0.2435, 0.2616)


def build_model(ckpt):
    from models import VGG16_quant
    from models.quant_layer import QuantConv2d
    model = VGG16_quant()
    model.features[24] = QuantConv2d(256, 8, kernel_size=3, padding=1)
    model.features[25] = nn.BatchNorm2d(8)
    model.features[27] = QuantConv2d(8, 8, kernel_size=3, padding=1)
    model.features[28] = nn.Identity()  # BN removed; slot kept so later indices match the checkpoint
    model.features[30] = QuantConv2d(8, 512, kernel_size=3, padding=1)
    sd = torch.load(ckpt, map_location='cpu', weights_only=False)['state_dict']
    missing, unexpected = model.load_state_dict(sd, strict=False)
    assert not unexpected and all(k.endswith('.weight_q') for k in missing), (missing, unexpected)
    model.eval()
    return model


def get_image(args):
    import torchvision.transforms as T
    tf = T.Compose([T.ToTensor(), T.Normalize(MEAN, STD)])
    if args.image:
        from PIL import Image
        pic = Image.open(args.image).convert('RGB').resize((32, 32))
        return tf(pic).unsqueeze(0), f'image file {args.image}'
    if args.cifar:
        import torchvision
        ds = torchvision.datasets.CIFAR10(args.cifar, train=False, download=True, transform=tf)
        img, label = ds[args.index]
        return img.unsqueeze(0), f'CIFAR-10 test image #{args.index} (label {label})'
    g = torch.Generator().manual_seed(0)
    img = F.interpolate(torch.rand(1, 3, 8, 8, generator=g), size=32, mode='bilinear', align_corners=False)
    img = (img - torch.tensor(MEAN).view(1, 3, 1, 1)) / torch.tensor(STD).view(1, 3, 1, 1)
    return img, 'synthetic image (seed 0)'


def to_bin(v, bits):
    v = int(v)
    assert -(1 << (bits - 1)) <= v < (1 << bits), f'{v} does not fit in {bits} bits'
    return format(v & ((1 << bits) - 1), f'0{bits}b')


def word(vec, bits):
    return ''.join(to_bin(vec[i], bits) for i in reversed(range(len(vec))))


def write(path, tag, lines):
    with open(path, 'w') as f:
        f.write(f'#{tag}\n#msb=row7/col7\n#lsb=row0/col0\n')
        f.write('\n'.join(lines) + '\n')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--layer', type=int, required=True, help='index in model.features')
    ap.add_argument('--ckpt', required=True, help='checkpoint file')
    ap.add_argument('--out', required=True, help='output folder')
    ap.add_argument('--models', default=os.path.dirname(os.path.abspath(__file__)),
                    help='folder that contains the models/ package')
    ap.add_argument('--image', default=None, help='your own image file')
    ap.add_argument('--cifar', default=None, help='CIFAR-10 data folder')
    ap.add_argument('--index', type=int, default=0, help='CIFAR-10 test image index')
    args = ap.parse_args()
    sys.path.insert(0, args.models)
    from models.quant_layer import QuantConv2d, act_quantization
    os.makedirs(args.out, exist_ok=True)

    # ---------- model, hooks, inference ----------
    model = build_model(args.ckpt)
    layer = model.features[args.layer]
    assert isinstance(layer, QuantConv2d), f'features[{args.layer}] is {type(layer).__name__}, not QuantConv2d'

    nxt = None  # next conv reached through only Identity/ReLU (Step 1 check)
    for m in list(model.features)[args.layer + 1:]:
        if isinstance(m, QuantConv2d):
            nxt = m
            break
        if not isinstance(m, (nn.Identity, nn.ReLU)):
            break

    saved = {}
    layer.register_forward_pre_hook(lambda m, i: saved.__setitem__('in', i[0].detach().clone()))
    layer.register_forward_hook(lambda m, i, o: saved.__setitem__('out', o.detach().clone()))
    if nxt is not None:
        nxt.register_forward_pre_hook(lambda m, i: saved.__setitem__('next', i[0].detach().clone()))
    img, img_desc = get_image(args)
    with torch.no_grad():
        pred = model(img).argmax(1).item()

    # ---------- integer weight / activation ----------
    a_delta = layer.act_alpha.item() / (2 ** BW - 1)
    w_delta = layer.weight_quant.wgt_alpha.item() / (2 ** (BW - 1) - 1)
    with torch.no_grad():
        w_int = torch.round(layer.weight_quant(layer.weight) / w_delta)
        x_int = torch.round(act_quantization(BW)(saved['in'], layer.act_alpha) / a_delta)[0]
    assert w_int.abs().max() <= 7, 'weight out of -7..7'
    assert x_int.min() >= 0 and x_int.max() <= 15, 'activation out of 0..15 (input of features[0] can be negative)'

    OC, IC = w_int.shape[:2]
    assert IC % ROW == 0 and OC % COL == 0, f'{IC}->{OC} channels are not multiples of 8'
    n_it, n_ot = IC // ROW, OC // COL
    x_pad = F.pad(x_int, (1, 1, 1, 1))
    H, W = x_pad.shape[1:]
    OW = W - 2
    n_nij, n_onij = H * W, (H - 2) * OW
    assert 9 * n_nij <= ACC_BASE, f'feature map too large: 9*{n_nij} psums overlap acc_base'

    # ---------- psum SRAM addresses per output pixel ----------
    addr = []
    for o in range(n_onij):
        oy, ox = divmod(o, OW)
        addr.append([kij * n_nij + (oy + kij // 3) * W + (ox + kij % 3) for kij in range(9)])
    write(f'{args.out}/acc_address_first.txt', 'acc_address_itile0',
          [to_bin(a, 11) for o in range(n_onij) for a in addr[o]])
    write(f'{args.out}/acc_address_rest.txt', 'acc_address_itile_gt0',
          [to_bin(a, 11) for o in range(n_onij) for a in addr[o] + [ACC_BASE + o]])

    # ---------- per-tile files ----------
    for it in range(n_it):
        xt = x_pad[it * ROW:(it + 1) * ROW].reshape(ROW, -1)
        write(f'{args.out}/activation_tile{it}.txt', f'activation_itile{it}',
              [word(xt[:, n], BW) for n in range(n_nij)])

    peak = 0
    full = torch.zeros(OC, n_onij)
    for ot in range(n_ot):
        acc = torch.zeros(n_onij, COL)
        for it in range(n_it):
            xt = x_pad[it * ROW:(it + 1) * ROW].reshape(ROW, -1)
            wt = w_int[ot * COL:(ot + 1) * COL, it * ROW:(it + 1) * ROW]
            psum = torch.stack([xt.t() @ wt[:, :, k // 3, k % 3].t() for k in range(9)])  # [kij, nij, col]
            for k in range(9):
                write(f'{args.out}/weight_itile{it}_otile{ot}_kij{k}.txt', f'weight_it{it}_ot{ot}_kij{k}',
                      [word(wt[c, :, k // 3, k % 3], BW) for c in range(COL)])
            write(f'{args.out}/psum_itile{it}_otile{ot}.txt', f'psum_it{it}_ot{ot}',
                  [word(psum[k, n], PSUM_BW) for k in range(9) for n in range(n_nij)])
            for o in range(n_onij):
                acc[o] += psum.reshape(-1, COL)[addr[o]].sum(0)
            peak = max(peak, psum.abs().max().item(), acc.abs().max().item())
            write(f'{args.out}/out_acc_itile{it}_otile{ot}.txt', f'acc_it{it}_ot{ot}',
                  [word(acc[o], PSUM_BW) for o in range(n_onij)])
        write(f'{args.out}/out_relu_otile{ot}.txt', f'relu_ot{ot}',
              [word(F.relu(acc[o]), PSUM_BW) for o in range(n_onij)])
        full[ot * COL:(ot + 1) * COL] = acc.t()

    # ---------- checks ----------
    assert peak < 2 ** (PSUM_BW - 1), f'psum overflow: {peak}'
    assert torch.equal(full, F.conv2d(x_int.unsqueeze(0), w_int, padding=1)[0].reshape(OC, -1))
    recovered = full.reshape(saved['out'].shape) * w_delta * a_delta
    err_out = (recovered - saved['out']).abs().max().item()

    # ---------- report ----------
    p = '-Pcore_tb.'
    run = f'{p}n_itile={n_it} {p}n_otile={n_ot}'
    if (n_nij, n_onij) != (36, 16):
        run += f' {p}len_nij={n_nij} {p}len_onij={n_onij}'
    rep = [f'input        : {img_desc}, model prediction = class {pred}',
           f'layer        : features[{args.layer}]  {IC}->{OC}  feature map {H - 2}x{OW}',
           f'tiles        : n_itile={n_it} n_otile={n_ot}',
           f'act_delta    : {a_delta:.6f}  w_delta = {w_delta:.6f}',
           f'x_int range  : {int(x_int.min())}..{int(x_int.max())}',
           f'max |psum|   : {int(peak)} (limit {2 ** (PSUM_BW - 1) - 1})',
           f'recovered vs this layer output: max abs error = {err_out:.3e}']
    if nxt is not None:
        psum_recovered = F.relu(recovered)
        err_next = (psum_recovered - saved['next']).abs().max().item()
        rep.append(f'psum_recovered (ReLU) vs next conv pre-hook input: max abs error = {err_next:.3e}')
    if n_it == 1 and n_ot == 1:
        rep.append('testbench    : core_tb.v (no tiling) or core_tb_tile.v')
    rep.append(f'core_tb_tile : {run}')
    open(f'{args.out}/report.txt', 'w').write('\n'.join(rep) + '\n')
    print('\n'.join(rep))


if __name__ == '__main__':
    main()
