#!/usr/bin/env python3
"""Writes the .mra files into releases/."""
import os
from xml.sax.saxutils import escape

COMMON = {  # sample ROMs shared by the first Rock'n Tread sets
    "rockn": """c354f753 5b42999e 8306f302 3fda842c 86d4f289 f8dbf47d 525aff97 5bd8bb95 304c1643 78c22c56
                d5e8d8a5 569ef4dd aae8d59c 9ec1459b b26f9a81""",
    "rockn2": """4e9611a3 ec600f13 8306f302 3fda842c 86d4f289 f8dbf47d 06f7bd63 22f042f6 dd294d8e 8fedee6e
                 01292f11 20dc76ba 11fff0bc 2367dd18 75ced8c0 aeaca380 21d50e32 de785a2a 18cabb1e 33c89e53
                 89c1b088 13db74bd""",
    "rockn3": """e2f69042 b328b18f f46438e3 b979e887 0bb2c212 3116e437 26b37ef6 1dd3f4e3 a1b03d67 35107aac
                 059ec592 84d4badb 4527a9b7 bfa4b7ce a2ccd2ce 95baf678 5883c84b f92098ce dbb2c228 9efdae1c
                 5f301b83""",
    "rockn4": """918ea8eb c548e51e ffda0253 1f813af5 035c4ff3 0f01f7b0 31574b1c 388e2c91 6e7e3f23 39fa512f""",
}
IC3 = [28, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 17, 19, 20, 21, 22]
MB = 0x100000

def sounds(key):
    crc = COMMON[key].split()
    if key == "rockn3":
        return [("mr99029-%02d.ic%d" % (i + 1, IC3[i]), c) for i, c in enumerate(crc)]
    return [("sound%02d" % i, c) for i, c in enumerate(crc)]

def names(n, ext):
    return {k: "rock_n_%d_vj-98344_%s%s" % (n, k, ext) for k in ("1", "4", "8", "9", "13", "6", "10")}

# set, zip, title, year, maker, first map, protection number, names, crcs, rot size, fg size, sounds
G = [
 ("rockn", "rockn.zip", "Rock'n Tread (Japan)", 1999, "Jaleco", 1, 1, names(1, ".bin"),
  dict(zip(("1", "4", "8", "9", "13", "6", "10"), "4cf79e58 caa33f79 fa3f6f9c 3d12a688 261b99a0 5551717f 918663a8".split())), MB, MB // 2, "rockn"),
 ("rockna", "rockna.zip|rockn.zip", "Rock'n Tread (Japan, alternate)", 1999, "Jaleco", 1, 1,
  dict(names(1, ".bin"), **{"1": "rock_n_1_vj-98344_1", "4": "rock_n_1_vj-98344_4"}),
  dict(zip(("1", "4", "8", "9", "13", "6", "10"), "6078fa48 c8310bd0 fa3f6f9c 3d12a688 261b99a0 5551717f 918663a8".split())), MB, MB // 2, "rockn"),
 ("rockn2", "rockn2.zip", "Rock'n Tread 2 (Japan)", 1999, "Jaleco", 0, 2, names(2, "_v1.0"),
  dict(zip(("1", "4", "8", "9", "13", "6", "10"), "854b5a45 4665bbd2 673ce2c2 9d3968cf e35c55b3 241d7449 ae74d5b3".split())), 2 * MB, MB // 2, "rockn2"),
 ("rockn3", "rockn3.zip", "Rock'n 3 (Japan)", 1999, "Jaleco", 0, 4, names(3, "_v1.0"),
  dict(zip(("1", "4", "8", "9", "13", "6", "10"), "abc6ab4a 3ecba46e 468bf696 8a61fc18 e01bf471 4e146de5 8100039e".split())), 2 * MB, MB // 2, "rockn3"),
 ("rockn4", "rockn4.zip", "Rock'n 4 (Japan, prototype)", 2000, "Jaleco - PCCWJ", 0, 4, names(4, ".bin"),
  dict(zip(("1", "4", "8", "9", "13", "6", "10"), "c666caea cc94e557 5eeae537 3fedddc9 ead41e79 eb16fc67 37d50259".split())), 2 * MB, MB, "rockn4"),
]

def mra(g):
    s, z, title, year, maker, first, prot, nm, crc, rots, fgs, snd = g
    p = lambda k, extra="": '<part name="%s" crc="%s"%s/>' % (nm[k], crc[k], extra)
    snds = sounds(snd)
    o = ["<misterromdescription>",
         "  <name>%s</name>" % escape(title), "  <setname>%s</setname>" % s, "  <rbf>RocknTread</rbf>",
         "  <mameversion>0289</mameversion>", "  <year>%d</year>" % year, "  <manufacturer>%s</manufacturer>" % maker,
         "  <category>Music</category>", "  <rotation>vertical (ccw)</rotation>", "  <region>Japan</region>",
         "  <players>1</players>", "  <resolution>15kHz</resolution>",
         '  <buttons names="Button 1,Button 2,Start,Coin,Service,Test,Pause,Coin 2" default="A,B,Start,Select,X,Y,L,-"/>',
         '  <switches default="FF,FF" base="0">']
    for i in range(16):
        o.append('    <dip name="Switch %d-%d" bits="%d" ids="On,Off"/>' % (i // 8 + 1, i % 8 + 1, i))
    o += ["  </switches>",
          '  <rom index="1"><part>%02X %02X</part></rom>' % (first | prot << 4, len(snds)),
          "  <!-- samples, straight to DDR3 -->",
          '  <rom index="2" zip="%s" md5="none" address="0x30000000">' % z]
    o += ['    <part name="%s" crc="%s"/>' % x for x in snds]
    o += ["  </rom>", '  <rom index="0" zip="%s" md5="none">' % z, "    <!-- program, 1 MB -->",
          '    <interleave output="16">', "      " + p("4", ' map="01"'), "      " + p("1", ' map="10"'), "    </interleave>",
          "    <!-- text tiles, 1 MB -->"] + ["    " + p("10")] * (MB // fgs) + ["    <!-- background tiles, 2 MB -->", "    " + p("13"),
          "    <!-- rotation layer tiles, 2 MB -->"] + ["    " + p("6")] * (2 * MB // rots) + ["    <!-- sprites, 4 MB -->",
          '    <interleave output="32">', "      " + p("9", ' map="0021"'), "      " + p("8", ' map="2100"'), "    </interleave>", "  </rom>",
          '  <nvram index="4" size="16384"/>', "</misterromdescription>", ""]
    return "\n".join(o)

if __name__ == "__main__":
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "releases")
    os.makedirs(out, exist_ok=True)
    for g in G:
        with open(os.path.join(out, g[2] + ".mra"), "w", newline="\n") as f:
            f.write(mra(g))
