"""Dresses the musicians of the big nights.

    python3 make_band.py <folder with nub, nub2, miz, drum and shaby .person> <output folder>

The same men live in other towns, in clothes of their own. Here their trimmings get other
colours. make_sultan.py reads and writes the files.
"""
import colorsys
import pathlib
import sys

from make_sultan import Body

# Name here: (name there, [(hue from, hue to, new hue, times saturation, times brightness), ...]).
# Hues are in degrees. White cloth and skin have little colour of their own and stay.
CLOTHES = {
    "duff": ("nub", [(150, 200, 348, 1.0, 0.9)]),
    "duff_2": ("nub2", [(5, 20, 42, 0.95, 1.0)]),
    "mizmar": ("miz", [(120, 175, 28, 0.55, 0.72)]),
    "tabla": ("drum", [(345, 365, 205, 0.7, 0.9)]),
    "singer": ("shaby", [(280, 310, 352, 0.85, 0.72)]),
}
# Skin is orange too. Only what is more colourful than any skin gets a new colour.
LEAST_SATURATION = 0.72


def dyed(colour, rules):
    hue, saturation, value = colorsys.rgb_to_hsv(*(c / 255 for c in colour))
    degrees = hue * 360
    for low, high, new, more, light in rules:
        is_cloth = saturation > LEAST_SATURATION or not 0 <= degrees <= 45
        if is_cloth and saturation > 0.12 and (low <= degrees <= high or low <= degrees + 360 <= high):
            return [c * 255 for c in colorsys.hsv_to_rgb(new / 360, saturation * more, value * light)]
    return colour


def main():
    there, here = map(pathlib.Path, sys.argv[1:])
    for name, (source, rules) in CLOTHES.items():
        body = Body((there / f"{source}.person").read_bytes())
        for corner in body.corners:
            corner[2] = dyed(corner[2], rules)
        (here / f"{name}.person").write_bytes(body.packed())
        print(name, "from", source)


if __name__ == "__main__":
    main()
