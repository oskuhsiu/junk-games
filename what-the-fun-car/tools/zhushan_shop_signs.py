from base64 import b64encode
from io import BytesIO
from math import ceil
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from zhushan_facades import frontage_surfaces
from zhushan_landmarks import Frame
from zhushan_neighborhoods import disc
from zhushan_yards import view


def lettering(text, paper, ink, aspect, subtitle, stripes):
    latin = text.isascii()
    vertical = aspect < 1 and not latin
    length = round(80 / aspect if vertical else 80 * aspect)
    tile = Image.new("RGB", (80, length) if vertical else (length, 80), "#" + paper)
    pen = ImageDraw.Draw(tile)
    fonts = Path(__file__).parents[1] / "assets/type"
    font = ImageFont.truetype(str(fonts / ("Barlow-SemiBold.ttf" if latin else "NotoSansTC-Variable.ttf")), 64)
    if not latin:
        font.set_variation_by_axes([800])
    if vertical:
        step = min(82, (length - 12) / len(text))
        face = font.font_variant(size=min(64, int(step)))
        face.set_variation_by_axes([800])
        for i, char in enumerate(text):
            y = length / 2 + (i - (len(text) - 1) / 2) * step
            pen.text((40, y - 3), char, font=face, anchor="mm", fill="#" + ink)
        tile = tile.transpose(Image.Transpose.ROTATE_90)
    else:
        top = max((y + h for y, h, _ in stripes if y < 40), default=0)
        bottom = min((y for y, _, _ in stripes if y > 40), default=80)
        baseline = bottom - (23 if subtitle else 0)
        cap = min(64, baseline - top - 9)
        size = min(cap, int(64 * (length - 18) / font.getlength(text)))
        face = font.font_variant(size=size)
        if not latin:
            face.set_variation_by_axes([800])
        pen.text((length / 2, (top + baseline) / 2 - 3), text, font=face, anchor="mm", fill="#" + ink)
        if subtitle:
            pen.text((length / 2, bottom - 16), subtitle, font=font.font_variant(size=20), anchor="mm", fill="#" + ink)
        for y, h, color in stripes:
            pen.rectangle((0, y, length, y + h - 1), "#" + color)
    return tile.resize((384, 80), Image.Resampling.LANCZOS), vertical


def draw_shop_signs(world, bays, nodes):
    shops = {(b["tags"]["id"], b["index"]): b for b in bays}
    boards = []

    def print_faces(edges, low, high, text, paper, ink, subtitle="", stripes=()):
        a, b = edges[0]
        tile, vertical = lettering(text, paper, ink, abs(b - a) / (high - low), subtitle, stripes)
        boards.append((tile, vertical, edges, low, high))

    def fascia(bay, text, paper, ink, low=2.84, high=3.75, z=.28, left=.02, right=.98, subtitle="", stripes=()):
        point = frontage_surfaces(world, bay)[0]
        a, b = (point((u - .5) * bay["width"], z) for u in (left, right))
        print_faces([(a, b)], low, high, text, paper, ink, subtitle, stripes)

    def blade(bay, text, paper, ink, low=3.95, high=7.02, depth=1.09, offset=.22):
        point = frontage_surfaces(world, bay)[0]
        x = bay["width"] * offset
        a, b = point(x - .13, .31), point(x - .13, depth - .09)
        c, d = point(x + .13, depth - .09), point(x + .13, .31)
        print_faces([(a, b), (c, d)], low, high, text, paper, ink)

    def bracket(bay, text, paper, ink, offset, low, high, depth):
        _, _, _, shelf, block, polygon, _, _ = frontage_surfaces(world, bay)
        x = bay["width"] * offset
        for y in (low + .16, high - .16):
            block(x - .08, x + .08, y - .05, y + .05, .02, depth - .11, "625d55")
            block(x - .13, x + .13, y - .14, y + .14, .02, .11, "4a4943")
        polygon([(x, low + .19, .13), (x, high - .17, depth - .18),
                 (x, high - .23, depth - .18), (x, low + .13, .13)], "757269")
        block(x - .10, x + .10, low, high, .23, depth, "989087")
        shelf(x - .10, x + .10, .23, depth, low, "60574f")
        blade(bay, text, paper, ink, low + .04, high - .04, depth + .05, offset)

    bakery = "73bf80cc-3a7d-4592-99af-005cc204d0fd"
    fascia(shops[bakery + "-corner-3", 0], "富香", "ce535b", "fff1d8", 3.69, 4.60, .30)
    fascia(shops[bakery + "-corner-4", 0], "食品行", "ce535b", "fff1d8", 3.69, 4.60, .30)
    fascia(shops[bakery, 0], "西點麵包", "efe4cb", "b83744", 3.69, 4.60, .30,
           stripes=((66, 5, "db5451"), (71, 5, "e1ac4b")))
    bank = "9add285a-ae73-4aa1-a98a-ded20696600e"
    fascia(shops[bank + "-corner-2", 0], "臺灣企銀", "bb4936", "f2e6ce", 3.43, 4.06, .28, .38, .95,
           subtitle="Taiwan Business Bank")
    fascia(shops[bank, 0], "臺 灣 企 銀", "bb4936", "f2e6ce", 3.49, 4.05, .28, .25, .75)

    clothing = shops["17-137-(-294.59+250.11j)", 0]
    fascia(clothing, "曼麗服飾", "d3a957", "594437", left=.04, right=.65)
    shop = Frame(world, clothing["center"], -clothing["normal"])
    for y in (3.44, 3.81):
        shop.box(-2.37, -.56, .053, .81, y, y + .045, "8a846f", detail=True)
    sides = []
    for side in (-1, 1):
        roundel = shop.turn(-2.37, -1.19, side * 1j)
        disc(roundel, 0, -.065, 3.63, .52, "898679", 16)
        disc(roundel, 0, -.088, 3.63, .48, "e9e6cf", 16)
        sides.append((roundel.point(-.42, -.11), roundel.point(.42, -.11)))
    print_faces(sides, 3.51, 3.75, "曼麗服飾", "e9e6cf", "41493b")
    hardware = shops["df0965e1-5fac-4c94-bbd4-8d3f0efb1964-corner-2", 0]
    fascia(hardware, "大台中五金百貨", "d36732", "253d72", stripes=((70, 7, "304975"),))
    bracket(hardware, "五金百貨", "cc5929", "1d335b", .39, 4.02, 7.09, 1.25)
    fascia(shops["df0965e1-5fac-4c94-bbd4-8d3f0efb1964", 0], "大台中五金百貨", "d36732", "253d72",
           stripes=((70, 7, "304975"),))
    for key, text, paper, ink in [
        ("18-139-(-244.768+207.797j)", "老街驛站", "667762", "f4e4c9"),
        ("148-238-(-103.74-30.3j)", "TEA TOP  第一味", "d45728", "f6e9da"),
    ]:
        bay = shops[key, 0]
        _, _, _, shelf, block, _, _, _ = frontage_surfaces(world, bay)
        half = bay["width"] / 2
        block(-half, half, 2.80, 3.84, .23, .74, paper)
        shelf(-half, half, .23, .74, 2.80, "766555")
        fascia(bay, text, paper, ink, z=.77)
    clock = shops["19-329-(-175.872+125.066j)", 0]
    fascia(clock, "順天儀", "ebdfc8", "9b372c", .53, 2.61, .14, .827, .922)
    fascia(clock, "順 天 儀   鐘 錶", "d9c9af", "79542e", 2.95, 3.48, .20)
    _, _, _, _, _, polygon, post, dial = frontage_surfaces(world, clock)
    dial(1.29, 2.44, .19, .32, "584332")
    dial(1.29, 2.44, .21, .28, "efdcb4")
    post(1.29, 2.43, 2.67, .23, "403b35", .026)
    polygon([(1.28, 2.45, .23), (1.40, 2.35, .23), (1.42, 2.37, .23), (1.30, 2.47, .23)], "403b35")
    crossing = view(world, nodes, 19, 329)
    for x, near, far, text, paper, ink in [
        (-2.42, 3.57, 9.24, "順 天 儀   鐘 錶", "c0aca0", "6c3f2b"),
        (3.26, 8.24, 4.10, "金福山珠寶銀樓", "952124", "f7e1c9"),
    ]:
        print_faces([(crossing.point(x, near), crossing.point(x, far))], 2.88, 3.49, text, paper, ink)
    apothecary = view(world, nodes, 19, 149)
    print_faces([(apothecary.point(3.3, 10.29), apothecary.point(3.3, 5.26))],
                2.89, 3.49, "葆德堂參藥行", "e8dec5", "2a2422")
    gold = shops["19-329-(-166.44+118.78j)", 0]
    fascia(gold, "金福山珠寶銀樓", "942c35", "f7e1c9", 2.88, 3.65, .37)
    blade(gold, "金福山珠寶銀樓", "842939", "f7dfc3", 3.97, 6.73, 1.02, -.07)
    stall = shops["a1d4a829-920a-409f-acba-46e91777465b", 0]
    fascia(stall, "一口香腸專賣店", "e0be52", "a3312f", 2.14, 2.48, .21, .49, .91)
    fashion = shops["d02a6ee1-2769-4be0-9678-db709085ca05", 0]
    fascia(fashion, "飛行船  精品服飾", "3b5688", "f6db76", 3.25, 3.90, .39)
    blade(fashion, "飛行船", "24417e", "f4e4bc", 4.26, 6.56, 1.34, .5 - .19 / fashion["width"])
    network = shops["20-327-(-68.087+54.835j)", 0]
    fascia(network, "珂珂瑪物聯網", "37343d", "e7d69e", 3.45, 4.31, .20, .10, .54)
    blade(network, "藥局", "334d7a", "f7e9d4", 4.77, 6.68, 1.27, .5 - .17 / network["width"])
    fascia(shops["21-150-(-3.222+24.163j)", 0], "樂福晨食", "e5dfcf", "4b443e", 2.63, 2.92, 1.697, .14, .48)
    fascia(shops["04c687fd-a08e-4387-8ea6-b9a1551205ea-corner-1", 0], "製香舖", "dac8ac", "942f2a",
           .43, 2.47, .17, .94, .99)
    pole = view(world, nodes, 22, 45)
    print_faces([(pole.point(2.58, 4.17), pole.point(2.94, 4.17))], 1.15, 2.76, "明善寺", "f3da79", "c63427")
    blade(shops["22-45-(105.641-71.781j)", 0], "聲寶", "ad3038", "f9e2d2", 4.03, 6.04)
    blade(shops["23-136-(263.31-228.71j)", 0], "吉源蔘藥行", "214789", "fff1d3", 4.64)
    fascia(shops["6a24136d-f88d-453e-97e2-274ce1955ea8", 0], "蝦皮 店到店", "c8422d", "fff3df",
           2.66, 3.23, .22, .375, .715)

    blade(shops["f6f921bc-8445-4632-8e52-d1f63ed6f1e4", 1], "光星農機行", "953f3b", "f2dfbe")
    telecom = shops["8be8344e-cf59-4642-99f7-975dde51536f", 1]
    fascia(telecom, "中 華 電 信", "ede9da", "233c72", subtitle="Chunghwa Telecom")
    blade(telecom, "中華電信", "e6e1cf", "2d4677")
    fascia(shops["d5468ad5-a78e-4273-9083-2f57bc66cbc2", 0], "神腦數位", "273968", "e3dcbb",
           left=.02, right=.49, subtitle="senao")
    _, _, panel, _, block, _, _, _ = frontage_surfaces(world, telecom)
    for i, color in enumerate(("514b84", "397d9c", "559977", "d6aa4a", "c45647")):
        panel(-3.21, -1.98, 2.97 + .137 * i, 3.07 + .137 * i, .315, color)
    for x in (-2.48, 2.48):
        block(x - .14, x + .14, .09, 2.79, -.24, .14, "aba79b")
    bracket(shops["8be8344e-cf59-4642-99f7-975dde51536f", 0], "合作金庫銀行", "4d8672", "f7efdb",
            -.23, 3.58, 7.89, 1.34)
    convenience = shops["b98e05e3-b94b-457a-a4d5-2378202210db-corner-6", 1]
    fascia(convenience, "7-ELEVEN", "f5f3db", "245b4b", stripes=((2, 12, "d8773a"), (63, 8, "33865b"), (71, 8, "be4331")))
    bracket(convenience, "7-ELEVEN", "f1ebd5", "245b4b", .36, 4.00, 5.41, 1.67)
    fascia(shops["df0523a9-2c97-433e-8ddf-6bb9fee14dbb", 1], "YAMAHA", "efe6da", "af3434",
           stripes=((69, 9, "b52931"),))
    fascia(shops["6-329-(72.406-280.288j)", 0], "遠傳   FET", "f1e6dd", "8e2727",
           stripes=((0, 9, "b72832"),))
    shoes = shops["6-329-(86.35-285.55j)", 0]
    fascia(shoes, "鞋全家福", "b4323b", "f6e7d8")
    mobile = Frame(world, shoes["center"], -shoes["normal"]).turn(-shoes["width"] / 2, 0, 1j)
    mobile.box(-3.37, -.13, 6.72, .31, 2.79, 3.87, "c74320", detail=True)
    print_faces([(mobile.point(-6.62, -.31), mobile.point(-.12, -.31))],
                2.84, 3.81, "台灣大哥大", "d75429", "f5e3c6")
    blade(shops["6-329-(91.51-288.61j)", 0], "鞋全家福", "c73438", "ffe5a4")
    blade(shops["43-328-(195.13-362.22j)", 0], "記帳士事務所", "2a648a", "f6d98c", 4.64)
    bracket(shops["43-148-(199.99-351.8j)", 0], "台南牛肉湯", "e4bf58", "b03d39", -.31, 3.69, 6.01, 1.14)
    fascia(shops["ea7ba84e-7f9c-4868-8231-426f3233dd84", 0], "信義青梅", "e1dfc9", "b8473a",
           2.41, 2.87, 1.103, .04, .84)
    fascia(shops["127-316-(-361.455+30.49j)", 0], "老賴茶棧", "28262a", "e2c68d",
           3.38, 4.11, .38, .4, .9, "LIKE TEA SHOP")
    clinic = shops["127-316-(-358.234+27.24j)", 0]
    _, _, panel, _, block, _, _, _ = frontage_surfaces(world, clinic)
    block(-2.39, 2.39, 3.21, 4.16, .17, .53, "298568")
    panel(-2.38, 2.38, 3.21, 3.34, .55, "e9e1d9")
    panel(-1.98, -1.39, 3.68, 3.83, .55, "e9e1d9")
    panel(-1.76, -1.61, 3.47, 4.04, .55, "e9e1d9")
    fascia(clinic, "佑安診所", "298568", "e7eadb", 3.37, 4.11, .56, .29, .97)
    fascia(shops["f1df87e3-13e2-41e9-a551-cd3470acdb18-corner-0", 0], "大碗公", "d0dbe0", "343941",
           stripes=((61, 17, "4c9da8"),))
    fascia(shops["143-335-(563.59-439.64j)", 0], "美語", "d6a161", "fff5e4")
    fascia(shops["154-189-(-925.569+237.452j)", 0], "現炒", "315c9c", "ffe6b4", 3.09, 3.75, .28, .05, .53)
    fascia(shops["jishan-tire-shed", 0], "中古機車賣場", "d7bc56", "38332c", 2.40, 3.17, .28, .035, .965)
    bracket(shops["09144971-1f36-4318-8ffd-18d5a397c45b", 0], "昇宏機車行", "dfba51", "2a4684",
            .33, 3.71, 7.65, 1.46)
    tea_house = shops["c0b4fe4c-05bc-4453-a6a1-0e8aca64800a", 0]
    _, _, _, _, block, _, _, _ = frontage_surfaces(world, tea_house)
    block(-3.27, 3.27, 3.46, 4.31, .05, .78, "748648")
    fascia(tea_house, "永 翰 茗 茶", "ddd078", "43623b", 3.51, 4.27, .82)
    bracket(tea_house, "永翰茗茶", "e3c650", "427048", -.41, 4.32, 7.23, 1.42)

    duck = shops["6f8b1acd-fd2f-43e3-89da-05f60f741f57", 0]
    _, _, panel, shelf, block, _, _, _ = frontage_surfaces(world, duck)
    block(-3.57, 3.55, 2.94, 3.97, .02, .65, "714333")
    shelf(-3.57, 3.55, .02, .65, 2.94, "7e7569")
    for x in (-3.45, .88, 3.45):
        block(x - .10, x + .10, .11, 2.94, .02, .54, "a43534")
    panel(-1.78, .78, .09, 2.94, .19, "354d6e")
    for i in range(21):
        y = .15 + i * .134
        panel(-1.78, .78, y, y + .026, .21, "233549")
    fascia(duck, "寵物用品", "367fa2", "f5e7ca", 2.98, 3.93, .69, .014, .615)
    fascia(duck, "福州烤", "e1c051", "a9272b", 2.98, 3.93, .69, .625, .985)

    fascia(shops["e2b0ff9c-baa3-4a73-9f21-4cdd74b5c740", 0], "KYMCO", "d9d8cd", "a23731",
           left=.29, right=.93)
    blade(shops["46-355-(625.39-506.7j)", 0], "竹高理髮廳", "ede2c8", "39486d")
    tires = shops["0fe992b6-982a-4e73-93f2-c2037e9b0ff3", 0]
    fascia(tires, "DUNLOP  登祿普輪胎", "d4ad49", "2d292a", stripes=((64, 12, "362825"),))
    _, _, _, _, block, polygon, _, _ = frontage_surfaces(world, tires)
    width = tires["width"]
    block(-width * .47, width * .47, 3.95, 5.96, .05, .32, "6c6456")
    fascia(tires, "DUNLOP  登祿普", "d3ad43", "272428", 4.03, 5.89, .35, .04, .96)
    for x in (-3.5, -1.19, 1.19, 3.5):
        polygon([(x, 5.93, .15), (x, 6.23, .82), (x, 6.28, .82), (x, 5.98, .15)], "57534f")
        block(x - .13, x + .13, 6.19, 6.3, .75, .96, "45423c")
    fascia(shops["aa233448-34e2-402d-8f5f-c9ad48175bb2", 0], "招 牌", "363a3e", "dc6253",
           left=.52, right=.93)
    blade(shops["47-355-(458.28-489.8j)", 0], "池上飯包", "e4dec7", "312427")
    fascia(shops["ac8552f3-1250-4ce5-91ba-0ddc5a1e55bf-corner-3", 1], "麥當勞", "303034", "f5c54c")
    fascia(shops["44fe9a0f-67b3-443e-8ea1-95c2f00e3338", 1], "志興茶葉包裝材料", "22543d", "ebe3c7")
    fascia(shops["51-124-(-589.63-122.27j)", 0], "FamilyMart", "e7e5d9", "226498", 2.98, 3.58, .30)
    fascia(shops["51-124-(-589.63-122.27j)-corner-1", 0], "全家", "e7e5d9", "226498", 2.98, 3.58, .30)
    blade(shops["51-124-(-591.902-109.842j)", 0], "東方美", "e39c9a", "8b342c", 3.5, 5.79, 1.12, -.32)
    bracket(shops["51-124-(-584.996-105.328j)", 0], "台大無線", "d5b652", "313865", .22, 3.82, 4.67, 1.9)
    pharmacy = shops["63-175-(58.142-430.186j)", 0]
    fascia(pharmacy, "優適藥局", "448452", "fff0d9", 2.28, 3.09)
    blade(pharmacy, "藥局", "447b52", "f1e8db", 3.48, 5.81, 1.12, -.32)
    fascia(shops["f17f570f-dd11-4d01-ae9c-8a09bc931ae7", 1], "POYA Beauty ｜ 寶雅", "cf8ba3", "4a2738",
           3.62, 4.61, 1.58)
    blade(shops["95-307-(-572.64-187.92j)", 0], "電腦週邊", "324566", "fff1d2")
    school = shops["96-134-(-743.975+130.615j)", 0]
    _, _, _, _, block, _, _, _ = frontage_surfaces(world, school)
    block(-.13, 3.1, 2.89, 3.99, 1.18, 1.37, "b2c4c8")
    fascia(school, "KUMON", "c5d6de", "262a34", 2.93, 3.96, 1.40, .49, .96)
    chicken = shops["44a712d1-2995-4cd4-9d72-00a47a71e49c-corner-2", 0]
    fascia(chicken, "KFC", "e5ded8", "534948", stripes=((70, 9, "bb3441"),))
    bracket(chicken, "肯德基", "aa2936", "f4e6d1", -.45, 3.96, 6.52, 1.19)
    fascia(shops["56e696a9-0ce8-44e6-991f-3e4d614bb9f8", 0], "住商不動產", "285841", "f7ebd3",
           left=.04, right=.62)
    fascia(shops["158-161-(-236.55-371.92j)", 0], "双魚座", "416888", "e9ddc6",
           3.37, 4.07, .22, .3, .60)
    hotpot = shops["175-355-(237.116-470.128j)", 0]
    fascia(hotpot, "大 呼 過 癮", "ddbd64", "1d305b", stripes=((62, 13, "265343"),))
    blade(hotpot, "大呼過癮", "ac3540", "f6dcaa", 3.49, 5.8, 1.12, -.32)

    fascia(shops["29-150-(-119.168-319.983j)", 0], "台灣   福利   超市", "6b5641", "f7ebce", 2.27, 3.07,
           stripes=((70, 6, "ca9734"),))
    fascia(shops["33-50-(-265.168-296.169j)", 0], "English Garage", "253456", "f6e1c6", left=.33)
    glasses = shops["34-236-(-155.75-114.07j)", 0]
    fascia(glasses, "寶島眼鏡", "2b2c44", "efd067", 3.07, 3.83, .33, .26, .97)
    blade(glasses, "寶島眼鏡", "29283b", "f8d066", 4, 6.95, 1.15, .5 - .16 / glasses["width"])
    side = shops["34-236-(-155.75-114.07j)-corner-1", 0]
    fascia(side, "寶島眼鏡", "2b2c44", "efd067", 3.07, 3.83, .33, .26, .97)
    blade(side, "寶島眼鏡", "29283b", "f8d066", 4, 6.95, 1.15, .5 - .16 / side["width"])
    supply = shops["15d747de-c9af-4711-94af-fd26510d6093-corner-5", 2]
    blade(supply, "藥局", "34787e", "f2e4c8", 3.66, 7.31, 1.43, -.31)
    blade(supply, "千惠百貨", "456947", "edcb7d", 3.8, 7.55, 1.23, .24)
    bento = shops["35-53-(-79.383-7.999j)", 0]
    fascia(bento, "豪記", "d9c4a1", "292323", 1.33, 2.09, -.232, .11, .19)
    fascia(bento, "便當", "d9c4a1", "292323", 1.01, 1.73, -.232, .2, .28)
    shops_row = shops["37-237-(-206.94+69.96j)", 0]
    fascia(shops_row, "數位監控工作室", "d1cec3", "304a78", 2.54, 3.04, .32, .02, .52)
    fascia(shops_row, "新 建 行", "34516a", "e7d296", 3.14, 3.60, .32, .58, .97)
    blade(shops["37-57-(-193.73+75.69j)", 0], "正新牙醫診所", "285164", "e2c28d", 3.79, 6.31, 1.17, .15)
    blade(shops["37-57-(-190.48+80.73j)", 0], "圓山冷飲料", "e7cf9e", "2a4176", 3.79, 6.31, 1.17, .15)
    fascia(shops["61c3b498-54da-4e87-aa69-b2dc73ca90d5", 0], "新美百貨行", "345576", "dcccb2",
           3.21, 3.66, .35)
    fertilizer = shops["37dc6fb0-0035-4cee-a492-a233db77dab9", 0]
    _, _, _, _, block, _, _, _ = frontage_surfaces(world, fertilizer)
    block(-1.75, 1.75, 3.47, 4.58, .04, .21, "b6b1a3")
    fascia(fertilizer, "肥料     農藥", "e6dbbb", "27634c", 3.51, 4.53, .25, .30, .70)
    bracket(shops["eee3feba-e584-4964-b776-0e8e6139cd96", 0], "濁水白米", "e5ddcd", "203b79",
            .15, 4.21, 5.27, 2.07)
    blade(shops["04a0a80a-2ea5-4fb3-9703-0310daec1b0c", 0], "濟生藥局", "e5dbcd", "274271")
    fascia(shops["84-102-(312.16-55.61j)", 0], "SYM", "b63942", "f5e6d6", left=.06, right=.46)
    incense = shops["105-153-(16.353+358.125j)", 0]
    _, _, _, _, block, _, _, _ = frontage_surfaces(world, incense)
    block(-.99, .56, 4.42, 10.79, .05, .28, "93a09e")
    fascia(incense, "金紙工廠", "d7d5cc", "ac8881", 4.5, 10.72, .32, .39, .56)
    bracket(shops["8d474461-b495-437e-ab80-f42128528804-corner-0", 1],
            "竹山鎮農會供銷", "e7e3d4", "273b79", .03, 3.42, 7.93, 1.23)
    bracket(shops["106-329-(-73.75-62.32j)", 0], "興達純蔗糖", "8c9943", "f8e5c0", -.08, 3.67, 4.75, 2.31)
    fascia(shops["107-330-(-163.19-5.36j)", 0], "明美 SPA 美容彩妝館", "eee4de", "ab6971",
           3.46, 4.01, .119, .34, .88, stripes=((65, 11, "b07884"),))
    fascia(shops["119-344-(303.922+313.032j)", 0], "高海拔的生活", "c0ced1", "373935",
           1.68, 2.70, .18, .08, .52, "極致 Hi café", ((71, 7, "507496"),))
    fascia(shops["147-238-(-205.98-194j)", 0], "聖 豐 眼 鏡", "e3e4db", "34639f",
           stripes=((72, 6, "598dae"),))
    fascia(shops["c0e6b37c-fec9-42c1-aef6-9f571e5dfa78", 0], "義華加水站", "343441", "f8efe5",
           stripes=((68, 6, "558db3"),))
    blade(shops["179-301-(-591.52+654.68j)", 0], "翔順建材行", "226572", "e0b264")
    fascia(shops["46d126a4-858f-4136-b879-38d4279ee4ae", 2], "竹 鹿 會 館", "99b9cf", "214937",
           2.50, 3.35, 1.126, .16, .75)
    fascia(shops["7c9d726f-fde2-4a28-b7a0-56315cc72555", 0], "滷味", "a33537", "f3d9c2", left=.54)
    tea = shops["dazhi-tea-bay", 0]
    fascia(tea, "東  芳  茶  業", "313638", "52a892", 5.03, 6.10, .09, .19, .74)
    fascia(tea, "晟仁國際貿易", "313638", "c8c6c1", 3.89, 4.85, .09, .36, .94)
    _, _, _, _, _, polygon, _, _ = frontage_surfaces(world, tea)
    polygon([(-3.13, 4.66, .10), (-3.27, 5.55, .10), (-3.21, 5.62, .10), (-3.09, 4.73, .10)], "438877")
    polygon([(-3.19, 4.94, .11), (-3.71, 5.19, .11), (-3.86, 5.63, .11), (-3.45, 5.52, .11)], "52a892")
    polygon([(-3.19, 5.36, .11), (-3.14, 5.76, .11), (-2.89, 5.99, .11), (-2.93, 5.63, .11)], "539c82")
    fascia(shops["115b4cd8-b816-4c7c-95a7-59816c1156ae", 2], "全 泰", "313138", "f7ebd2",
           left=.03, right=.70, stripes=((63, 12, "d59131"),))

    atlas = Image.new("RGB", (1920, ceil(len(boards) / 5) * 80))
    for i, (tile, vertical, edges, low, high) in enumerate(boards):
        x, y = i % 5 * 384, i // 5 * 80
        atlas.paste(tile, (x, y))
        u, v = (x + 2) / atlas.width, (y + 2) / atlas.height
        r, t = (x + 382) / atlas.width, (y + 78) / atlas.height
        uv = [(u, t), (u, v), (r, v), (r, t)]
        if vertical:
            uv = uv[-1:] + uv[:-1]
        for a, b in edges:
            world.wall(a, b, low, high, "ffffff", kind="shopfronts", uvs=uv, detail=True)
    output = BytesIO()
    atlas.save(output, "WEBP", quality=93)
    world.materials["shopfronts"] = b64encode(output.getvalue()).decode("ascii")
