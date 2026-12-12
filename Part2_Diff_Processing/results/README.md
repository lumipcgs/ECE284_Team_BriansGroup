# Part 2 - Differential video-frame processing: results

## Idea
4 consecutive frames X0..X3 go through the same conv layer (features[27], weights W).
- **Conventional:** each 8-bit frame is split into a high and a low 4-bit nibble, giving 2 passes per frame, and the weights are reloaded for every frame. Per kernel position: 8 passes, 4 weight loads.
- **Differential:** Y0 = 16·(W×X0,hi) + W×X0,lo, then Yi = Y0 + W×(Xi − X0). The difference ΔX fits in 4-bit signed, so it needs only 1 pass, and W stays in the PEs for all frames. Per kernel position: 5 passes, 1 weight load.
- Hardware support:
  - a MAC mode bit selects unsigned nibbles or signed ΔX
  - the SFU does the ×16 shift-add and adds Y0
  - a Y SRAM holds Y0
  - ΔX is computed by the testbench (3 × 2,048 subtractions), so it costs no extra RTL

## Results (iverilog, 9 kernel positions, 1,024 output pixels)
| Metric | Conventional | Differential | Change |
|---|---|---|---|
| Array passes | 72 | 45 | -37.5% |
| Weight loads | 36 | 9 | -75% |
| Array cycles (weight load + passes) | 82,944 | 51,057 | -38.4% |
| Total cycles (incl. activation load and SFU) | 113,192 | 74,186 | -34.5% |
| Output pixels matched | 1024 / 1024 | 1024 / 1024 | exact |
| ΔX saturated (4-bit) | - | 0.00% (range -7..7) | |
| Max error / MSE vs W×Xi | - | 0 / 0 | |

max |Y| = 14,412 (needs 15 bits signed, fits in the 32-bit SFU accumulator).

## Files
- Part2_results.pdf / .png: results table (same as Pictures for the report/Alpha/Part2_results.png)
- RUN_COMMANDS.txt: how to regenerate the data and run both methods (source: ../part2)
- logs/diff_result.log, logs/conv_result.log: simulation outputs
- logs/gen_diff_analysis.txt: ΔX saturation, error, MSE and max |Y|
- waveforms/*_full.png, *_kij0.png: GTKWave screenshots of the whole run and of kernel position 0
- waveforms/*_small.vcd.gz + sig.gtkw: trimmed VCDs (only the signals in sig.gtkw; the full VCDs are 1.0 / 1.7 GB). Unzip, then `gtkwave -a sig.gtkw differential_small.vcd`
