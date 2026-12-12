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

function cardboard(x, y, fiber) {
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
    const foot = size - y
    const shade = 10 - y * 0.017 - 56 * exp(-foot / 78) - 23 * exp(-foot / 12)
    const edge = -46 * ridge(seam, 3) + 16 * ridge(seam - 6, 3) - 12 * ridge(seam, 21)
    const torn = 23 + 9 * noise(x, 0, 128) + 4 * noise(x, 0, 8) + 4 * fuzz
        + 57 * ridge(x - 192, 76) + 38 * ridge(x - 266, 28) + 23 * ridge(x - 105, 52)
    const depth = y - torn
    let relief = fluting + crease + edge + noise(x, y, 128) * 10
    if (depth < 0) {
        relief = -44 + 47 * cos(phase) + 21 * cos(phase * 2) - 35 * exp(depth / 5)
    } else {
        relief += 42 * ridge(depth, 4) + 14 * ridge(depth, 13)
    }

    const screen = repeat(x + (floor(y / 8) % 2) * 4, 8) ** 2 + repeat(y, 8) ** 2
    const ink = line(screen, 6 + 5 * mottling) * line(y, 169)
        + line(y - 181, 2) + line(y - 190, 0.8)
    const print = depth > 20 ? ink * (29 + 15 * fuzz + 9 * mottling) : 0

    const across = x - 793 + y * 0.103 + noise(x, y, 32, 64)
    const serration = abs(repeat(x, 8)) * 1.4
    const end = 312 + across * 0.096 + serration + noise(x, y, 8) * 3
    const tape = min(77 - abs(across), end - y)
    const streak = noise(across, y, 2, 128) * 14 + noise(across, y, 8, 256) * 11
    const glint = 28 * ridge(tape - 2, 1.7) + 23 * ridge(y - 211 - across * 0.53, 18)
    const lift = tape >= 0 ? 1 : 0
    const light = shade + (relief + pulp - print) * (1 - 0.51 * lift)
        + lift * (glint + streak) - 34 * ridge(tape + 2, 2) - 13 * ridge(tape + 5, 6)
    return [212 + light + 16 * lift, 166 + light + 37 * lift, 111 + light * 0.88 + 46 * lift]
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

function render(material, field) {
    const pixels = Buffer.alloc(size * (1 + size * 3))
    let cursor = 0
    for (let y = 0; y < size; y++) {
        cursor++
        for (let x = 0; x < size; x++) {
            for (const value of material(x, y, field[x + y * size])) {
                pixels[cursor++] = min(255, max(0, Math.round(value)))
            }
        }
    }
    const header = Buffer.concat([uint(size), uint(size), Buffer.from([8, 2, 0, 0, 0])])
    writeFileSync(new URL(`../game/art/${material.name}.png`, import.meta.url), Buffer.concat([
        Buffer.from('89504e470d0a1a0a', 'hex'),
        chunk('IHDR', header), chunk('IDAT', deflateSync(pixels)), chunk('IEND', Buffer.alloc(0)),
    ]))
}

render(cardboard, strokes(47000, 17, 56))
render(paper, strokes(22500, 10, 37))
render(desk, strokes(550, 320, 22))
