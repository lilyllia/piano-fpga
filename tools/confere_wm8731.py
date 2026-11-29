#!/usr/bin/env python3
"""decodifica as palavras de configuracao do WM8731 que estao no arquivo src/i2c_config.v.

uso (na raiz do projeto):  python3 tools/confere_wm8731.py [src/i2c_config.v]

cada palavra tem 16 bits: B15..B9 = endereco do registrador, B8..B0 = dados.
o script so ORGANIZA os bits em campos (nomes da table 30 do datasheet,
WM8731); qm confere o significado de cada valor e a gente,
lendo a tabela e comparando com a saida do terminal. os rotulos "esperado" abaixo sao so uma cola pra a gente comparar.
"""
import re, sys

CAMPOS = {
    15: ("RESET", [("RESET", 8, 0)]),
    6:  ("Power Down", [("POWEROFF", 7, 7), ("CLKOUTPD", 6, 6), ("OSCPD", 5, 5),
                        ("OUTPD", 4, 4), ("DACPD", 3, 3), ("ADCPD", 2, 2),
                        ("MICPD", 1, 1), ("LINEINPD", 0, 0)]),
    4:  ("Analogue Audio Path", [("SIDEATT", 7, 6), ("SIDETONE", 5, 5), ("DACSEL", 4, 4),
                                 ("BYPASS", 3, 3), ("INSEL", 2, 2), ("MUTEMIC", 1, 1),
                                 ("MICBOOST", 0, 0)]),
    5:  ("Digital Audio Path", [("HPOR", 4, 4), ("DACMU", 3, 3),
                                ("DEEMP", 2, 1), ("ADCHPD", 0, 0)]),
    7:  ("Digital Audio Interface Format", [("BCLKINV", 7, 7), ("MS", 6, 6), ("LRSWAP", 5, 5),
                                            ("LRP", 4, 4), ("IWL", 3, 2), ("FORMAT", 1, 0)]),
    8:  ("Sampling Control", [("CLKODIV2", 7, 7), ("CLKIDIV2", 6, 6), ("SR", 5, 2),
                              ("BOSR", 1, 1), ("USB/NORMAL", 0, 0)]),
    2:  ("Left Headphone Out", [("LRHPBOTH", 8, 8), ("LZCEN", 7, 7), ("LHPVOL", 6, 0)]),
    3:  ("Right Headphone Out", [("RLHPBOTH", 8, 8), ("RZCEN", 7, 7), ("RHPVOL", 6, 0)]),
    9:  ("Active Control", [("ACTIVE", 0, 0)]),
}

def le_arquivo(caminho):
    src = open(caminho, encoding="utf-8").read()
    hp = int(re.search(r"HP_VOL\s*=\s*7'h([0-9A-Fa-f]+)", src).group(1), 16)
    palavras = []
    for m in re.finditer(r"word\s*=\s*(.*?);", src):
        expr = m.group(1)
        h = re.fullmatch(r"16'h([0-9A-Fa-f]{4})", expr.strip())
        c = re.fullmatch(r"\{7'h([0-9A-Fa-f]+),\s*1'b(\d),\s*1'b(\d),\s*HP_VOL\}", expr.strip())
        if h:
            palavras.append(int(h.group(1), 16))
        elif c:
            palavras.append((int(c.group(1), 16) << 9) | (int(c.group(2)) << 8)
                            | (int(c.group(3)) << 7) | hp)
    return palavras[:9], hp

def main():
    caminho = sys.argv[1] if len(sys.argv) > 1 else "src/i2c_config.v"
    palavras, hp = le_arquivo(caminho)
    for i, w in enumerate(palavras, 1):
        reg, dados = w >> 9, w & 0x1FF
        nome, campos = CAMPOS[reg]
        print(f"\n{i}) palavra 0x{w:04X} = {w:016b}")
        print(f"   endereco B15:B9 = {reg:07b} -> R{reg} ({nome}); 1o byte = 0x{w>>8:02X}"
              f"  (a Tabela 29 escreve esse byte entre parenteses)")
        print(f"   dados    B8:B0  = {dados:09b}")
        for cn, hi, lo in campos:
            v = (dados >> lo) & ((1 << (hi - lo + 1)) - 1)
            extra = ""
            if cn in ("LHPVOL", "RHPVOL"):
                extra = f"  -> {v - 0x79:+d} dB em relacao a 0x79" if v >= 0x30 else "  -> MUDO"
            print(f"   bit{'s' if hi != lo else ' '} {hi}:{lo}  {cn:<10} = {v:0{hi-lo+1}b}{extra}")
    print("\nTaxa de amostragem se MCLK = 12,5 MHz e SR=0000, BOSR=0:"
          f" {12_500_000/256:.3f} Hz")

if __name__ == "__main__":
    main()