import { writeFileSync } from 'node:fs'
import { crc32, deflateSync } from 'node:zlib'

const size = 1024
const { abs, cos, exp, floor, max, min, PI, sin } = Math
let seed = 810
function random() {
    seed = (1664525 * seed + 1013904223) >>> 0
    return seed / 4294967296
}

const grain = Float32Array.from({ length: size ** 2 }, () => random() - random())

function noise(x, y, period, height = period) {
    const u = x / period
    const v = y / height
    const a = floor(u)
    const b = floor(v)
    const left = a & (size / period - 1)
    const right = (a + 1) & (size / period - 1)
    const top = (b & (size / height - 1)) * size
    const bottom = ((b + 1) & (size / height - 1)) * size
    const dx = (u - a) ** 2 * (3 - 2 * (u - a))
    const dy = (v - b) ** 2 * (3 - 2 * (v - b))
    return (grain[left + top] * (1 - dx) + grain[right + top] * dx) * (1 - dy)
        + (grain[left + bottom] * (1 - dx) + grain[right + bottom] * dx) * dy
}

function strokes(count, length, strength) {
    const field = new Float32Array(size ** 2)
    for (let i = 0; i < count; i++) {
        const x = random() * size
        const y = random() * size
        const angle = random() * PI
        const value = (random() - 0.57) * strength
        const steps = 2 + length * random() ** 3
        const bend = random() - 0.5
        for (let j = 0; j < steps; j++) {
            const curve = sin(PI * j / steps) * bend
            const u = x + cos(angle) * j
            const v = y + sin(angle) * j + curve
            for (let a = floor(u); a <= floor(u) + 1; a++) {
                for (let b = floor(v); b <= floor(v) + 1; b++) {
                    field[(a & (size - 1)) + (b & (size - 1)) * size] += value * (1 - abs(a - u)) * (1 - abs(b - v))
                }
            }
        }
    }
    return field
}

function line(distance, radius) {
    return min(1, max(0, radius + 0.5 - abs(distance)))
}

function ridge(distance, radius) {
    return exp(-((distance / radius) ** 2))
}

function repeat(x, period) {
    return x - period * Math.round(x / period)
}

function cardboard(x, y, fiber, variant) {
    const fuzz = noise(x, y, 1)
    const mottling = noise(x, y, 16)
    const pulp = noise(x, y, 4) * 11 + noise(x, y, 2, 8) * 7 + mottling * 9 + fuzz * 16 + fiber
    const warp = noise(x, y, 64, 256) * 3 + noise(x, y, 8, 128) * 1.7
    const phase = (x + warp) * PI / 16
    const fluting = (cos(phase) - 0.32 * sin(phase * 2)) * (6 + 3 * noise(x, y, 32, 128))
    const seam = abs(repeat(x, size)) + noise(x, y, 2, 16)
    const score = y - 827 + noise(x, y, 128, 256) * 6 + mottling * 2
    const crease = -25 * ridge(score, 3) + 15 * ridge(score - 5, 4)
        - 14 * ridge(score + 6, 9) + 7 * ridge(score + 14, 12)
    const shade = 10 - y * 0.017
    const edge = -46 * ridge(seam, 3) + 16 * ridge(seam - 6, 3) - 12 * ridge(seam, 21)
    const torn = 23 + 9 * noise(x, 0, 128) + 4 * noise(x, 0, 8) + 4 * fuzz
        + 57 * ridge(x - 192, 76) + 38 * ridge(x - 266, 28) + 23 * ridge(x - 105, 52)
    const depth = y - torn
    let relief = fluting * (variant === 0 ? 1.8 : 0.8) + crease + edge + noise(x, y, 128) * 10
    if (depth < 0) {
        relief = -44 + 47 * cos(phase) + 21 * cos(phase * 2) - 35 * exp(depth / 5)
    } else {
        relief += 42 * ridge(depth, 4) + 14 * ridge(depth, 13)
    }

    const screen = repeat(x + (floor(y / 8) % 2) * 4, 8) ** 2 + repeat(y, 8) ** 2
    const ink = line(screen, 6 + 5 * mottling) * line(y, 169)
        + line(y - 181, 2) + line(y - 190, 0.8)
    const band = line(y - 650, 68) * line(repeat(x + y * 0.45, 72), 18)
    const print = variant === 2 && depth > 20 ? (ink * 1.65 + band) * (51 + 15 * fuzz + 9 * mottling) : 0

    const across = x - 736 + y * 0.075 + noise(x, y, 32, 64)
    const serration = abs(repeat(x, 8)) * 1.4
    const end = 677 + across * 0.096 + serration + noise(x, y, 8) * 3
    const tape = variant === 1 ? min(103 - abs(across), end - y) : -100
    const streak = noise(across, y, 2, 128) * 14 + noise(across, y, 8, 256) * 11
    const glint = 28 * ridge(tape - 2, 1.7) + 23 * ridge(y - 211 - across * 0.53, 18)
    const lift = tape >= 0 ? 1 : 0
    const light = shade + (relief + pulp - print) * (1 - 0.51 * lift)
        + lift * (glint + streak) - 34 * ridge(tape + 2, 2) - 13 * ridge(tape + 5, 6)
    return [212 + light + 16 * lift, 166 + light + 37 * lift, 111 + light * 0.88 + 46 * lift]
}

function cheese(x, y, fiber, variant) {
    const wobble = noise(x, y, 128) * 10 + noise(x, y, 32) * 2
    const step = [256, 128, 256][variant]
    const row = floor(y / step)
    const column = floor(x / step)
    const shift = noise(column * 64 + 128, row * 64 + 256, 64)
    const stagger = (row % 2 ? 1 : -1) * (0.11 - 0.05 * shift)
    const dx = repeat(x - step / 2, step) + (step - 36) * stagger
    const dy = repeat(y - step / 2, step) + step * 0.08 * noise(row * 64, column * 64, 64)
    const radius = step * (0.245 + shift * 0.105) * (variant === 2 ? 0.64 : 1)
    const distance = Math.hypot(dx, dy * 1.15) + wobble * 0.3 - radius
    const rim = ridge(distance, 0.08 * radius)
    const hole = min(1, max(0, -distance / (0.13 * radius)))
    const shade = 3 * noise(x, y, 2) + 9 * noise(x, y, 64) + 12 * noise(x, y, 256)
        - 20 * ridge(min(x, size - x), 13) - y * 0.018
    const light = rim * (36 - 30 * dy / radius) + hole * (-56 + (dy + dx * 0.3) / radius * 48)
    const fold = repeat(y + 14 * cos(x * PI / 512) + wobble * (1 - ridge(min(x, size - x), 48)), 128)
    const slices = variant === 2 ? 41 * ridge(fold - 12, 9) - 60 * ridge(fold, 5) - 26 * ridge(fold + 12, 23) : 0
    return [255 + shade + light * 0.66 + slices * 0.64, 189 + shade + light * 1.16 + slices, 58 + shade + light * 0.69 + slices * 0.68 + rim * 26]
}

function tint(color, light) {
    return [color[0] + light, color[1] + light, color[2] + light]
}

function bevel(x, y, width, height, radius) {
    const u = abs(x) - width / 2 + radius
    const v = abs(y) - height / 2 + radius
    const depth = radius - min(max(u, v), 0) - Math.hypot(max(u, 0), max(v, 0))
    const side = (u > v ? x : y) < 0 ? 1 : -1
    return -103 * ridge(depth, 5) + side * (36 * ridge(depth - 10, 8) + 17 * ridge(depth - 8, 18))
}

const toy = [[239, 116, 70], [40, 166, 157], [255, 189, 67], [67, 133, 179], [242, 161, 110]]
function blocks(x, y, fiber, variant) {
    const width = variant === 1 ? 512 : 256
    const height = variant === 1 ? 128 : 256
    const row = floor(y / height)
    const start = variant === 1 ? row % 2 * 256 : 0
    const column = floor((x + start) / width)
    const dx = repeat(x + start - width / 2, width)
    const dy = repeat(y - height / 2, height)
    const color = variant === 2 ? toy[1] : toy[(column + row * 3 + floor(row / 2)) % toy.length]
    let light = bevel(dx, dy, width, height, 19) + 12 * ridge(dy + dx * 0.24 + 38, 66)
    if (variant === 2) {
        const u = repeat(x - 64, 128)
        const v = repeat(y - 64, 128)
        const d = Math.hypot(u, v) - 40
        light += d < 0 ? 14 - 0.3 * v - (u + v) * ridge(d + 5, 5)
            : -36 * ridge(d, 3) - 48 * ridge(Math.hypot(u - 5, v - 8) - 40, 8)
    }
    return tint(color, light)
}

function garden(x, y, fiber, variant) {
    const haze = noise(x, y, 128) * 19
    let color = [33, 80, 53]
    for (let i = 0; i < 4; i++) {
        const u = x + i * 47
        const v = y + i * 75
        const key = noise(floor(u / 128) * 32 + i * 128, floor(v / 128) * 32, 32)
        const a = 2.9 * key + 0.45 * i
        const dx = repeat(u - 64, 128)
        const dy = repeat(v - 64, 128)
        const blade = dx * cos(a) - dy * sin(a)
        const vein = dy * cos(a) + dx * sin(a)
        const edge = 38 * (1 - (blade / 57) ** 2) - abs(vein)
        if (edge < 0) {
            if (edge > -10) color = tint(color, edge * -2 - 20)
            continue
        }
        const light = haze + 34 * key + 9 * i + 0.25 * blade - 0.56 * vein + 26 * ridge(vein, 1.5)
            - 13 * ridge(repeat(blade + abs(vein) * 0.83, 15), 2) + 13 * ridge(edge, 2)
        color = [38 + light, 102 + light, 55 + 0.53 * light]
    }
    if (variant === 1) {
        const stem = repeat(x + 67 * sin(y * PI / 256) + 19 * cos(y * PI / 128), 256)
        const across = abs(stem)
        const v = repeat(y + (stem > 0 ? 68 : 0) + 0.63 * across, 128)
        const edge = 33 * (1 - ((across - 46) / 48) ** 2) - abs(v)
        if (across < 7) return tint([121, 156, 55], stem * 4)
        if (edge > 0) return tint([148, 190, 61], 29 * ridge(v, 2) - 0.76 * v)
        if (edge > -8 || across < 15) return tint(color, -22)
    }
    if (variant === 2) {
        const key = noise(floor(x / 256) * 16, floor(y / 256) * 16, 16)
        const u = repeat(x - 128, 256) + key * 48
        const v = repeat(y - 128, 256) - 42 * sin(7 * key)
        const d = Math.hypot(u, v)
        const angle = repeat(Math.atan2(v, u) + key, PI / 4)
        const petal = 18 - Math.hypot((d * cos(angle) - 39) * 0.7, d * sin(angle))
        if (d < 19) return tint([252, 176, 44], 31 * ridge(d - 14, 3))
        if (petal > 0) return tint([249, 250, 222], -30 * ridge(d - 17, 12) + 0.23 * petal)
        if (petal > -9) return tint(color, -24)
    }
    return color
}

function castle(x, y, fiber, variant) {
    const width = [512, 256, 256][variant]
    const height = width / 2
    const grit = noise(x, y, 4) * 13 + noise(x, y, 32) * 14
    const row = floor(y / height)
    const u = x + row % 2 * width / 2
    const dx = repeat(u - width / 2, width) + grit * 0.24
    const dy = repeat(y - height / 2, height) + grit * 0.25
    const light = bevel(dx, dy, width, height, 24) * 0.72 + grit + 22 * noise(x, y, 128)
        + 31 * noise(floor(u / width) * 32, row * 32, 32)
    const wall = tint(variant === 1 ? [151, 134, 127] : [120, 125, 144], light)
    if (variant !== 2) return wall
    const v = y - 408
    const side = abs(x - 512)
    const glow = ridge(Math.hypot(side, v * 0.87), 292)
    const metal = tint([62, 46, 51], 25 * ridge(repeat(v, 24), 4) + 55 * glow - side * 0.38)
    if (abs(Math.hypot(side, v + 203) - 25) < 7 || Math.hypot(side, v - 170) < 16) return metal
    if (abs(v) < 124 && side < 8) return metal
    if (abs(v) < 111 && side < 89 + 0.09 * v) {
        if (side > 75 + 0.09 * v || abs(v) > 100 || abs(v - side * 1.27) < 6 || abs(v + side * 1.27) < 6) return metal
        return [255, 201 + 56 * ridge(v, 85), 79 + 147 * ridge(v, 71)]
    }
    if ((v < -108 && v > -185 + 0.66 * side) || (v > 104 && v < 165 - 0.5 * side)) return metal
    return [wall[0] + 164 * glow, wall[1] + 67 * glow, wall[2] - 13 * glow]
}

function candy(x, y, fiber, variant) {
    if (variant === 0) {
        const u = repeat(x - 128, 256)
        const v = repeat(y - 128, 256)
        const depth = max(abs(u), abs(v))
        const edge = bevel(u, v, 256, 256, 25) * 0.72
        const shine = ridge(depth - 83, 11) * ((abs(u) > abs(v) ? u : v) / 3)
        return tint([142, 76, 53], edge + shine + 13 * ridge(depth - 101, 5) + noise(x, y, 8) * 3)
    }
    if (variant === 1) {
        const v = repeat(y + 3 * noise(x, y, 64), 128)
        const crumb = 21 * noise(x, y, 4)
        if (abs(v) < 20) return tint([255, 228, 162], 0.7 * v + crumb * 0.28)
        if (abs(v) < 30) return tint([140, 69, 48], crumb * 0.4)
        return tint([221, 157, 82], crumb - 37 * ridge(repeat(x - y, 48), 4) - 29 * ridge(repeat(x + y, 48), 4))
    }
    const edge = y - 469 - 38 * cos(x * PI / 128) - 106 * ridge(repeat(x - 31, 256), 31)
    if (edge > 0) return tint([229, 108, 138], -43 * ridge(edge, 23) + 42 * ridge(repeat(y + x * 0.4, 116), 22))
    const u = repeat(x + floor(y / 64) * 40, 128)
    const v = repeat(y - 32, 64)
    const slope = sin((x - u) * 0.01 + (y - v) * 0.03)
    if (Math.hypot(u * 0.41, v + u * slope) < 7) return toy[floor((x - u + y - v) / 64) % toy.length]
    return tint([255, 236, 212], -31 * ridge(edge, 14) + 26 * ridge(edge + 23, 10))
}

function ice(x, y, fiber, variant) {
    const drift = noise(x, y, 128) * 25 + noise(x, y, 64) * 11
    const u = repeat(x + 128 * (floor(y / 256) % 2) - 128, 256)
    const v = repeat(y - 128, 256)
    const snow = 64 * ridge(y + drift, 65) + 55 * ridge(y - 1024 + drift, 90)
    let light = drift + snow + 27 * ridge(repeat(x + y * 0.57, 512), 61)
    if (variant === 0) {
        const radius = Math.hypot(u, v)
        const angle = repeat(Math.atan2(v, u), PI / 3)
        const branch = abs(radius * sin(angle))
        const along = radius * cos(angle)
        const needle = abs(repeat(along - branch * 0.8, 22))
        light += 93 * ridge(branch, 3) * line(along, 100)
            + 72 * ridge(needle, 2.7) * line(branch, 28) * line(along, 86)
            + 59 * ridge(abs(noise(x, y, 64)) + abs(noise(x, y, 256)), 0.11)
    } else if (variant === 1) {
        const dx = repeat(x + 256 * (floor(y / 256) % 2) - 256, 512)
        light += bevel(dx + 0.15 * drift, v, 512, 256, 28) * 0.7 + 44 * ridge(abs(v) - 106, 11)
    } else {
        for (const step of [256, 128]) {
            const a = repeat(x - step * 0.5, step)
            const b = repeat(y - step * 0.5, step)
            const radius = step * (0.19 + 0.12 * noise(x, y, 256))
            const edge = Math.hypot(a, b) - radius
            light += ridge(edge, 4) * (72 - 0.9 * b) - 24 * ridge(edge + 7, 6)
                + 89 * ridge(Math.hypot(a + radius * 0.34, b + radius * 0.54), radius * 0.17)
        }
    }
    return [98 + 1.45 * light, 188 + light, 226 + light * 0.63]
}

const leather = [[84, 65, 105], [154, 67, 58], [47, 108, 109], [62, 76, 115]]
function study(x, y, fiber, variant) {
    const u = repeat(x - 128, 256)
    const column = floor(x / 256)
    if (variant === 0) {
        const gold = abs(abs(y - 512) - 345)
        const border = min(abs(abs(u) - 102), abs(abs(y - 512) - 272))
        const crest = abs(Math.hypot(u, (y - 507) * 0.71) - 67) < 4 || (abs(u) < 48 && abs(abs(y - 507) - 131) < 5)
        const shine = ridge(u + 32, 90) * 35 - 49 * ridge(abs(u) - 128, 19)
        if (crest || gold < 10 || abs(gold - 26) < 3 || (border < 3 && abs(y - 512) < 274 && abs(u) < 104)) {
            return tint([221, 173, 85], shine + 12 * sin(y * 0.5))
        }
        return tint(leather[column], shine + noise(x, y, 4) * 8 + 27 * ridge(gold - 16, 8))
    }
    if (variant === 1) {
        const dx = repeat(x - 64, 128)
        const tip = y - 68 - 169 * (0.45 + 0.45 * sin(floor(x / 128) * 2))
        const slope = abs(dx) * 3.3
        const side = dx < -24 ? 34 : dx > 24 ? -33 : 0
        if (tip < slope) return tint([86, 57, 48], -31 * ridge(tip - slope, 28))
        if (tip < 48) return tint([49, 44, 53], side * 0.4)
        if (tip < 226 - 24 * cos(dx / 7)) return tint([240, 192, 135], side + 9 * noise(x, y, 4, 64))
        return tint(toy[floor(x / 128) % toy.length], side - 40 * ridge(abs(dx) - 64, 3) + 17 * ridge(dx + 24, 3))
    }
    const v = repeat(y - 128, 256)
    const dx = repeat(x - 256 + floor(y / 256) % 2 * 256, 512)
    const seam = bevel(dx, v, 512, 256, 39) * 0.7
    if (abs(dx) < 139) {
        const stripe = abs(v) < 62 || abs(abs(v) - 80) < 6
        return tint(stripe ? [58, 128, 151] : [250, 238, 205], seam - 23 * ridge(abs(dx) - 134, 4))
    }
    return tint([234, 143, 143], seam + noise(x, y, 4) * 13 - 29 * ridge(abs(dx) - 144, 5))
}

function paper(x, y, fiber) {
    const pulp = noise(x, y, 128) * 6 + noise(x, y, 16) * 5 + noise(x, y, 4, 2) * 6
        + noise(x, y, 1) * 8 + fiber
    return [247 + pulp * 0.76, 239 + pulp, 216 + pulp * 1.12]
}

function desk(x, y, scratch) {
    const u = abs(repeat(x, 256))
    const v = abs(repeat(y, 256))
    const grid = max(line(repeat(x, 64), 1), line(repeat(y, 64), 1)) * 26
    const rule = line(min(u, v), 1.5) * 42
    const cross = line(min(u, v), 3) * line(max(u, v), 15) * 80
    const light = max(grid, rule, cross) + noise(x, y, 1) * 6 + noise(x, y, 128) * 6 + scratch
    return [29 + light, 74 + light, 74 + light * 0.87]
}

function uint(value) {
    const data = Buffer.alloc(4)
    data.writeUInt32BE(value)
    return data
}

function chunk(type, data) {
    const bytes = Buffer.concat([Buffer.from(type), data])
    return Buffer.concat([uint(data.length), bytes, uint(crc32(bytes))])
}

function write(name, width, pixels) {
    const header = Buffer.concat([uint(width), uint(width), Buffer.from([8, 2, 0, 0, 0])])
    writeFileSync(new URL(`../game/art/${name}.png`, import.meta.url), Buffer.concat([
        Buffer.from('89504e470d0a1a0a', 'hex'),
        chunk('IHDR', header), chunk('IDAT', deflateSync(pixels)), chunk('IEND', Buffer.alloc(0)),
    ]))
}

function paint(width, sample) {
    const pixels = Buffer.alloc(width * (1 + width * 3))
    let cursor = 0
    for (let y = 0; y < width; y++) {
        cursor++
        for (let x = 0; x < width; x++) {
            for (const value of sample(x, y)) {
                pixels[cursor++] = min(255, max(0, Math.round(value)))
            }
        }
    }
    return pixels
}

function walls(material, roughness, fibers, sample = 0) {
    const width = 2 * size
    const pixels = paint(width, (x, y) => {
        const variant = floor(x / size) + 2 * floor(y / size)
        if (variant === 3) return [0, 0, 0]
        const u = x % size
        const v = y % size
        const color = material(u, v, fibers[v * size + u], variant)
        const shadow = 0.27 * exp((v - size) / 78) + 0.15 * exp((v - size) / 12)
        return color.map(value => value * (1 - shadow))
    })
    write(material.name, width, pixels)
    const offset = (x, y) => min(width - 1, max(0, y)) * (width * 3 + 1) + min(width - 1, max(0, x)) * 3 + 1
    const height = (x, y) => pixels[offset(x, y) + 1]
    write(material.name + '_detail', size, paint(size, (x, y) => {
        const u = x * 2
        const v = y * 2
        const dx = height(u - 3, v) - height(u + 3, v)
        const dy = height(u, v - 3) - height(u, v + 3)
        return [128 + dx, 128 + dy, roughness - (height(u, v) - 128) * 0.35]
    }))
    write(material.name + '_sample', 128, paint(128, (x, y) => {
        const index = offset(x * 8 + (sample % 2) * size, y * 8 + floor(sample / 2) * size)
        return [pixels[index], pixels[index + 1], pixels[index + 2]]
    }))
}

const fiber = strokes(47000, 17, 56)
for (const [material, count, length, strength] of [[paper, 22500, 10, 37], [desk, 550, 320, 22]]) {
    const field = strokes(count, length, strength)
    write(material.name, size, paint(size, (x, y) => material(x, y, field[x + y * size])))
}
walls(cardboard, 196, fiber, 1)
walls(cheese, 130, fiber)
walls(blocks, 77, fiber)
walls(garden, 176, fiber, 2)
walls(castle, 207, fiber, 2)
walls(candy, 120, fiber, 2)
walls(ice, 68, fiber)
walls(study, 160, fiber)
