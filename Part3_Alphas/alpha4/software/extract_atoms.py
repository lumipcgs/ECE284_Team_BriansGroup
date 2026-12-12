# Builds mini_atoms.v from Intel's cycloneiv_atoms.v with only the cells the Alpha 4 netlist uses
# (iverilog cannot parse the PLL models in the full library).
# usage: python3 extract_atoms.py <quartus>/eda/sim_lib/cycloneiv_atoms.v mini_atoms.v
import re, sys
src = open(sys.argv[1]).read()
mods = {m.group(1): m.group(0) for m in re.finditer(r'(?ms)^module\s+(\w+)\b.*?^endmodule', src)}
need = {'cycloneiv_clkctrl', 'cycloneiv_io_ibuf', 'cycloneiv_io_obuf', 'cycloneiv_lcell_comb', 'cycloneiv_ram_block'}
todo = list(need)
while todo:
    body = mods[todo.pop()]
    for o in mods:
        if o not in need and re.search(r'\b' + o + r'\b\s*(#|\w)', body):
            need.add(o); todo.append(o)
open(sys.argv[2], 'w').write("`timescale 1 ps/1 ps\n`define PRIME 1\n`define SEC   0\n" + "\n\n".join(mods[n] for n in sorted(need)))
