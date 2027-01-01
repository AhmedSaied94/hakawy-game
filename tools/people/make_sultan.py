"""Dresses a body as Sultan, who has the café across the street.

    python3 make_sultan.py <x6.person> <sultan.person>

Takes the man in the suit and gives him a belly, a velvet suit with a gold waistcoat, a fez, and
a moustache that took years. person_model.gd explains the format of the files.
"""
import gzip
import math
import pathlib
import struct
import sys

UNITS = 12000
HEAD = 24 + 45 * 4
SPINE, HEAD_BONE, BROW = 1, 2, 5
ARMS = {7, 8, 9, 10}

VELVET = (92, 22, 42)
TROUSERS = (38, 26, 32)
GOLD_CLOTH = (186, 138, 52)
GOLD = (222, 172, 70)
SHIRT = (240, 228, 204)
SILK = (166, 40, 34)
FELT = (150, 24, 28)
HAIR = (26, 18, 16)


def mixed(a, b, share):
    return a + (b - a) * share


class Body:
    """All corners of a body, as lists: [position, normal, colour, shine, bones, weights]."""

    def __init__(self, packed):
        raw = gzip.decompress(packed)
        self.light_count, light, count, fine, self.height = struct.unpack("<4If", raw[4:24])
        self.joints = raw[24:HEAD]
        self.corners = []
        for i in range(count):
            at = HEAD + i * 6
            self.corners.append([
                [v / UNITS for v in struct.unpack_from("<3h", raw, at)],
                [v / 127 for v in struct.unpack_from("<3b", raw, HEAD + count * 6 + i * 3)],
                list(raw[HEAD + count * 9 + i * 3:HEAD + count * 9 + i * 3 + 3]),
                raw[HEAD + count * 12 + i],
                list(raw[HEAD + count * 13 + i * 3:HEAD + count * 13 + i * 3 + 3]),
                list(raw[HEAD + count * 16 + i * 2:HEAD + count * 16 + i * 2 + 2]),
            ])
        start = HEAD + count * 18
        self.light = list(struct.unpack_from(f"<{light}H", raw, start))
        self.fine = list(struct.unpack_from(f"<{fine}H", raw, start + light * 2))
        self.extra, self.extra_triangles = [], []

    def add(self, points, triangles, bone, colour, shine):
        """A new piece that hangs on one bone. [points] are pairs of position and normal."""
        first = len(self.extra)
        for position, normal in points:
            self.extra.append([list(position), list(normal), list(colour), shine, [bone, 0, 0], [0, 0]])
        self.extra_triangles += [first + corner for corner in triangles]

    def packed(self):
        # The new pieces come first: the light body uses only the first corners.
        more = len(self.extra)
        corners = self.extra + self.corners
        light = self.extra_triangles + [i + more for i in self.light]
        fine = self.extra_triangles + [i + more for i in self.fine]
        assert len(corners) < 65536
        out = b"HKP1" + struct.pack("<4If", self.light_count + more, len(light), len(corners), len(fine), self.height) + self.joints
        out += b"".join(struct.pack("<3h", *(round(v * UNITS) for v in c[0])) for c in corners)
        out += b"".join(struct.pack("<3b", *(round(max(-1, min(1, v)) * 127) for v in c[1])) for c in corners)
        out += b"".join(bytes(round(max(0, min(255, v))) for v in c[2]) for c in corners)
        out += bytes(c[3] for c in corners)
        out += b"".join(bytes(c[4]) for c in corners) + b"".join(bytes(c[5]) for c in corners)
        out += struct.pack(f"<{len(light) + len(fine)}H", *light, *fine)
        return gzip.compress(out, 9, mtime=0)


def unit(v):
    size = math.sqrt(sum(x * x for x in v)) or 1
    return [x / size for x in v]


def cross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def woven(rows, sides):
    """Triangles between rings of corners, clockwise as Godot wants them."""
    out = []
    for row in range(rows - 1):
        for side in range(sides):
            a, b = row * (sides + 1) + side, row * (sides + 1) + side + 1
            c, d = a + sides + 1, b + sides + 1
            out += [a, c, b, b, c, d]
    return out


def tube(line, radii, sides=8):
    """A pipe whose thickness changes along the way."""
    smooth, thick = [], []
    for i in range(len(line) - 1):
        p = [line[max(i - 1, 0)], line[i], line[i + 1], line[min(i + 2, len(line) - 1)]]
        for step in range(4):
            t = step / 4
            smooth.append([0.5 * (2 * p[1][k] + (p[2][k] - p[0][k]) * t + (2 * p[0][k] - 5 * p[1][k] + 4 * p[2][k] - p[3][k]) * t * t
                                  + (3 * p[1][k] - p[0][k] - 3 * p[2][k] + p[3][k]) * t ** 3) for k in range(3)])
            thick.append(mixed(radii[i], radii[i + 1], t))
    smooth.append(list(line[-1]))
    thick.append(radii[-1])
    points, side_way = [], [0, 0, 1]
    for i, at in enumerate(smooth):
        along = unit([b - a for a, b in zip(smooth[max(i - 1, 0)], smooth[min(i + 1, len(smooth) - 1)])])
        up = unit(cross(along, side_way if abs(sum(a * b for a, b in zip(along, side_way))) < .95 else [0, 1, 0]))
        side_way = unit(cross(up, along))
        for side in range(sides + 1):
            angle = math.tau * side / sides
            out = [s * math.cos(angle) + u * math.sin(angle) for s, u in zip(side_way, up)]
            points.append(([a + o * thick[i] for a, o in zip(at, out)], out))
    return points, woven(len(smooth), sides)


def turned(profile, centre, lean=0.0, sides=20):
    """A profile of (radius, height) around the upright axis, leaning back by an angle."""
    points = []
    for i, (radius, up) in enumerate(profile):
        before, after = profile[max(i - 1, 0)], profile[min(i + 1, len(profile) - 1)]
        slope = unit([after[1] - before[1], before[0] - after[0], 0])
        for side in range(sides + 1):
            angle = -math.tau * side / sides
            place = [math.cos(angle) * radius, up, math.sin(angle) * radius]
            out = [math.cos(angle) * slope[0], slope[1], math.sin(angle) * slope[0]]
            points.append(tuple(
                [v[0] + c[0], v[1] * math.cos(lean) + v[2] * math.sin(lean) + c[1], v[2] * math.cos(lean) - v[1] * math.sin(lean) + c[2]]
                for v, c in ((place, centre), (out, (0, 0, 0)))))
    return points, woven(len(profile), sides)


def ball(centre, size, sides=10):
    profile = [(math.sin(math.pi * i / 6), -math.cos(math.pi * i / 6)) for i in range(7)]
    points, triangles = turned(profile, (0, 0, 0), sides=sides)
    return [([c + p * s for c, p, s in zip(centre, place, size)], unit([n / s for n, s in zip(out, size)])) for place, out in points], triangles


def mirrored(piece):
    points, triangles = piece
    flip = [([-p[0], p[1], p[2]], [-n[0], n[1], n[2]]) for p, n in points]
    return flip, [triangles[i + step] for i in range(0, len(triangles), 3) for step in (0, 2, 1)]


def bell(x, middle, width):
    return math.exp(-((x - middle) / width) ** 2)


def fatten(body):
    for place, normal, _, _, bones, weights in body.corners:
        if bones[0] in ARMS or place[1] > 1.45:
            continue
        # The sleeves grow out of the shoulders without a step.
        share = 1 - (weights[0] * (bones[1] in ARMS) + weights[1] * (bones[2] in ARMS)) / 255
        round_ = bell(place[1], 1.0, .2) * share
        place[2] += (max(place[2], 0) * .72 + min(place[2], 0) * .18) * round_
        place[0] *= 1 + .36 * round_
        normal[1] += round_ * (1.0 - place[1]) * -1.6 * (normal[2] > 0)
        normal[:] = unit(normal)


def paint(body):
    for corner in body.corners:
        (x, y, z), (red, green, blue) = corner[0], corner[2]
        light = (red + green + blue) / 3
        is_skin = red > green * 1.15 and red > blue * 1.3 and light > 70
        if red > blue * 1.5 and green > blue * 1.3 and .8 < y < 1.43 and abs(x) < .06 and z > .05:
            corner[2] = list(SHIRT)  # Where his old tie was.
            continue
        if y > 1.44 or is_skin:
            continue
        cloth, full = None, 92
        if blue > red * 1.1:
            cloth, full = (VELVET, 88) if y > .87 or corner[4][0] in ARMS else (TROUSERS, 62)
        elif y > .8:
            cloth, full = SHIRT, 215
        if cloth:
            shade = min(1.25, max(.45, light / full))
            corner[2] = [c * shade for c in cloth]
            corner[3] = 90 if cloth == VELVET else corner[3]


def tuck_hair(body):
    """Whatever would look out of the fez goes inside, and the old moustache into the new one."""
    for place, _, colour, _, bones, _ in body.corners:
        x, z = place[0], place[2] + .028
        size = math.hypot(x, z)
        if place[1] > 1.79 + z * .1 and size > .14:
            place[0], place[2] = x * .14 / size, z * .14 / size - .028
        place[1] = min(place[1], 1.88)
        if bones[0] in (HEAD_BONE, 6) and sum(colour) < 200 and abs(x) < .09 and 1.53 < place[1] < 1.62 and place[2] > .11:
            place[:] = [x * .7, mixed(1.586, place[1], .2), min(place[2], .15)]


def surface(body, x, y):
    """How far the chest and the belly come forward at a place."""
    guesses = []
    for place, normal, _, _, bones, _ in body.corners:
        across, up = x - place[0], y - place[1]
        if abs(across) < .045 and abs(up) < .045 and normal[2] > .35 and place[2] > .02 and bones[0] not in ARMS:
            guesses.append((place[2] - (normal[0] * across + normal[1] * up) / normal[2], 1 / (1e-5 + across ** 2 + up ** 2)))
    front = [(z, w) for z, w in guesses if z > max(guesses)[0] - .02]
    return sum(z * w for z, w in front) / sum(w for _, w in front)


def waistcoat(body, rows=18, columns=10):
    """A sheet of brocade that lies on the belly, wide at the chest and pointed at the end."""
    spots = []
    for row in range(rows + 1):
        y = .885 + .415 * row / rows
        half = min(.016 + (y - .885) * .42, .09)
        spots.append([(x, y, surface(body, x, y) + .011) for x in (half * (2 * c / columns - 1) for c in range(columns + 1))])
    for row in spots[1:-1]:
        above, below = spots[spots.index(row) + 1], spots[spots.index(row) - 1]
        row[:] = [(x, y, z * .5 + (above[c][2] + below[c][2]) * .25) for c, (x, y, z) in enumerate(row)]
    points, triangles = [], []
    for row, line in enumerate(spots):
        for column, place in enumerate(line):
            left, right = line[max(column - 1, 0)], line[min(column + 1, columns)]
            low, high = spots[max(row - 1, 0)][column], spots[min(row + 1, rows)][column]
            points.append((place, unit(cross([b - a for a, b in zip(left, right)], [b - a for a, b in zip(low, high)]))))
    for row in range(rows):
        for column in range(columns):
            a = row * (columns + 1) + column
            b, c, d = a + 1, a + columns + 1, a + columns + 2
            triangles += [a, c, b, b, c, d]
    first = len(body.extra)
    body.add(points, triangles, SPINE, GOLD_CLOTH, 110)
    for i, corner in enumerate(body.extra[first:]):
        edge = i % (columns + 1) in (0, columns)
        corner[2] = [v * (.55 if edge else 1.0 if (i // (columns + 1)) % 2 else .9) for v in GOLD_CLOTH]


def dress(body):
    felt = [(.176, 0), (.179, .012), (.172, .03), (.146, .21), (.138, .226), (.12, .232), (.001, .235)]
    body.add(*turned(felt, (0, 1.782, -.03), -.1), HEAD_BONE, FELT, 40)
    body.add(*ball((0, 2.016, -.055), (.014, .01, .014)), HEAD_BONE, HAIR, 60)
    body.add(*tube([(0, 2.02, -.055), (.07, 2.035, -.06), (.135, 2.0, -.065), (.162, 1.935, -.06)], [.006] * 4, 5), HEAD_BONE, HAIR, 60)
    body.add(*turned([(.001, .0), (.012, -.004), (.017, -.03), (.021, -.12), (.001, -.122)][::-1], (.162, 1.94, -.06), sides=10), HEAD_BONE, HAIR, 60)
    lip = [(0, 1.588, .158), (.035, 1.584, .168), (.085, 1.572, .158), (.13, 1.592, .135), (.15, 1.632, .12), (.138, 1.662, .12), (.116, 1.652, .126), (.122, 1.634, .128)]
    whiskers = tube(lip, [.021, .027, .022, .015, .011, .009, .007, .004], 8)
    brow = tube([(.022, 1.712, .148), (.05, 1.728, .146), (.09, 1.742, .125)], [.009, .012, .005], 6)
    bow = ball((.042, 1.392, .0), (.042, .026, .016))
    for piece, bone, colour, shine in ((whiskers, HEAD_BONE, HAIR, 120), (brow, BROW, HAIR, 40)):
        body.add(*piece, bone, colour, shine)
        body.add(*mirrored(piece), bone, colour, shine)
    waistcoat(body)
    neck = surface(body, 0, 1.392) + .012
    for piece in (bow, mirrored(bow), ball((0, 1.392, .004), (.016, .018, .017))):
        points = [([p[0], p[1], p[2] + neck], n) for p, n in piece[0]]
        body.add(points, piece[1], SPINE, SILK, 110)
    # The chain of a watch nobody has ever seen him look at.
    chain = [(x, y, surface(body, x, y) + .02) for x, y in ((-.1, 1.08), (-.06, 1.045), (0, 1.03), (.06, 1.045), (.1, 1.08))]
    body.add(*tube(chain, [.0065] * 5, 6), SPINE, GOLD, 220)
    body.add(*ball(chain[0], (.02, .02, .012)), SPINE, GOLD, 220)
    for y in (.96, 1.14, 1.22):
        body.add(*ball((0, y, surface(body, 0, y) + .014), (.011, .011, .008), 8), SPINE, GOLD, 220)


def main():
    source, target = map(pathlib.Path, sys.argv[1:])
    body = Body(source.read_bytes())
    fatten(body)
    paint(body)
    tuck_hair(body)
    dress(body)
    body.height = 1.02
    target.write_bytes(body.packed())
    print(f"{len(body.extra)} new corners, {target.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
