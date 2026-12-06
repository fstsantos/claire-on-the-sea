#!/usr/bin/env python3
"""Corrige o ícone da barra de tarefas no .exe exportado pelo Godot 4.7.2.

Ao trocar o ícone (export com application/modify_resources), o Godot regrava o
grupo de ícones do .exe com nome vazio. O Explorer mostra o ícone mesmo assim,
mas o jogo registra a janela com LoadIcon(..., "GODOT_ICON"), não acha nada e
fica com o ícone genérico do Windows — que é o que a barra de tarefas exibe.

Este script grava o nome "GODOT_ICON" na sobra no fim da seção .rsrc (sem mudar
o tamanho do arquivo nem a posição de nada) e aponta o grupo de ícones para ele.

Uso, depois de exportar:  python3 tools/fix_exe_icon.py build/ClaireOnTheSea.exe
"""
import struct
import sys

NAME = "GODOT_ICON"
RT_GROUP_ICON = 14


def main(path: str) -> None:
    d = bytearray(open(path, "rb").read())
    pe = struct.unpack_from("<I", d, 0x3C)[0]
    nsec = struct.unpack_from("<H", d, pe + 6)[0]
    optsz = struct.unpack_from("<H", d, pe + 20)[0]
    opt = pe + 24
    if struct.unpack_from("<H", d, opt)[0] != 0x20B:
        sys.exit("esperava um .exe de 64 bits")
    res_dir = opt + 112 + 2 * 8  # data directory 2 = recursos
    res_rva, res_size = struct.unpack_from("<II", d, res_dir)

    sec = None
    for i in range(nsec):
        s = opt + optsz + i * 40
        vsize, va, rawsz, rawptr = struct.unpack_from("<IIII", d, s + 8)
        if va == res_rva:
            sec = (s, vsize, va, rawsz, rawptr)
    if sec is None:
        sys.exit("seção de recursos não encontrada")
    s, vsize, va, rawsz, rawptr = sec
    base = rawptr

    def entries(dir_off):
        nn, ni = struct.unpack_from("<HH", d, dir_off + 12)
        for i in range(nn + ni):
            e = dir_off + 16 + i * 8
            yield e, *struct.unpack_from("<II", d, e)

    group_dir = None
    for _, name, child in entries(base):
        if name == RT_GROUP_ICON and child & 0x80000000:
            group_dir = base + (child & 0x7FFFFFFF)
    if group_dir is None:
        sys.exit("o .exe não tem grupo de ícones")

    for e, name, _ in entries(group_dir):
        if name & 0x80000000:
            p = base + (name & 0x7FFFFFFF)
            n = struct.unpack_from("<H", d, p)[0]
            current = d[p + 2:p + 2 + 2 * n].decode("utf-16le")
            if current == NAME:
                print("já estava certo:", NAME)
                return
        else:
            current = f"#{name}"
        # grava o nome novo na sobra depois do fim usado da seção
        new_off = (vsize + 3) & ~3
        blob = struct.pack("<H", len(NAME)) + NAME.encode("utf-16le")
        if new_off + len(blob) > rawsz:
            sys.exit("sem espaço livre na seção .rsrc")
        d[base + new_off:base + new_off + len(blob)] = blob
        struct.pack_into("<I", d, e, 0x80000000 | new_off)
        new_size = new_off + len(blob)
        struct.pack_into("<I", d, s + 8, new_size)  # VirtualSize da seção
        struct.pack_into("<I", d, res_dir + 4, max(res_size, new_size))
        open(path, "wb").write(d)
        print(f"grupo de ícones renomeado de {current!r} para {NAME!r}")
        return


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "build/ClaireOnTheSea.exe")
