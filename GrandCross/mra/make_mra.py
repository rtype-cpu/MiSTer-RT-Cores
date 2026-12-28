#!/usr/bin/env python3
"""Writes the .mra files into releases/."""
import os

# set, title, zip, (U43 U45 U46 program, U10 text)
G = [
 ("gcpinbal", "Grand Cross (v1.02F)", "gcpinbal.zip|pwrflip.zip",
  ("2_excellent.u43", "d174bd7f"), ("3_excellent.u45", "0511ad56"), ("4_excellent.u46", "e0f3a1b4"), ("1_excellent.u10", "79321550")),
 ("pwrflip", "Power Flipper Pinball Shooting (v1.33)", "pwrflip.zip|gcpinbal.zip",
  ("p.f_1.33.u43", "d760c987"), ("p.f.u45", "6ad1a457"), ("p.f.u46", "e0f3a1b4"), ("p.f.u10", "50e34549")),
]
COINS = "1C/1C 5C/6C,2C/1C 3C/2C 4C/3C 6C/5C,4C/1C,3C/1C,2C/1C,1C/1C 2C/3C,1C/2C,1C/1C"
DIPS = [("Difficulty", "0,1", "Hardest,Hard,Easy,Normal"), ("Bonus Life", "2,3", "None,300k,500k,1000k"),
        ("Flip Screen", "4", "On,Off"), ("Unused SW2:6", "5", "On,Off"), ("Demo Sounds", "6", "Off,On"), ("Unused SW2:8", "7", "On,Off"),
        ("Coin A", "8,10", COINS), ("Coin B", "11,13", COINS), ("Lives", "14,15", "2,5,4,3")]

def mra(g):
    s, title, zips, u43, u45, u46, u10 = g
    p = lambda n, c, t="": '    <part name="%s" crc="%s"/>%s' % (n, c, t and "  <!-- %s -->" % t)
    o = ["<misterromdescription>", "  <name>%s</name>" % title, "  <setname>%s</setname>" % s, "  <rbf>GrandCross</rbf>",
         "  <mameversion>0277</mameversion>", "  <year>1994</year>", "  <manufacturer>Excellent System</manufacturer>",
         "  <category>Pinball</category>", "  <rotation>vertical (ccw)</rotation>", "  <region>World</region>", "  <players>2</players>",
         "  <resolution>15kHz</resolution>",
         '  <buttons names="Flipper 1 Left,Flipper 1 Right,Flipper 2 Left,Flipper 2 Right,Item Left,Item Right,Tilt Left,Tilt Right,Start 1,Start 2,Coin 1,Service,Pause,Coin 2" default="L,R,X,A,Y,B,-,-,Start,-,Select,-,-,-"/>',
         '  <switches default="FF,FF" base="0">']
    o += ['    <dip name="%s" bits="%s" ids="%s"/>' % d for d in DIPS]
    o += ["  </switches>", '  <rom index="0" zip="%s" md5="none">' % zips,
          p(*u43, "68000 program, 2 MB"), '    <part repeat="0x80000">00</part>  <!-- empty socket U44 -->', p(*u45), p(*u46),
          p("u1", "afa459bb", "background tiles, 2 MB"), p("u6", "c3f024e5"), p("u13", "62f3952f", "sprites, 2 MB"),
          p("u56", "092b2c0f", "ES-8712 samples, 2 MB"), p("u55", "b3063351", "M6295 samples, 512 KB"), p(*u10, "text tiles, 128 KB"),
          "  </rom>", '  <nvram index="4" size="128"/>', "</misterromdescription>", ""]
    return "\n".join(o)

if __name__ == "__main__":
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "releases")
    os.makedirs(out, exist_ok=True)
    for g in G:
        with open(os.path.join(out, g[1] + ".mra"), "w", newline="\n") as f:
            f.write(mra(g))
