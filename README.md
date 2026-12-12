# ECE 284 Final Project

| Folder | Content |
|---|---|
| `Part1_Vanilla/software` | VGG16 quantization-aware training |
| `Part1_Vanilla/hardware` | RTL core, testbench and test vectors |
| `Part2_Diff_Processing` | Differential video-frame processing |
| `Part3_Alphas/alpha1` | Data gating in the MAC tile (hardware = variant 1b, as in the PPA table; hardware_team = first version) |
| `Part3_Alphas/alpha2` | Pipelined MAC tile |
| `Part3_Alphas/alpha3` | Reset-free kernel switching (1-cycle weight_reload instead of reset) |
| `Part3_Alphas/alpha4` | Block-RAM FIFOs (L0 / OFIFO in M9K) |
| `Part3_Alphas/alpha5` | OFIFO read/write overlap (testbench only) |
| `Part3_Alphas/alpha6` | Cosine-annealing learning-rate schedule |
| `Part3_Alphas/alpha7` | Tiling for large layers |
| `Part4_docs` | Report, poster, progress report, figures, FPGA report |

Every `hardware` folder runs on its own:

```
cd <part>/hardware/sim
iveri filelist
irun
```
