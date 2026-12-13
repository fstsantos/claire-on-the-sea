#!/usr/bin/env python3
"""Gera a fonte "Clarileitura" (.ttf), a letra fácil de ler do jogo.

É a alternativa à Clarigrafia (a caligrafia, que continua sendo a padrão), para
quem ainda está aprendendo a ler: liga-se no console com /fonte leitura.

Parte da Andika, da SIL International (tools/fonte/andika/), uma fonte feita
para leitores iniciantes: letras simples que não se confundem (a e g de um
andar só, l com rabinho, I sem pé, 1 com bandeira). A licença dela (SIL Open
Font License 1.1) deixa modificar e distribuir, desde que a versão modificada
troque de nome e leve a mesma licença. O que muda aqui:

- só ficam os caracteres latinos e a pontuação (o arquivo cai de 650 kB para
  uns 45 kB);
- os desenhos encolhem ESCALA vezes, para que o mesmo tamanho em pixels sirva
  para as duas fontes: os tamanhos do jogo foram acertados para a Clarigrafia,
  que tem as minúsculas baixinhas, e com a Andika do tamanho original as
  tábuas do menu e o HUD ficariam apertados;
- o nome vira "Clarileitura" (o OFL não deixa versão modificada usar o nome
  "Andika").

Fora do Godot; precisa de fonttools (o mesmo venv do make_font.py serve):
    /tmp/fontenv/bin/python tools/make_font_leitura.py
Grava ui/fonts/Clarileitura.ttf, ui/fonts/Clarileitura-OFL.txt e
tools/fonte/previa_leitura.png (esta só se houver pillow).
"""
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.ttLib.scaleUpem import scale_upem

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "tools/fonte/andika/Andika-Regular.ttf"
SOURCE_OFL = ROOT / "tools/fonte/andika/OFL.txt"
OUT = ROOT / "ui/fonts/Clarileitura.ttf"
OUT_OFL = ROOT / "ui/fonts/Clarileitura-OFL.txt"
PREVIEW = ROOT / "tools/fonte/previa_leitura.png"

FAMILY = "Clarileitura"
## A Andika tem as minúsculas 20% mais altas e as palavras quase 40% mais largas
## que a Clarigrafia no mesmo tamanho. Com 0,88 as minúsculas ficam um tico maiores
## que as da Clarigrafia (mais fáceis de ler) e as palavras cabem nos lugares.
ESCALA = 0.88

## Latim básico, Latim-1 (acentos do português), Latim estendido A, e a pontuação
## tipográfica (travessão, aspas curvas, reticências, marcador, €).
UNICODES = (
	list(range(0x20, 0x7F))
	+ list(range(0xA0, 0x180))
	+ list(range(0x2010, 0x2027))
	+ [0x2030, 0x2032, 0x2033, 0x2039, 0x203A, 0x20AC, 0x2122, 0x2190, 0x2191, 0x2192, 0x2193]
)

COPYRIGHT = (
	'Copyright (c) 2004-2022 SIL International (http://www.sil.org/), '
	'with Reserved Font Names "Andika" and "SIL". '
	'Clarileitura: modified version of Andika for the game Claire on the Sea (2026): '
	'character subset and scaled outlines.'
)


def build() -> TTFont:
	font = TTFont(SOURCE)
	opts = subset.Options()
	opts.layout_features = ["ccmp", "locl", "mark", "mkmk", "kern", "liga"]
	opts.hinting = False  # o Godot faz a própria suavização; as instruções da
	                      # Andika não valeriam mais depois da escala
	opts.name_IDs = [0, 1, 2, 3, 4, 5, 6, 9, 13, 14]
	opts.drop_tables += ["Silt"]
	opts.notdef_outline = True
	sub = subset.Subsetter(opts)
	sub.populate(unicodes=UNICODES)
	sub.subset(font)

	# encolhe tudo (contornos, avanços, kerning, métricas) mantendo o tamanho do em
	upem = font["head"].unitsPerEm
	scale_upem(font, round(upem * ESCALA))
	font["head"].unitsPerEm = upem

	ofl = SOURCE_OFL.read_text(encoding="utf-8").replace("\r\n", "\n")
	license_text = ofl.split("-----------------------------------------------------------", 1)[1]
	name = font["name"]
	version = name.getDebugName(5) or "Version 6.101"
	names = {
		0: COPYRIGHT,
		1: FAMILY,
		2: "Regular",
		3: f"Claire on the Sea: {FAMILY} Regular: 2026",
		4: FAMILY,
		5: f"{version}; {FAMILY} 1.0",
		6: f"{FAMILY}-Regular",
		13: "This Font Software is licensed under the SIL Open Font License, Version 1.1."
			+ "\n-----------------------------------------------------------" + license_text,
		14: "https://openfontlicense.org",
	}
	for rec in list(name.names):
		if rec.nameID in names:
			name.removeNames(nameID=rec.nameID)
	for nid, text in names.items():
		name.setName(text, nid, 3, 1, 0x409)
		name.setName(text, nid, 1, 0, 0)
	font["OS/2"].fsType = 0  # instalável
	return font, ofl


def write_license(ofl: str) -> None:
	head, rest = ofl.split("This Font Software is licensed", 1)
	OUT_OFL.write_text(
		head.rstrip()
		+ "\n\nClarileitura (c) 2026 Claire on the Sea: modified version of Andika\n"
		+ "(character subset and scaled outlines), made by tools/make_font_leitura.py.\n"
		+ "Andika is a trademark of SIL International.\n\n"
		+ "This Font Software is licensed" + rest,
		encoding="utf-8",
	)


def preview() -> None:
	try:
		from PIL import Image, ImageDraw, ImageFont
	except ImportError:
		return
	clari = ROOT / "ui/fonts/Clarigrafia.ttf"
	lines = [
		"Claire on the Sea",
		"Continuar   Opções   Sobre   Sair",
		"Conchas: 12/20   Hora: 06:30",
		"A Claire está numa ilha no meio do mar.",
		"Ação, coração, pássaro, você, à beira-mar!",
		"ABCDEFGHIJKLMNOPQRSTUVWXYZ",
		"abcdefghijklmnopqrstuvwxyz 0123456789",
		"Il1 O0 rn m b d p q ç ã õ é ê í ó ú",
	]
	img = Image.new("RGB", (1500, 2 * (len(lines) * 52 + 70)), (240, 226, 192))
	d = ImageDraw.Draw(img)
	y = 20
	for path, label in ((clari, "Clarigrafia (padrão)"), (OUT, "Clarileitura (/fonte leitura)")):
		f = ImageFont.truetype(str(path), 40)
		d.text((20, y), label, font=ImageFont.truetype(str(OUT), 24), fill=(120, 70, 30))
		y += 40
		for ln in lines:
			d.text((40, y), ln, font=f, fill=(15, 11, 9))
			y += 52
		y += 30
	img.save(PREVIEW)


def main() -> None:
	font, ofl = build()
	OUT.parent.mkdir(parents=True, exist_ok=True)
	font.save(OUT)
	write_license(ofl)
	preview()
	print(f"{OUT.relative_to(ROOT)}: {OUT.stat().st_size // 1024} kB, "
		  f"{len(font.getGlyphOrder())} glifos, escala {ESCALA}")


if __name__ == "__main__":
	main()
