import math
from random import Random


CURVED_CORNERS = {
    "zushi-pink": ("c69278", "af725d", "377273", "cbb893"),
    "jianguo-round": ("e5d9bc", "c5ad85", "526063", "86766b"),
    "zushi-red": ("e0c9aa", "a04332", "56676b", "a04332"),
    "yunlin-round": ("d5b374", "c68d58", "526166", "4d8561"),
    "caiyuan-glass": ("d1cbbe", "9f8b71", "364448", "867465"),
}


INFILL = {
    "zushi-counter": ("market+steel", "tile", "cfad91", "awning", "468168", "stock"),
    "heng-tile": ("shop", "tile", "e1dace", "fascia", "9e4b43", "meters"),
    "showroom": ("hall", "metal", "b5b7af", "visor", "4c5350", "column"),
    "tile-shop": ("porch", "barred", "c8bdab", "visor", "718079", "meters"),
    "brick-shop": ("shop", "tile", "a46954", "awning", "7c4d3e", "stock"),
    "arcade": ("hall", "balcony", "c4bfae", "fascia", "86634c", "column"),
    "rollup": ("workshop+steel", "metal", "b1ada3", "visor", "7c8884", "posts"),
    "townhouse": ("home", "rail", "c3b395", "-", "926354", "meters"),
    "apartment": ("hall", "balcony", "e0d9c8", "visor", "a19788", "column"),
    "tiled-house": ("grille", "twin", "c0a38b", "-", "a18171", "pots"),
    "villa": ("gate", "arch", "d8d1c4", "-", "776c64", "ironwork"),
    "factory": ("siding+hall", "metal", "899795", "visor", "5b6660", "column"),
    "corrugated": ("siding", "metal", "acaaa2", "visor", "7a8980", "posts"),
    "brick-house": ("brick+home", "barred", "aa6758", "-", "ae5646", "terracotta"),
    "shed": ("workshop", "gable", "ada69c", "visor", "797f7b", "posts"),
    "workshop": ("hall+workshop", "metal", "a9b0a7", "awning", "57766c", "column"),
}


OBSERVED_INFILL = {
    "zhushan-worn-eaves": ("steel", "metal", "988f7f", "visor", "7b654e", "posts"),
    "sanping-blue-shutter": ("blue", "twin", "d6c4ac", "awning", "36826d", "lamp+pots"),
    "zhaode-pink-recess": ("porch+steel", "tile", "d19380", "-", "a96256", "couplets+meters"),
    "fangping-brick-lane": ("glass", "barred", "a66952", "fascia", "a04338", "pots"),
    "huanhe-pair-south": ("hall", "glazed", "e4e0d5", "grid", "424445", "lamps+pots"),
    "huanhe-pair-grille": ("garage", "glazed", "e4e0d5", "grid", "424445", "lamps+perforations"),
    "huanhe-pair-tile": ("garage", "glazed", "e4e0d5", "grid", "424445", "lamps+meters+perforations"),
    "huanhe-pair-veranda": ("ivory", "glazed", "e4e0d5", "-", "424445", "lamps"),
    "huanhe-recess": ("half", "glazed", "e4e0d5", "grid", "424445", "lamps+meters"),
    "huanhe-wall-meter": ("garage", "glazed", "e4e0d5", "-", "424445", "meters"),
    "huanhe-box-garage": ("ivory", "glazed", "e4e0d5", "grid", "424445", "lamps+meters"),
    "dali-service-pane": ("glass", "balcony", "ad6851", "visor", "aaa897", "lamp+pots"),
    "dazhong-portico": ("porch", "bow", "d4c19e", "-", "a39d8e", "pots"),
    "dazhong-windows": ("hall", "barred", "ae6450", "-", "769180", "ac"),
    "dazhong-fan": ("porch+grille", "tile", "ae6450", "visor", "769180", "pots+ac"),
    "dazhong-visor": ("half", "band", "ae6450", "-", "73888c", "blade+meters"),
    "dali-striped": ("shop", "metal", "a15a46", "awning", "7699a8", "stock+pots"),
    "huanhe-garden": ("gate", "bow", "ddd8c3", "-", "94785e", "garden"),
    "dazhong-terracotta": ("grille", "arch", "e2dccc", "-", "ab6243", "terracotta+garden"),
    "yuying-works-left": ("loading", "gable", "7d9799", "visor", "42688d", "posts"),
    "daming-double-shutter": ("steel+steel", "twin", "bda688", "visor", "898079", "meters"),
    "xiangxue-vines": ("home", "gable", "dcd8c2", "visor", "949784", "garden"),
    "daming-mid-olive": ("wall+grille", "plain", "748653", "visor", "484d44", "ac"),
    "daming-mid-garage": ("steel", "diamond", "d6cdbf", "-", "418559", "pots"),
    "daming-mid-grate": ("steel", "diamond", "d6cdbf", "awning", "418559", "meters"),
    "jishan-olive-works": ("loading+workshop", "metal", "a4a183", "fascia", "777d51", "column"),
    "jishan-side-brick": ("brick+home", "gable", "b16049", "visor", "928675", "meters"),
    "dahe-carport": ("hall", "band", "934c3a", "-", "916454", "pots"),
    "dayi-shaded-entry": ("porch", "tile", "d7cec0", "awning", "508364", "column"),
    "yanhe-balcony-south": ("shop", "rail", "c6ae87", "-", "785139", "pots"),
    "yanhe-balcony-north": ("porch", "loggia", "b6ac95", "-", "5f5a50", "ac"),
    "yanhe-office": ("loading", "tile", "bcc0ad", "fascia", "458969", "meters"),
    "linyi-corner-house": ("grille", "balcony", "c99c89", "awning", "c5814c", "pots"),
    "yuying-lane-works": ("siding+loading", "gable", "e0d3a0", "visor", "8f7867", "posts"),
    "daming-grey-home": ("steel", "tile", "b2b1a8", "visor", "8e8983", "meters"),
    "jishan-blue-stall": ("deli", "metal", "c3b192", "awning", "416796", "posts+bench"),
    "jishan-tire-shed": ("repair+loading", "metal", "937c60", "-", "914432", "posts"),
    "daming-cement-1": ("hall+loading", "blank", "e0e1d4", "-", "d7dacb", "column"),
    "daming-cement-2": ("loading+siding", "metal", "e0e1d4", "visor", "999e93", "column"),
    "putou-green": ("porch", "balcony", "beb399", "awning", "407659", "pots"),
    "daren-side-rollup": ("ivory+ivory", "metal", "d8c4a2", "visor", "a19d89", "meters"),
    "daming-lane-veranda": ("porch", "tile", "b3aba3", "awning", "507865", "lamp"),
    "jianguo-gate-1": ("ivory+stair+ivory", "rail", "e6dbc8", "-", "7a5143", "lamps"),
    "jianguo-gate-2": ("garage", "rail", "e6dbc8", "-", "7a5143", "lamps+meters"),
    "jianguo-gate-3": ("ivory+half", "rail", "e6dbc8", "-", "7a5143", "lamps"),
    "dazhi-balconies": ("hall", "balcony", "c4b995", "visor", "999380", "ac"),
    "dazhi-tiles": ("porch", "tile", "c4b995", "visor", "999380", "meters+pots"),
    "zhongzheng-twin-garage": ("garage+steel", "barred", "d6cbb1", "-", "8f7760", "ac"),
    "datong-portico": ("hall+home", "twin", "817d73", "visor", "574f48", "column"),
    "datong-green-wall": ("porch", "barred", "ccc0a4", "visor", "4b7659", "pots"),
    "dazhi-tea-bay": ("loading+loading+ivory", "metal", "313638", "-", "2b3133", "boards"),
    "zhongshan-white-pier": ("porch", "tile", "e1dfda", "-", "dad8d0", "column"),
    "jiazheng-tin": ("steel", "metal", "b5ad97", "visor", "817b6f", "posts"),
    "dazhi-green-siding": ("roller", "metal", "9eaca2", "visor", "728776", "meters"),
    "dinglin-lane-villa": ("garage", "loggia", "e1ded0", "-", "726353", "lamps"),
    "linan-low-shop": ("shop", "plain", "b7ab93", "visor", "928c79", "bench"),
    "ziqiang-porch": ("porch+grille", "tile", "d2be9d", "visor", "3f8265", "pots"),
    "linan-court-1": ("loading+hall", "glazed", "d4d1c8", "-", "484743", "forecourt+grate+meters"),
    "linan-court-2": ("garage+porch", "glazed", "d4d1c8", "-", "474646", "forecourt+pots"),
    "linan-court-3": ("loading+wood", "glazed", "d4d1c8", "-", "454849", "forecourt+ac"),
    "linan-court-4": ("steel+grille", "glazed", "d4d1c8", "-", "434345", "forecourt+meters"),
    "linan-court-5": ("grille+porch", "glazed", "d4d1c8", "-", "454547", "forecourt+grate"),
    "linan-court-6": ("half+hall", "glazed", "d4d1c8", "-", "4a4946", "forecourt+lamp"),
    "linan-court-7": ("porch+steel", "glazed", "d4d1c8", "-", "434345", "forecourt+pots+meters"),
    "linan-court-8": ("wood+garage", "glazed", "d4d1c8", "-", "404446", "forecourt+ac+lamp"),
    "linan-court-9": ("loading+gate", "glazed", "d4d1c8", "-", "494949", "forecourt+meters"),
    "linan-shutter": ("steel", "rail", "bdaa93", "visor", "5277a0", "ac"),
    "linan-side-shop": ("stall", "barred", "ba8877", "fascia", "ce8e8d", "stock"),
    "jianguo-blue-roller": ("blue", "metal", "a4b698", "visor", "838e86", "posts"),
    "dinglin-brick-yard": ("brick+siding", "gable", "995844", "visor", "4b4b43", "garden"),
    "dinglin-lane-shop": ("steel", "band", "826650", "visor", "5b5954", "meters"),
    "dazhong20-north-1": ("steel", "balcony", "dddace", "awning", "406995", "ac+meters"),
    "dazhong20-north-2": ("grille", "balcony", "dddace", "awning", "627c93", "couplets+pots"),
    "dazhong20-north-3": ("half", "balcony", "dddace", "awning", "4b8163", "garden"),
    "dazhong20-north-4": ("wood+steel", "balcony", "dddace", "awning", "81aa88", "meters"),
    "dazhong20-north-5": ("lattice", "balcony", "dddace", "-", "a7a699", "ac+pots"),
    "dazhong20-north-6": ("porch", "balcony", "dddace", "visor", "a5a79e", "grate+lamp"),
    "dazhong20-south-1": ("grille", "balcony", "e0dbcc", "-", "966748", "roundposts+meters"),
    "dazhong20-south-2": ("teal+steel", "balcony", "e0dbcc", "-", "966748", "roundposts+fire"),
    "dazhong20-south-3": ("wood+wall", "balcony", "e0dbcc", "-", "966748", "roundposts+couplets"),
    "dazhong20-south-4": ("home", "balcony", "e0dbcc", "-", "966748", "roundposts+lamp"),
    "dazhong20-south-5": ("grille+steel", "balcony", "e0dbcc", "-", "966748", "roundposts+ac"),
    "dazhong20-south-6": ("porch+home", "balcony", "e0dbcc", "-", "966748", "roundposts+garden"),
    "qianshan98-grey-1": ("wall+grille", "metal", "b7b8ac", "visor", "6d7878", "couplets+meters"),
    "qianshan98-grey-2": ("home", "metal", "c4bfb2", "visor", "727977", "pots"),
    "qianshan98-brick": ("brick+wood", "gable", "a35e4d", "-", "804b35", "couplets"),
    "jishan1148-shed": ("siding+steel", "metal", "a5a69d", "visor", "7f8381", "posts"),
    "jishan1148-brick-1": ("wood", "bowsill", "a35d48", "-", "984e3f", "column+tank"),
    "jishan1148-brick-2": ("wood+steel", "bowsill", "a35d48", "-", "984e3f", "column+lamp+meters"),
    "jishan1148-brick-3": ("hall", "bowsill", "a35d48", "-", "984e3f", "column+bench+pots"),
    "jishan1148-brick-4": ("glass+porch", "bowsill", "a35d48", "-", "984e3f", "column+couplets"),
    "jishan1148-east-1": ("steel+wall", "barred", "d9c18b", "visor", "525657", "meters"),
    "jishan1148-east-2": ("wood", "barred", "d9c18b", "visor", "525657", "couplets"),
    "jishan1148-east-3": ("glass", "barred", "d9c18b", "visor", "525657", "ac+lamp"),
    "qianshan122-teal": ("teal+wall+wood", "balcony", "e2d6bb", "-", "925e48", "porcelain+bench+pots"),
    "qianshan122-lattice": ("porch+wall", "balcony", "e2d6bb", "awning", "90bc91", "porcelain+couplets+grate+lamp"),
    "qianshan122-stripe": ("porch+home", "balcony", "e2d6bb", "stripe", "507e5b", "porcelain+pots"),
    "qianshan122-porch": ("wood", "balcony", "e2d6bb", "-", "925e48", "porcelain+couplets"),
    "qianshan122-stock": ("loading+grille", "balcony", "e2d6bb", "-", "925e48", "porcelain+stock+ac"),
    "jishan-west-shade": ("hall", "barred", "c0aa91", "awning", "a25144", "column"),
    "jishan-west-balcony": ("porch", "rail", "c0aa91", "awning", "aa523e", "ac"),
    "jishan-west-awning": ("garage", "barred", "c0aa91", "awning", "b35843", "pots"),
    "jishan-west-blade": ("glass", "band", "cac297", "visor", "413830", "blade+ac"),
    "jishan-west-frame": ("hall+glass", "band", "c6b9a1", "-", "9d8a70", "meters"),
    "jishan-west-return": ("porch", "balcony", "d4d1c3", "awning", "a55542", "posts"),
    "jishan-west-open": ("hall", "bayglass", "e0dbd2", "-", "8c877f", "ac"),
    "jishan-west-red": ("hall", "tile", "a15b4b", "-", "827865", "column+meters"),
    "jishan-west-tile": ("steel", "barred", "b0907b", "-", "8b8681", "ac"),
    "jishan-west-blue": ("porch+home", "band", "a18171", "awning", "426287", "pots"),
    "jishan-west-cream": ("porch", "tile", "c0b6a0", "-", "a19174", "column"),
    "jishan-west-bay": ("hall", "barred", "bab4a5", "-", "846554", "meters+ac"),
    "dazhong-square": ("porch+grille", "loggia", "e3e0d7", "visor", "759baf", "pots"),
    "anding124-bronze": ("wood", "balcony", "b6bca8", "awning", "9c473e", "couplets+meters"),
    "anding124-roll": ("roller", "balcony", "b6bca8", "-", "416656", "column+pots"),
    "anding124-grate": ("grille+steel", "balcony", "b6bca8", "visor", "8b9080", "meters"),
    "anding124-open": ("half", "balcony", "b6bca8", "-", "617566", "pots+ac"),
    "anding-red-eave": ("wall+wall+wall", "gable", "a25e48", "-", "a14a3a", "-"),
    "anding-red-return": ("wall+wall", "gable", "a25e48", "-", "a4493b", "-"),
    "xiaping-brick-vines": ("wall+grille", "rail", "c08a79", "-", "94634f", "garden"),
    "xiaping-brick-rail": ("porch+wall", "rail", "c08a79", "-", "94634f", "ironwork"),
    "anding-orange-hall": ("ivory+wall", "metal", "d39165", "-", "877568", "garden"),
    "anding-sheet-hall": ("roller", "metal", "dddfd9", "visor", "535654", "pots"),
    "anding-arcade": ("porch+steel", "balcony", "d7c7af", "visor", "9e917b", "ac+meters"),
    "daming-low-red": ("wall+brick+wall", "gable", "a68b6b", "-", "a64736", "garden"),
    "daming-frames": ("hall+grille", "balcony", "d8d6d0", "-", "83827e", "ac+meters"),
    "jishan-rear-garage": ("loading+carshade", "metal", "827c72", "-", "575657", "driveway"),
    "xinglong-rear-bays": ("hall+porch", "band", "e2cea3", "-", "c2b79c", "column+ac"),
    "jishan-board-gable": ("loading+hall", "gable", "a1a49c", "visor", "766f6f", "posts"),
    "jishan-board-entry": ("glass+glass", "band", "aba49b", "-", "8e7b69", "blade"),
    "jishan-low-tarpaulin": ("hall", "metal", "86827b", "awning", "71554a", "bench+pots"),
    "yanhe-sage-shade": ("blue", "cage", "827976", "awning", "467859", "meters"),
    "yanhe-slim-grille": ("grille", "cage", "d5bcb6", "-", "a69c8a", "ac+pots"),
    "yanhe-lane-garage": ("garage", "cage", "d4bfbc", "-", "686969", "perforations"),
    "yanhe-lane-hall": ("loading", "cage", "cbb6b0", "-", "777364", "ac+meters"),
    "yanhe-lane-court": ("half", "cage", "d6c6bd", "-", "918d84", "pots"),
    "yanhe-lane-meter": ("steel+wall", "cage", "847d77", "-", "8d7b76", "meters"),
    "yanhe-lane-pots": ("porch", "cage", "858180", "-", "9d8c7f", "ac+pots"),
    "zhongzheng-lantern": ("hall", "lattice", "c4b7a1", "-", "a09887", "column+lamp"),
    "zhongzheng-cream": ("ivory", "lattice", "c6baa8", "-", "b09e83", "column"),
    "zhongzheng-screen": ("porch", "lattice", "c5b8a6", "awning", "456a92", "grate"),
    "zhongzheng-couplets": ("grille", "lattice", "a35c4b", "-", "497967", "couplets+meters"),
    "zhongzheng-wood": ("wood+wood", "lattice", "c3b7a1", "-", "a09783", "column+pots"),
    "jishan-yard-gable": ("loading", "gable", "d2c9b8", "-", "8b8f88", "posts+gravel"),
    "heyu-wicket": ("porch", "balcony", "d8d2c5", "visor", "e4e4d9", "grate+column"),
    "heyu-iron": ("glass+roller", "balcony", "d8d2c5", "-", "3e4140", "meters"),
    "heyu-curtain": ("glass+home+half", "balcony", "d8d2c5", "-", "934937", "pots"),
    "heyu-silver": ("steel+steel+loading", "balcony", "d8d2c5", "-", "9c5a47", "ac+bench"),
    "heyu-pots": ("porch", "balcony", "d8d2c5", "-", "904e3c", "column+garden"),
    "heyu-sage": ("hall+glass", "balcony", "d8d2c5", "awning", "79a78e", "meters"),
    "heyu-shade": ("garage+wood", "balcony", "d8d2c5", "visor", "948c79", "column+couplets"),
    "heyu-hall": ("porch+steel", "balcony", "d8d2c5", "-", "92513c", "column+meters"),
    "heyu-gate": ("gate+hall", "balcony", "d8d2c5", "-", "935548", "pots+ac"),
    "heyu-roll": ("half+grille", "balcony", "d8d2c5", "-", "994f42", "column"),
    "heyu-work": ("loading", "balcony", "d0c8bb", "-", "934537", "bench+pots"),
    "heyu-facing-window": ("hall+glass", "balcony", "cfc9bb", "visor", "8e4736", "column+ac"),
    "heyu-facing-garage": ("steel+porch", "barred", "d1c5a9", "visor", "7b796e", "meters"),
    "dahe-white-lean": ("wall", "metal", "deddd4", "-", "9a5d4b", "pots"),
    "dahe-sheet-wall": ("siding", "blank", "dfcead", "-", "a45440", "ac"),
    "dahe-brick-pair": ("blue+blue", "barred", "b58169", "visor", "8b837a", "meters"),
    "hougou-teal": ("half", "arch", "d8d6cb", "grid", "628970", "meters"),
    "hougou-frost": ("porch+glass", "arch", "d1d1c9", "grid", "71726e", "ac"),
    "hougou-plant": ("hall", "arch", "d8d6cb", "visor", "87847c", "garden"),
    "hougou-clear": ("ivory+grille", "arch", "d8d6cb", "grid", "9ca098", "meters"),
    "hougou-gray": ("garage", "arch", "d8d6cb", "grid", "727c77", "pots+ac"),
    "hougou-dark": ("loading+wood", "arch", "d8d6cb", "visor", "798979", "pots+meters"),
    "hougou-veranda": ("porch+steel", "arch", "d8d6cb", "grid", "7f8684", "garden"),
    "hougou-shade": ("carshade+grille", "arch", "d8d6cb", "-", "696965", "meters"),
    "hougou-court": ("half+glass", "arch", "d8d6cb", "visor", "90918a", "pots"),
    "hougou-green": ("hall+gate", "arch", "d8d6cb", "grid", "618c76", "garden+ac"),
    "daxin-fins": ("grille+garage", "glazed", "87847f", "-", "45423d", "meters"),
    "daxin-porch": ("porch", "glazed", "827f7a", "-", "494544", "lamps"),
    "daxin-glass": ("half+home", "glazed", "898884", "-", "505251", "ac+meters"),
    "daxin-screen": ("garage", "glazed", "858480", "-", "414446", "lamps+perforations"),
    "daxin-black": ("garage", "glazed", "e2dfd6", "grid", "353837", "lamps"),
    "daxin-pair": ("garage+grille", "glazed", "e2dfd6", "grid", "363736", "couplets+meters"),
    "daxin-sage": ("wood+garage", "glazed", "e2dfd6", "visor", "4e7963", "couplets"),
    "daxin-meter": ("garage", "glazed", "e2dfd6", "grid", "3c3d3d", "perforations+meters"),
    "daxin-low": ("hall", "metal", "c6c2af", "visor", "82877e", "garden"),
    "daxin-gray": ("carshade+steel", "barred", "cbc9bc", "-", "888478", "meters"),
    "daxin-white": ("wood", "cage", "e2dfd6", "visor", "9e9d95", "couplets+garden"),
    "daxin-rust": ("porch", "cage", "e2dfd6", "visor", "9a6048", "grate+garden"),
    "daxin-blue": ("blue+grille", "rail", "d5c7b9", "visor", "627675", "pots+meters"),
    "daxin-bow": ("half+wood", "bowsill", "cd9d91", "visor", "836454", "pots+couplets"),
    "dahe-last": ("steel", "metal", "bdb4a3", "-", "767873", "-"),
    "dinglin-crop-gray": ("grille+steel", "barred", "d5bf96", "awning", "746d61", "garden+couplets"),
    "dinglin-crop-green": ("steel+half", "barred", "ccb795", "awning", "378568", "pots+meters"),
    "dinglin-cage-flat": ("glass+grille", "rail", "dcd9ca", "fascia", "b38872", "ac+pots"),
    "dinglin-court-south": ("grille+porch", "bowsill", "ede9da", "-", "b0aaa1", "couplets+ac"),
    "dinglin-court-north": ("porch+home", "bowsill", "ebe8df", "-", "a79e92", "column+pots"),
    "dinglin-florist": ("brick+glass", "metal", "ae634b", "visor", "b53d32", "pots+blade"),
    "dinglin-east-gray": ("siding", "gable", "939691", "-", "5e6262", "garden"),
    "dinglin-east-mint": ("wall+siding", "metal", "a4bbaa", "visor", "984b3d", "posts"),
    "caiyuan-passage": ("loading", "cage", "88847e", "-", "78746d", "column"),
    "caiyuan-pink-rollup": ("steel", "bowsill", "dfbab3", "-", "b33432", "ac+blade"),
    "caiyuan-green-stall": ("deli+workshop", "cage", "e2e3da", "awning", "3b9e62", "posts"),
    "caiyuan-white-porch": ("porch", "tile", "e5e2d7", "-", "93928b", "grate+couplets+column+ac"),
    "caiyuan-glass-house": ("glass", "rail", "ebe9e1", "-", "865639", "terracotta"),
    "zhongshan-old-1": ("teal+home+teal", "barred", "dac997", "visor", "aa4744", "couplets"),
    "zhongshan-old-2": ("workshop+steel", "band", "d7cca8", "awning", "be6562", "stock"),
    "zhongshan-old-3": ("loading+grille", "rail", "ddd6c3", "visor", "474847", "meters+pots"),
    "zhongshan-old-4": ("shop", "tile", "af7058", "visor", "a64d42", "stock"),
    "zhongshan-old-5": ("brick+home", "barred", "af7058", "visor", "a64d42", "terracotta"),
    "zhongshan-stair-flat": ("porch+wall", "twin", "dfc094", "visor", "8f5347", "column+garden"),
    "zhongzheng-brick-yard": ("hall+home+wall", "metal", "eae4d3", "visor", "aaa69a", "pots"),
    "datong-frame-open": ("porch+hall", "terrace", "e4e1d8", "-", "494743", "meters+lamp"),
    "xinhe-garage-flat": ("wall+loading", "twin", "e0d4bf", "visor", "655d53", "forecourt"),
    "zhongshan-orchard-flat": ("glass+porch", "twin", "e6e5df", "-", "535353", "lamps"),
    "jianguo-bend-1": ("grille+porch", "glazed", "e0ded6", "-", "4a4745", "lamp+meters"),
    "jianguo-bend-2": ("hall+garage", "glazed", "e0ded6", "-", "4a4745", "forecourt+meters"),
    "jianguo-bend-3": ("loading+hall", "glazed", "dbd7cb", "-", "494747", "forecourt+pots"),
    "jianguo-bend-4": ("steel+gate", "glazed", "dfded7", "-", "4a4745", "forecourt+ac"),
    "jianguo-bend-5": ("porch+loading", "glazed", "d9d6cc", "-", "4a4745", "forecourt+meters"),
    "jianguo-west-1": ("grille+hall", "glazed", "d1d0ca", "-", "434243", "forecourt+lamp"),
    "jianguo-west-2": ("loading+grille", "glazed", "d1d0ca", "-", "434243", "forecourt+posts"),
    "jianguo-west-3": ("hall+wall", "glazed", "d1d0ca", "-", "434243", "forecourt+meters"),
    "jianguo-north-1": ("gate+loading", "glazed", "e0ded9", "grid", "434648", "meters+ac"),
    "jianguo-north-2": ("wood+hall", "glazed", "e0ded9", "grid", "434648", "grate+pots"),
    "jianguo-court-1": ("wood+loading", "balcony", "d8d5cd", "-", "8c624a", "column+ac"),
    "jianguo-court-2": ("loading+wall", "balcony", "d8d5cd", "-", "8c624a", "column+ac"),
    "jianguo-court-3": ("wall+grille", "tile", "d19a93", "-", "9b766e", "meters+ac"),
    "jianguo-cycle-wall": ("wall+grille", "plain", "e1dfd6", "visor", "4a4843", "meters"),
    "jianguo-slate-entry": ("half+porch", "tile", "555761", "-", "424449", "lamps+pots"),
    "datong-frame-1": ("hall", "terrace", "dfdbcf", "-", "4a4543", "lamp"),
    "datong-frame-2": ("porch", "terrace", "dddacf", "-", "4b4643", "garden"),
    "datong-frame-3": ("porch", "terrace", "e5e2d9", "-", "4a4745", "couplets+lamp"),
    "datong-frame-4": ("hall", "terrace", "e2dfd7", "-", "464443", "couplets+pots"),
    "datong-white": ("gate+wood", "terrace", "e1ded7", "-", "51504d", "pots"),
}


FRONTS = {
    (2, 320): (),
    (13, 217): ("c298af2a",),
    (14, 149): (),
    (23, 316): ("67cc5dd3",),
    (26, 316): (),
    (28, 332): ("11102813",),
    (30, 55): ("eb4058de",),
    (32, 55): (),
    (40, 294): (),
    (45, 354): (),
    (64, 167): ("f17f570f",),
    (64, 347): ("4d695687",),
    (74, 224): ("6b480185", "1c406209"),
    (87, 151): ("1212dee1",),
    (88, 329): ("93807e7b", "88-329-"),
    (90, 204): (),
    (92, 17): ("c752d81e",),
    (98, 178): ("f0c0aa4c",),
    (99, 59): (),
    (99, 149): (),
    (99, 239): (),
    (99, 329): (),
    (102, 215): ("3954c591",),
    (107, 330): (),
    (113, 72): ("23adcdd8",),
    (121, 239): ("67b45485",),
    (127, 316): ("ea7ba84e",),
    (137, 191): (),
    (142, 28): ("b1a77664",),
    (142, 208): (),
    (144, 56): ("93f7a1a0",),
    (145, 327): (),
    (146, 148): ("e79225c1",),
    (146, 328): (),
    (148, 238): ("a3f661c8",),
    (152, 40): ("c76ace7a",),
    (153, 355): ("684cca61",),
    (158, 161): (),
    (159, 342): (),
    (163, 273): (),
    (165, 274): (),
    (166, 300): (),
    (168, 64): ("1f593e53",),
    (174, 43): (),
    (176, 174): (),
    (181, 46): ("0fa5c68a",),
    (187, 123): ("ab45a320",),
    (189, 47): (),
    (189, 137): (),
    (189, 317): (),
    (195, 2): (),
    (196, 77): ("46d126a4",),
    (203, 83): ("f1a480cf",),
    (208, 275): ("54c0e795",),
    (211, 95): ("ddbf179f",),
    (211, 275): (),
    (216, 15): ("8f597b77",),
    (224, 266): ("d19f4e75",),
    (231, 42): ("a37a9699",),
    (232, 218): (),
    (238, 168): ("33442dd2",),
    (238, 258): ("33442dd2",),
    (243, 46): (),
    (245, 44): (),
    (247, 133): ("4a5e0b2c",),
    (249, 345): ("0ab38dc7",),
}


STREET_ROWS = {
    41: (131, ("c7c091f4", "41-131-", "41-221-")),
    85: (208, ("240cf833",)),
    177: (31, ("a0e471b7", "923db512", "b8772829", "177-301-")),
    182: (316, ("b78b52f1", "182-46-")),
    221: (123, ("221-123-", "221-213-", "249b31f0")),
}


TEMPLE_APPROACH = {
    "19-329-(-175.872": (19, 329),
    "19-329-": (19, 59),
    "19-149-": (19, 149),
    "a1d4a829": (19, 59),
    "3831513f": (20, 57),
    "d02a6ee1": (20, 57),
    "20-327-": (20, 327),
    "20-147-": (20, 147),
    "3652b35b": (21, 60),
    "04c687fd": (21, 150),
    "21-150-": (21, 150),
    "21-330-": (21, 330),
    "136-327-": (136, 57),
    "136-147-": (136, 57),
    "991606d4": (136, 57),
    "18e6c28b": (136, 327),
    "6a24136d": (136, 147),
    "314bfec5": (136, 147),
    "fdc76a16": (34, 146),
    "34-236-(-163.702": (34, 236),
    "34-236-(-168.576": (34, 236),
    "34-236-": (34, 146),
    "a550bf15": (34, 56),
    "15d747de": (34, 236),
    "35-53-(-79.383": (35, 53),
    "35-53-": (35, 143),
    "35-233-": (35, 233),
    "f7ab5cb6": (35, 143),
    "37-57-": (37, 57),
    "37-237-": (37, 237),
    "61c3b498": (37, 147),
}


def measured_view(bay, marker, nodes):
    tags = bay["tags"]
    node, heading = marker
    approach = None
    if node in {19, 20, 21, 34, 35, 37, 136}:
        approach = next((v for prefix, v in TEMPLE_APPROACH.items() if tags["id"].startswith(prefix)), None)
        if not approach:
            return
        marker = approach
        node, heading = marker
    elif node in STREET_ROWS:
        heading, identifiers = STREET_ROWS[node]
        if not tags["id"].startswith(identifiers):
            return
        marker = node, heading
    elif marker not in FRONTS:
        return
    camera = nodes[node][1]
    position = (bay["center"] - camera) / complex(math.sin(math.radians(heading)), -math.cos(math.radians(heading)))
    if approach:
        if (marker == (20, 327) and position.imag < -7) or (marker == (20, 147) and position.imag > 7):
            return
        if marker in {(19, 59), (136, 57)} and not 0 < position.real < 15:
            return
        if marker == (19, 149) and abs(position.imag) > 8:
            return
        if marker in {(34, 146), (35, 143)} and position.real > 20:
            return
        if marker in {(34, 56), (34, 236)} and not bay["secondary"] and not tags["id"].startswith("34-236-"):
            return
        if marker in {(37, 57), (37, 237)} and abs(position.imag) > 7:
            return
        bay["elevation"] = marker
        bay["relative"] = position
        return
    if node in STREET_ROWS:
        if 0 < position.real <= 33 and abs(position.imag) < 11 and (bay["normal"] * (camera - bay["center"]).conjugate()).real > 0:
            bay["elevation"] = marker
            bay["relative"] = position
        return
    if node == 88 and (position.imag < -10 or (tags["id"].startswith("93807e7b") and bay["secondary"])):
        return
    if node == 153 and (tags["id"] != "684cca61-119a-46fa-9a00-e590487ede99-corner-2" or bay["index"] != 0):
        return
    if tags["id"].startswith("a3f661c8"):
        if not tags["id"].endswith("-corner-12"):
            return
    elif ("view" not in tags or bay["secondary"]) and not tags["id"].startswith(FRONTS[marker]):
        return
    if (node == 28 and position.real > 17) or (node == 245 and abs(position.imag) > 3.5):
        return
    if node == 247:
        if not tags["id"].startswith("4a5e0b2c") or bay["index"] >= 2:
            return
        bay["garage_apron"] = 5.0
        bay["elevation"] = marker
        bay["relative"] = position
        return
    if marker == (142, 208):
        if tags["id"].startswith("142-208-") and position.imag < 0 and tags["levels"] == 1:
            bay["elevation"] = marker
            bay["relative"] = position
        return
    if node not in {14, 99} and (position.real > (40 if marker == (189, 47) else 27) or position.real < 1 or (bay["normal"] * (camera - bay["center"]).conjugate()).real < .4):
        return
    if abs(position.imag) > position.real + .38 * bay["width"] and marker not in {(64, 167), (74, 224), (88, 329), (92, 17), (189, 317), (238, 258)}:
        return
    if (node in {2, 13, 14, 26, 28, 32, 35, 45, 64, 74, 87, 88, 90, 92, 98, 99, 121, 127, 137, 152, 159, 163, 168, 181, 196, 224, 232, 238}
            or marker in {(189, 317), (189, 47)}
            or abs(position.imag) <= bay["width"] * (1.25 if node in {107, 208, 245} else .92)):
        bay["elevation"] = marker
        bay["relative"] = position


def infill_profile(key, context, index):
    ground, upper, wall, cover, accent, detail = OBSERVED_INFILL.get(key, INFILL[context])
    if key.startswith("zhushan-south-tiles"):
        ground, upper, detail = "porch", "tile", "mesh"
    elif key == "yunlin-tiled-1":
        upper = "band"
    elif key == "yunlin-green":
        ground, upper, wall, accent = "hall", "barred", "748d80", "497867"
    elif key == "yunlin-pillars":
        ground, upper, wall, accent = "glass", "band", "e8e4da", "c3bfba"
    elif key.startswith("caiyuan-shutter-"):
        ground, upper, wall, detail = "ivory", "plain", "aaa6a1", "meters"
    elif key.startswith("guilin-creek-"):
        wall, accent = "d2c2a6", "50749b" if key.endswith("2") else "978672"
    elif key.startswith("yunlin-low-"):
        cover, accent = "awning", "408b88"
    elif key.startswith("zushi-food-"):
        wall = ("e2d6bc", "b2c0a0", "dedbc5")[int(key[-1])-1]
        upper, accent = "band", "54998d"
    elif key.startswith("zushi-low-"):
        accent = "697e8a"
    elif key.startswith("heng-shops-cream-"):
        ground, detail = (
            ("bins", "posts"), ("market+steel", "lamp"), ("stall", "stock+posts"),
            ("porch+shop", "pots"), ("deli", "bench"),
        )[int(key[-1])-1]
        upper, wall, cover, accent = "rail", "ddd4bb", "awning", "41668c"
    elif key.startswith("heng-shops-tile-"):
        wall, upper, cover, accent = "e2ded3", "tile", "fascia", "af4d4c"
    elif key.startswith("heng-market-yellow-"):
        ground, wall, cover, accent, detail = "market", "c9b796", "awning", "437e81", "column"
    elif key.startswith("heng-market-ochre-"):
        ground, wall, upper, cover = "porch", "b7a27b", "plain", "visor"
    elif key == "heng-market-brick":
        ground, wall, upper, accent, detail = "brick+home", "a26354", "gable", "a9563f", "-"
    elif key.startswith("jishan-hall-grid"):
        ground, upper, wall, accent, cover = "hall", "band", "d1d2ce", "86403a", "fascia"
    elif key.startswith("jishan-hall-olive"):
        ground, upper, wall, accent, cover = "hall", "rail", "a3a284", "d7d6c9", "visor"
    elif key.startswith("zhaode-bed"):
        ground, upper, wall, cover, accent = "glass", "plain", "e0ddcb", "visor", "b8b7a9"
    elif key == "zhaode-showroom":
        ground, upper, wall, cover, accent, detail = "hall", "metal", "86867e", "visor", "434749", "column"
    elif key == "xiaheng-shops-new":
        ground, wall, upper, cover, accent = "garage+porch", "e1e1de", "loggia", "fascia", "474746"
    elif key.startswith("xiaheng-shops-low-"):
        ground, cover, wall, accent, upper = "roller", "fascia", "aea997", "de8a43", "metal"
    elif key == "yuying-row-orange":
        ground, upper, accent = "siding", "gable", "ad6635"
    elif key.startswith("dingheng-row-barred-"):
        upper, wall, accent, cover = "barred", "d1cfc2", "507397", "awning"
    elif key == "dingheng-row-yellow":
        wall = "d6c492"
    elif key.startswith("jishan-arcade-green"):
        ground, wall, accent, cover, upper = "shop", "96a68e", "3d8167", "awning", "tile"
    elif key.startswith(("dazhong-shops-", "193-310-(-629.59")):
        ground, upper, wall, cover, accent = "roller", "band", "b5664b", "fascia", "695351"
    elif key.startswith("a4e6c178"):
        ground, upper, wall, accent = "porch", "twin", "d1c7ac", "aba18b"
    elif key == "zhongshan-metal":
        ground, upper, wall, cover, accent = "siding", "metal", "c4c3b9", "-", "949587"
    elif key.startswith("zhongshan-light"):
        ground, upper, wall = "hall", "tile", "dedacb"
    elif key.startswith("zhongshan-lane-colonnade"):
        ground, upper, wall, accent = "porch+hall", "tile", "dabfa2" if key.endswith(("1", "3")) else "b56f59", "98573f"
    elif key.startswith(("da4e9492", "3b816d8c")):
        upper, wall, cover, accent = "balcony", ("9cb7a8", "cd835d", "dfceae", "e1cb94")[index+(2 if key.startswith("3b816d8c") else 0)], "awning", "d8bf70"
    elif key == "xiaping-gray":
        ground, upper, wall, cover, accent = "home", "plain", "cdcac2", "visor", "a45347"
    elif key == "jishan-lane-dark":
        ground, upper, wall, cover, accent = "shop", "metal", "786e61", "visor", "4b4843"
    elif key.startswith("be8b0f8e"):
        ground, upper, wall, cover, accent = "siding", "gable", "d5d2bf", "fascia", "ac483e"
    elif key.startswith("jishan-lane-tile"):
        ground, upper, wall, cover = "porch+roller", "barred", "b66c55" if key.endswith(("2", "4")) else "e1c7a8", "visor"
    elif key.startswith(("guokeng-sheds-left", "guokeng-sheds-right")):
        ground, upper, wall, accent, cover = "roller", "metal", "dfd6be", "3d7286" if key.endswith(("1", "3")) else "487965", "visor"
    elif key == "guokeng-sheds-back":
        ground, upper, wall, cover = "hall", "plain", "d5c9ad", "-"
    elif key.startswith("7f53afc5"):
        ground, upper, wall, cover, accent = "glass", "plain", "d8cfb7", "fascia", "e7e2d2"
    elif key.startswith("8cf59e66"):
        ground, upper, wall, cover, accent = "porch", "metal", "d2be9f", "visor", "b29970"
    elif key.startswith(("c50b9dbb", "cd0e8917", "qianshan-junction-")):
        ground, upper, wall, cover, accent = "market", "metal", "ad8b71", "awning", "417296"
    elif key.startswith("a6953056"):
        ground, upper, wall, cover, accent = "hall", "metal", "969796", "visor", "757674"
    elif key.startswith("8a7b405d"):
        ground, wall = "grille", "ddd3bd"
    elif key == "caiyuan-row-white":
        wall, accent = "dcd8c6", "c1bcb3"
    elif key == "dali-glass":
        wall, ground, upper, accent = "b95141", "glass", "band", "89352e"
    elif key == "dali-peach":
        wall, ground, upper, accent = "d8a395", "garage+grille", "twin", "b5674b"
    elif key.startswith("dali-brown"):
        wall, upper, accent = "ae785f", "gable", "ad573d"
    elif key == "dazhong-row-tan":
        wall, upper, accent = "c9b18d", "gable", "91694a"
    elif key == "dayi-pink":
        wall, upper = "d3ada2", "balcony"
    elif key == "zhongzheng-houses-terrace":
        wall, cover, accent = "e6dabd", "awning", "4d908a"
    elif key.startswith("78c70880"):
        ground, upper, wall, cover, accent = "porch+grille", "tile", "dfd4b6", "fascia", "ad5641"
    elif key == "guokeng-blue":
        upper, wall, accent = "metal", "99b1b8", "819ca6"
    elif key.startswith(("6374798e", "dazhi-shops-gray")):
        ground, upper, wall = "garage", "rail", "b4b3af"
    elif key.startswith("dazhi-shops-brick"):
        ground, upper, accent = "brick+home", "gable", "995041"
    elif key == "dazhi-shops-slate":
        wall, upper, accent = "4d555b", "gable", "40484d"
    elif key == "dayong-lane-house":
        wall, ground, upper = "dcd5c2", "garage+porch", "barred"
    elif key.startswith("dazhong-lane-white"):
        wall, ground, accent = "dfded9", "hall", "55565a"
    elif key.startswith("dazhong-lane-old"):
        ground, upper, accent = "brick+home", "arch", "ded5be"
    elif key == "yimin-red":
        wall, cover, accent = "aa5147", "visor", "af6c58"
    elif key == "yimin-cream":
        wall = "ded4b8"
    elif key.startswith("380faa83"):
        wall, accent, cover, ground = "d1d5cc", "4b8985", "fascia", "glass"
    elif key.startswith(("jianguo-row-tile-", "jianguo-corner-tan")):
        wall, ground = "ccbaa1", "porch" if key.endswith("1") else "grille"
    elif key == "jianguo-corner-mint":
        wall, upper, accent = "99b1a1", "band", "4b8081"
    elif key == "jianguo-corner-garage":
        ground, wall, upper = "garage+porch", "b1afa7", "barred"
    elif key.startswith("cf895b9c"):
        ground, wall, accent, cover = "siding+ivory", "e5dbc3", "aaab9b", "visor"
    elif key.startswith("putou-shops-cream-"):
        wall = "d9d1bb"
    elif key == "putou-shops-red":
        ground, wall = "brick+workshop", "a2654f"
    elif key.startswith("putou-arcade-pastel-"):
        ground, upper, wall = "glass", "band", "ddd4c5"
    elif key.startswith("21dcb175"):
        wall, accent, upper = "848a79", "acafa5", "barred"
    elif key.startswith(("6c63b4b2", "dingheng-shops-cream", "dingheng-shops-market")):
        upper, wall, cover, accent = "tile", "d4c4a8", "awning", "4b7299"
    elif key.startswith(("b5cc3838", "dingheng-shops-brick")):
        upper, wall, cover, accent = "tile", "ac6c56", "awning", "395a8a"
    elif key.startswith("yuying-arcade-white-"):
        wall, upper = "dcd2ba", "barred" if key.endswith("1") else "rail"
    elif key.startswith("439b15cc"):
        accent, ground = ("446599", "roller") if index == 2 else ("97a678", "siding")
        wall, upper, cover = "cacf9c", "blank", "-"
    elif key.startswith("b044c077"):
        ground, wall, upper, accent = "siding", "a4b197", "gable", "799279"
    elif key.startswith("zhushan-arcade-glass-"):
        ground, upper, wall, accent = "hall", "band", "c8c3ae", "705950"
    elif key.startswith("e5c298a0"):
        ground, cover, wall, accent = "porch+shop", "fascia", "bca98e", "e6dcc5"
    elif key.startswith("2b9d6cd7"):
        ground, upper, wall, accent = "hall", "tile", "e1cda2", "bc8e81"
    elif key.startswith("zushi-row-pink-"):
        upper, wall, cover, accent = "bow", "c79e91", "awning", "416d96"
    elif key == "zushi-row-rear":
        ground, upper, wall, cover = "siding", "blank", "e5d7a8", "-"
    elif key in {"zushi-row-green", "jishan-workshops-green"}:
        ground, upper, wall, accent = "workshop", "metal", "798a72", "657361"
    elif key == "dazhi-factory-hall":
        ground, upper, wall, accent = "hall+hall", "metal", "484f55", "38444a"
    elif key.startswith("dazhi-factory-salmon"):
        ground, upper, wall, accent = "porch", "rail", "cd9e8d", "9b7360"
    elif key.startswith("qianshan-row-"):
        upper, wall, accent = "plain", "ded6bf", "a69b84"
    elif key.startswith("jishan-workshops-tiles"):
        ground, wall, detail = "hall", "d7cfbd", "column"
    elif key.startswith("daming-row-"):
        ground, wall, upper = "hall", "c6a57d" if "mustard" in key else "e7dfd1", "barred"
    elif key.startswith("zhushan-brick-"):
        wall, cover, accent = "dad5ba", "visor", "87a493"
    elif key.startswith("darong-cream"):
        ground, wall, cover = "roller", "ded1b7", "visor"
    elif key.startswith("darong-homes-"):
        ground, wall = "gate", ("ae7968", "bcb7b1", "e4e1da")[int(key[-1])-1]
    elif key == "zhongzheng-court-red":
        ground, upper, accent = "hall", "band", "458282"
    elif key == "zhongzheng-court-garden":
        wall, accent = "974f3f", "8c4937"
    elif key.startswith("yuying-tile-"):
        ground, wall = "garage", "ddd6c1" if "white" in key else "928f8a"
    elif key.startswith("dayi-lane-cream"):
        ground, upper, wall = "home", "barred", "d1c7ab"
    elif key == "dayi-lane-pair":
        wall, upper = "dbceb5", "bow"
    elif key.startswith("zhushan-row-"):
        ground, wall = "roller", "936955" if "brown" in key else "d9cfbd"
    return dict(ground=ground, upper=upper, wall=wall, cover=cover, accent=accent, detail=detail)


def draw_elevation(bay, panel, shelf, block, polygon, post, disc):
    tags = bay["tags"]
    layers = tags["levels"]
    height = tags["estimated_height_m"]
    width = bay["width"]
    right = width / 2
    left = -right
    back = -min(1.24, bay["depth"] * .39)
    apron = min(.55, bay["clearance"] * .44)
    concrete = "c3b8a6"
    charcoal = "323337"
    white = "e3dfd2"
    steel = "9c9b92"
    dark = "4b4540"
    bay["metal_roof"] = False

    def x(fraction):
        return left + width * fraction

    def opening(color, ceiling, columns=(), pier=.18, inner="2d2928", arcade=False):
        bay["wall_color"] = color
        panel(left, right, 0, height, back, inner, False)
        shelf(left, right, back, .035, .065, "8f8882", False)
        shelf(left, right, .025, back, ceiling, "756d62", False)
        panel(left, right, ceiling, height, 0, color, False)
        for center in (left + pier / 2, right - pier / 2, *columns):
            edge = center - pier / 2
            block(edge, edge + pier, .04, ceiling, -pier * 1.47 if arcade else back, .025, color, False)
            if arcade:
                block(edge, edge + pier, .07, ceiling, back, back + .16, color)
                panel(edge, edge + pier, .07, .52, .053, "756354")
                for y in (.54, 1.13, 1.72, 2.31):
                    panel(edge, edge + pier, y, y + .027, .048, "927e69")
        panel(left, right, .01, .07, .036, "716e67")
        panel(left, right, ceiling, ceiling + .095, .019, "827e75")

    def window(a, b, bottom, cap, depth, panes=3, glass="53646a", frame="c3bdb0", bars=False):
        panel(a, b, bottom, cap, depth, glass, False)
        panel(a, b, cap - .14, cap, depth + .02, "33383a")
        panel(a, b, cap - .37, cap - .314, depth + .04, frame)
        panel(a, b, bottom, bottom + .06, depth + .04, frame)
        for i in range(panes + 1):
            post(a + (b - a) * i / panes, bottom, cap, depth + .05, frame, .062)
        if bars:
            count = max(4, round((b - a) * 4))
            for i in range(1, count):
                post(a + (b - a) * i / count, bottom, cap, depth + .11, "a9a696", .032)
            for y in (bottom + .28, bottom + (cap - bottom) * .58):
                panel(a, b, y, y + .048, depth + .13, frame)

    def storeys(base, sections, bars=False, balcony=False):
        if layers == 1:
            return
        step = (height - base) / (layers - 1)
        for k in range(layers - 1):
            y = base + step * k
            for a, b in sections:
                window(x(a), x(b), y + step * .27, y + step * .85, .038, bars=bars)
            if balcony:
                block(left, right, y + .12, y + .63, 0, .46, bay["wall_color"])
                panel(left, right, y + .59, y + .73, .48, white)
                for t in range(10):
                    post(x(t / 9), y + .68, y + .99, .49, steel, .044)
                panel(left, right, y + .98, y + 1.055, .50, steel)
            else:
                block(left, right, y + .01, y + .16, 0, .155, concrete)

    def shutter(a, b, y, color, ribs, depth, bottom=.11, lower=None, join=.28):
        panel(a, b, bottom, y, depth, color, False)
        split = bottom + (y - bottom) * join
        if lower:
            panel(a, b, bottom, split, depth + .02, lower, False)
        n = max(10, round((y - bottom) * 9))
        for i in range(1, n):
            cy = bottom + (y - bottom) * i / n
            panel(a, b, cy, cy + .024, depth + .041, ribs)
        for u in (a, b):
            post(u, bottom, y, depth + .06, steel, .095)
        panel(a, b, bottom, bottom + .074, depth + .06, "696860")
        block(a, b, y, y + .19, depth, depth + .17, dark)

    def shade(a, b, start, end, reach, color, edge=None, stripe=None):
        count = 16 if stripe else 1
        for i in range(count):
            l = a + (b - a) * i / count
            r = a + (b - a) * (i + 1) / count
            tint = stripe if i % 2 else color
            shelf(l, r, -.06, reach, start, tint, False, end - start)
            panel(l, r, end - .21, end, reach, tint, False)
        if edge:
            n = max(6, round((b - a) / .46))
            for i in range(n):
                l = a + i * (b - a) / n
                r = a + (i + 1) * (b - a) / n
                for color_at, z, drop in ((edge, reach, .01), (color, reach + .017, .043)):
                    y = end - .228 + drop
                    polygon([(l, y, z), (l + .093, y - .112, z), (r - .093, y - .112, z), (r, y, z)], color_at)
        for p in (a + .12, b - .12):
            polygon([(p, start - .74, .02), (p, start - .67, .02), (p, end, reach), (p, end - .059, reach)], "706860")

    def arched_canopy(start, span, back, reach, eave, rise, sheet, trim):
        for k in range(8):
            a = start + span * k / 8
            b = a + span / 8
            y = eave + math.sin(k * math.pi / 8) * rise
            top = eave + math.sin((k + 1) * math.pi / 8) * rise
            color = sheet if sheet else "393a40" if k in {2, 3, 4} else "303137"
            polygon([(a, y, back), (a, y, reach), (b, top, reach), (b, top, back)], color)
            polygon([(a, y, reach), (a, y - .093, reach), (b, top - .093, reach), (b, top, reach)], trim)
            if sheet:
                shelf(a - .018, a + .018, back, reach, y - .016, "776e60")

    def condenser(u, y, z=0):
        block(u - .46, u + .46, y, y + .62, z, z + .35, "cac4ba")
        disc(u - .11, y + .32, z + .38, .25, "595859")
        for k in range(5):
            panel(u - .35, u + .13, y + .115 + k * .10, y + .143 + k * .10, z + .4, steel)
        post(u + .33, y + .07, y + .54, z + .38, "b3aa97", .074)

    def plants(u, v, scale=1, form="agave"):
        if form == "shrub":
            block(u - .21, u + .21, .07, .38, v - .22, v + .19, "6b6860")
            block(u - .24, u + .24, .34, .41, v - .25, v + .22, "959286")
            top = .59 + scale * .45
            post(u, .39, top, v, "63513d", .069)
            for i, color in enumerate(("405e3e", "527244", "608344", "456239", "718f48")):
                theta = i * math.tau / 5
                p = u + .17 * math.cos(theta) * scale
                q = top + .2 * math.sin(theta) * scale
                for z in (-.1, .1):
                    polygon([(p - .18, q, v), (p, q + .2, v + z), (p + .18, q, v), (p, q - .2, v - z)], color)
            return
        if form == "flowers":
            block(u - .34, u + .34, .07, .26, v - .17, v + .11, "cac1a8")
            block(u - .36, u + .36, .22, .3, v - .19, v + .13, "aca996")
            for j in range(5):
                p = u - .258 + j * .129
                y = .26 + (.23 + .12 * (j % 2)) * scale
                polygon([(p - .069, .29, v), (p - .13, y, v - .08),
                         (p + .11, y - .09, v + .071), (p + .061, .29, v)], "507142" if j % 2 else "718548")
                disc(p, y - .027, v + .04, .052, "c74948" if j % 2 else "eab673")
            return
        block(u - .22 * scale, u + .22 * scale, .075, .45 * scale, v - .24, v + .11, "934c33")
        block(u - .26 * scale, u + .26 * scale, .4 * scale, .51 * scale, v - .28, v + .14, "b36f4c")
        for k, tint in enumerate(("627738", "436237", "738e49", "50692e", "395633", "7a9340")):
            angle = k * 1.0472
            c, s = math.cos(angle), math.sin(angle)
            polygon([(u, .48 * scale, v), (u + .18 * s * scale, .78 * scale, v + .1 * c),
                     (u + .49 * c * scale, (.94 + .12 * (k % 3)) * scale, v + .31 * s),
                     (u - .21 * s * scale, .79 * scale, v - .16 * c)], tint)

    def goods(a, b, y, z, tiers, count, colors):
        for j in range(tiers):
            bottom = y + .38 * j
            shelf(a, b, z - .32, z, bottom, "ab8a62")
            panel(a, b, bottom - .062, bottom, z, "bb9a72")
            for k in range(count):
                u = a + (b - a) * k / count
                size = (b - a) / count
                h = bottom + .18 + .052 * ((k + 2 * j) % 4)
                panel(u + .022, u + size - .022, bottom, h, z - .08, colors[(k + j * 3) % len(colors)])
        for u in (a, b):
            post(u, y - .23, y + .38 * tiers, z + .024, dark, .05)

    def pitched_eave(a, b, y, reach, drop, roof, frame, strips=4):
        shelf(a, b, -.03, reach, y, roof, False, -drop)
        panel(a, b, y - drop - .14, y - drop + .02, reach, frame, False)
        for i in range(strips + 1):
            p = a + .055 + (b - a - .11) * i / strips
            shelf(p - .04, p + .04, 0, reach, y + .009, frame, tilt=-drop)
            polygon([(p, y - .02, .02), (p, y - .12, .02), (p, y - drop - .11, reach), (p, y - drop - .04, reach)], frame)
        for t in (.28, .81):
            panel(a, b, y - t * drop - .11, y - t * drop - .045, reach * t, frame)
        for u in (a + .14, b - .14):
            polygon([(u, y - .73, .03), (u, y - .63, .03), (u, y - drop - .10, reach - .13), (u, y - drop - .19, reach - .13)], frame)

    def grid_eave(y, v, color):
        for j in range(9):
            u = x(.07 + j * .107)
            shelf(u - .032, u + .032, .06, v, y, color)
        for j in range(5):
            shelf(x(.07), x(.93), v * j / 4, v * j / 4 + .058, y + .015, color)
        panel(x(.07), x(.93), y - .077, y + .025, v + .06, color)

    def blade(u, depth, low, high, color, trim, round_panel=False):
        radius = (high - low) / 2

        def rim(t, r):
            return edge, low + radius + r * math.cos(t), depth - radius + r * math.sin(t)

        for y in (low + .12, high - .18):
            shelf(u - .045, u + .045, .01, depth - .1, y, "514e49")
        if "elevation" in bay and bay["elevation"][0] in {20, 21, 136}:
            reach = depth - radius if round_panel else depth - .16
            for y, sign in ((low + .12, 1), (high - .18, -1)):
                block(u - .086, u + .086, y - .19, y + .19, .02, .114, "595750")
                for side in (-1, 1):
                    p = u + side * .05
                    polygon([(p, y - .026, .034), (p, y + .026, .034), (p, y + .026, reach), (p, y - .026, reach)], "5f5951")
                    polygon([(p, y + .32 * sign, .108), (p, y + .388 * sign, .108),
                             (p, y + .065 * sign, reach * .53), (p, y, reach * .53)], "605f5a")
            if not round_panel:
                for edge in (u - .106, u + .106):
                    for z in (.245, depth - .055):
                        polygon([(edge, low + .01, z), (edge, low + .01, z + .038),
                                 (edge, high - .01, z + .038), (edge, high - .01, z)], "e3d5b6")
                    for y in (low + .105, low + .49, high - .16):
                        polygon([(edge, y, .279), (edge, y + .037, .279), (edge, y + .037, depth - .07),
                                 (edge, y, depth - .07)], "e1ce9b")
                shelf(u - .093, u + .093, .18, depth + .03, high + .011, "766f61")
                shelf(u - .093, u + .093, .18, depth + .03, low - .011, "615c57")
        for sign in (-1, 1):
            edge = u + sign * .08
            if round_panel:
                for k in range(16):
                    a, b = k * math.pi / 8, (k + 1) * math.pi / 8
                    polygon([rim(a, 0), rim(a, radius - .064), rim(b, radius - .064)], color)
                    polygon([rim(a, radius - .064), rim(b, radius - .064), rim(b, radius), rim(a, radius)], trim)
                    if sign == 1:
                        points = [rim(a, radius), rim(b, radius)]
                        polygon(points + [(u - .08, y, z) for _, y, z in reversed(points)], trim)
            else:
                polygon([(edge, low, .22), (edge, high, .22), (edge, high, depth), (edge, low, depth)], trim)
                edge += sign * .016
                polygon([(edge, low + .062, .28), (edge, high - .062, .28), (edge, high - .062, depth - .064), (edge, low + .062, depth - .064)], color)
        if not round_panel:
            panel(u - .08, u + .08, low, high, depth, trim)

    def clothing_rail(a, b, z, colors, jeans=False):
        cap = 1.96 if jeans else 1.87
        panel(a, b, cap, cap + .043, z, steel)
        for p in (a, b):
            block(p - .023, p + .023, .11, cap + .046, z - .022, z + .022, steel)
            shelf(p - .056, p + .056, z - .308, z + .308, .123, "585555")
            for q in (z - .262, z + .262):
                disc(p, .115, q, .045, "343235")
        for k, tone in enumerate(colors):
            p = a + (k + .5) * (b - a) / len(colors)
            shoulder = cap - .215 - .043 * (k % 2)
            bottom = .52 + .067 * (k % 3)
            post(p, shoulder - .01, cap, z, "a9a49c", .023)
            if jeans:
                panel(p - .19, p + .19, shoulder - .28, shoulder, z + .09, tone)
                panel(p - .17, p + .17, shoulder - .046, shoulder, z + .12, "756c5e")
                for s in (-1, 1):
                    u = p + s * .104
                    polygon([(u - .085, bottom, z + .17), (u - .079, shoulder - .23, z + .11),
                             (u + .079, shoulder - .23, z + .11), (u + .085, bottom + .015, z + .22)], tone)
                    panel(u - .08, u + .08, bottom, bottom + .034, z + .235, "879497")
            else:
                lean = .115 if k % 2 else -.103
                polygon([(p - lean, bottom, z - .218), (p - lean, shoulder - .04, z - .222),
                         (p + lean, shoulder - .04, z + .222), (p + lean, bottom + .017, z + .22)], tone)
                polygon([(p - lean, shoulder - .05, z - .222), (p, shoulder + .114, z),
                         (p + lean, shoulder - .05, z + .222)], tone)
                for s in (-1, 1):
                    y = shoulder - .34
                    polygon([(p + s * lean, shoulder - .03, z + s * .211), (p + s * lean, shoulder - .08, z + s * .29),
                             (p + s * lean + .015, y, z + s * .34), (p + s * lean + .015, y - .04, z + s * .25)], tone)
                panel(p + lean - .027, p + lean + .028, bottom + .025, shoulder - .04, z + .228, tone)

    def folding_grille(a, b, base, top, z):
        count = max(4, round((b - a) / .27))
        for y in (base, top - .05):
            panel(a, b, y, y + .05, z, "c5c2b6")
        for k in range(count):
            l = a + (b - a) * k / count
            r = a + (b - a) * (k + 1) / count
            post(l, base, top, z, "b6b1a2", .036)
            for row in range(2):
                y = base + (top - base) * row / 2
                cap = y + (top - base) * .5
                polygon([(l, y, z + .015), (l + .042, y, z + .015), (r, cap, z + .015), (r - .042, cap, z + .015)], "dddcd1")
                polygon([(r, y, z + .025), (r - .042, y, z + .025), (l, cap, z + .025), (l + .042, cap, z + .025)], "93928b")
        post(b, base, top, z, "bebeb6", .045)

    if tags.get("context") in INFILL:
        bay["roof_color"] = "89857c"
        bay["front_detail"] = infill_profile(tags["id"], tags["context"], bay["index"])
    elif "context" in tags:
        bay["roof_color"] = "89857c"
        key = tags["id"]
        number = bay["index"]
        context = tags["context"]
        if context in CURVED_CORNERS:
            arched = context in {"zushi-pink", "jianguo-round"}
            tile, band, glass, tint = CURVED_CORNERS[context]
            bay["wall_color"] = tile
            panel(left, right, 0, height, 0, tile, False)
            curved = tags.get("curved", False)
            if curved:
                panel(left, right, .18, 2.76, .018, "464340", False)
                post(left+.015, .16, 2.76, .044, steel, .04)
            elif context != "zushi-red":
                window(left+.19, right-.19, .18, 2.8, .018, max(3, round(width/1.02)), "38494a", "b4ad9d")
                block(left+.33, right-.34, .06, .57, .04, .18, "937762")
                for u in (.09, .92):
                    post(x(u), .12, 2.89, .18, "e7d8b5", .21)
            else:
                shutter(left+.16, right-.16, 2.74, "426f90", "31526d", .03)
            panel(left, right, 2.78, 3.42, .04, band, False)
            for k in range(1, layers):
                y = k*3.2
                panel(left, right, y+.064, y+.37, .061, band, False)
                panel(left, right, y+.38, y+.46, .044, "e7d7bd")
                a, b = y+.84, y+2.31
                if arched and not curved:
                    panes = max(2, round(width / 1.98))
                    for j in range(panes):
                        u = left + (j+.5)*width/panes
                        rx = width/panes*.395
                        panel(u-rx, u+rx, a, b, .032, glass, False)
                        for i in range(8):
                            v, w = (math.pi*s/8 for s in (i, i+1))
                            polygon([(u+rx*math.cos(t), b+.49*math.sin(t), .032) for t in (v, w)] + [(u, b, .032)], glass)
                        post(u, a, b+.46, .067, "928473", .043)
                        panel(u-rx, u+rx, b-.06, b, .07, "c6b497")
                else:
                    panel(left, right, a, b+.31, .035, glass, False)
                    for i in range(max(1, round(width/.91))):
                        post(left+i*width/max(1, round(width/.91)), a, b+.31, .06, white, .051)
                panel(left, right, a-.14, a, .072, "ebc894" if arched else "a44b36")
                if not curved:
                    for i in range(5):
                        panel(left, right, y+.48+i*.064, y+.5+i*.064, .042, "af8b75")
            panel(left, right, height-.31, height, .056, band)
            reach = min(.61, bay["clearance"]-.105)
            if not curved:
                shade(left, right, 3.02, 2.77, reach, tint)
            else:
                shelf(left-.132, right+.132, .012, reach, 3.02, tint, tilt=-.25)
                panel(left-.13, right+.13, 2.59, 2.77, reach, tint)
        elif context in {"zushi-passage", "zushi-arcade", "zushi-awning", "zushi-stall"}:
            shop = context in {"zushi-passage", "zushi-arcade"}
            wall = {"zushi-passage": "c99a8a", "zushi-arcade": "c3ad8e", "zushi-awning": "cbc9ba", "zushi-stall": "a69a87"}[context]
            back = -min(bay["depth"]*.43, 1.82 if shop else 1.12)
            opening(wall, 3.27, (x(.64),) if shop else (), pier=.195)
            if shop:
                window(x(.064), x(.61), .12, 2.78, back+.08, 3, "364143", "b1aaa0", context=="zushi-arcade")
                window(x(.68), x(.94), .12, 2.71, back+.11, 2, "485551", "8d8f89")
                shelf(x(.21), x(.52), -.84, -.71, 3.17, "e9dfb4")
                block(x(.08), x(.41), .064, .52, back+.18, back+.61, "7e725f")
                panel(x(.08), x(.41), .45, .55, back+.63, "c6b89a")
                storeys(3.26, ((.08, .45), (.55, .92)), bars=True)
                for j in range(16):
                    for u in (left, right-.19):
                        panel(u, u+.19, .21+j*.17, .23+j*.17, .052, "8f7255")
                panel(left, right, 2.94, 3.42, .07, "8b5f49")
            else:
                window(x(.055), x(.945), .16, 2.67, back+.062, 5, "3a3c3b", steel)
                for i in range(round(width/.21)):
                    u = left+i*.21
                    panel(u, u+.032, 2.93, 3.55, .046, "868479")
            span = min(1.24, bay["clearance"]-.105)
            accent = "795944" if context == "zushi-passage" else "508362"
            if context == "zushi-stall":
                accent = "a44539" if key.endswith("-2") or key.startswith("a275") else "446851"
                block(x(.12), x(.86), .09, .94, back+.46, .026, "715343")
                goods(x(.14), x(.72), .94, -.04, 2, 6, ("a97a45", "c4bb77", "774f32"))
            else:
                plants(x(.13), -.13, .98)
            shade(left, right, 3.03, 2.67, span, accent, "dfd4bf")
            for u in (left+.08, right-.08):
                post(u, .09, 2.68, span-.07, "70614e", .061)
        elif context == "zushi-canopy":
            opening("b2a795", 3.27, pier=.14)
            window(x(.061), x(.94), .14, 2.87, back+.097, 4, "464642", "a1907f")
            block(x(.05), x(.56), .12, .92, back+.16, -.18, "796248")
            goods(x(.1), x(.51), .96, -.34, 2, 4, ("ad7b47", "caab73", "ae5641"))
            reach = min(bay["clearance"]-.1, 1.61)
            tone = "456b85" if key.startswith("yunlin-") else "8d8e77"
            for i in range(5):
                a, b = i*math.pi/10, (i+1)*math.pi/10
                polygon([(edge, 2.65+.68*math.cos(t), reach*math.sin(t)) for edge,t in
                         ((left,a), (right,a), (right,b), (left,b))], tone)
            panel(left, right, 2.41, 2.65, reach, tone)
            for u in (left+.13, right-.13):
                post(u, .12, 2.53, reach-.08, steel)
        elif context == "yunlin-market":
            opening("a4563f", 3.41, pier=.33)
            window(x(.04), x(.96), .09, 2.84, back+.09, 6, "4c4942", "938675")
            storeys(3.41, ((.12,.38),(.62,.88)), bars=True)
            for i in range(32):
                y = 3.43+i*.18
                panel(left, right, y, y+.022, .016, "b77e66")
            shade(left, right, 3.28, 2.91, min(1.43, bay["clearance"]-.09), "708061")
            bay["metal_roof"] = True
            bay["roof_color"] = "9bb5a1"
        elif context == "caiyuan-grille":
            back = -min(1.41, bay["depth"]*.38)
            opening("c3bfb0", 3.28, (.12,), pier=.217)
            for a, b in ((left+.18, -.09), (.32, right-.18)):
                window(a, b, .19, 2.71, back+.087, 4, "416763", "9daa99")
                panel(a, b, .16, .64, back+.147, "356356")
            storeys(3.28, ((.04, .48), (.52, .96)), bars=True, balcony=True)
            panel(left, right, 2.87, 3.32, .11, "a99980")
            for i in range(24):
                post(x((i+.51)/24), 3.85, 6.17, .521, "e3ddd0", .031)
            condenser(x(.81), 6.91)
        elif context == "caiyuan-brick":
            back = -min(2.48, bay["depth"]*.38)
            opening("9c5847", 3.41, (x(.3),), pier=.34)
            window(left+.21, right-.21, .06, 2.91, back+.12, 5, "3d3835", "8b7b64")
            storeys(3.42, ((.06, .32), (.38, .73), (.79, .94)), bars=True)
            for u in (left+.15, x(.3), right-.17):
                block(u-.16, u+.16, .06, 3.51, .027, .208, "cb784e")
                for i in range(15):
                    panel(u-.16, u+.16, .19+i*.21, .208+i*.21, .215, "994b37")
            for y in (4.02, 7.19):
                shelf(x(.36), x(.76), .04, .48, y, steel, tilt=-.09)
                for i in range(14):
                    post(x(.37+i*.029), y-.09, y+2.11, .482, "a9a690", .031)
        elif context == "xinglong-frame":
            back = -1.61
            opening("989b98", 3.35, pier=.36)
            window(x(.07), x(.88), .09, 3.09, back+.05, 6, "34393b", "555347")
            block(x(.06), x(.49), 3.17, height, .066, .51, "4b5050")
            for k in range(1, layers):
                y=k*3.22
                window(x(.09), x(.43), y+.91, y+2.43, .53, 3, "323e41", "747775")
                window(x(.54), x(.76), y+.68, y+2.43, .06, 3, "556a6b", "dfddd3")
            window(x(.79), x(.89), .52, height-.11, .13, 2, "42786e", "777878")
            for u in (.08, .49, .94):
                post(x(u), height, height+1.66, .22, "5b605f", .119)
            for y in (height+.06, height+1.53):
                block(left, right, y, y+.14, .04, .38, "444846")
        elif context == "yunlin-pink":
            opening("c69485", 3.21, pier=.29)
            window(left+.19, right-.19, .14, 2.79, back+.13, 5, "3d4746", steel)
            storeys(3.21, ((.07, .25), (.41, .59), (.75, .93)), bars=True)
            for k in range(1, layers):
                y = k*3.2
                for j in range(7):
                    panel(left, right, y+.16+j*.084, y+.172+j*.084, .037, "995c51")
            block(left, right, height-.35, height+.14, .005, .139, "caa391")
        elif context == "zhushan-east":
            if key.startswith("ca7b9341"):
                variant = number
            else:
                variant = {
                    "zhushan-arcade-left-1": 4,
                    "zhushan-arcade-left-2": 5,
                    "35214081-ad34-4154-a52a-7a35cb748c72": 6,
                    "zhushan-arcade-right-1": 7,
                    "zhushan-arcade-right-2": 8,
                    "45afdbe2-1d7b-4bdd-b452-1156fff824c4": 9,
                    "zhushan-arcade-right-3": 10,
                }[key]
            wall = ("c9bdac", "c6b39c", "c7b19a", "c6b39c", "ab7664", "ccbeab",
                    "c89e86", "a76654", "d5cbbc", "b58567", "d5c3a7")[variant]
            band = "974d3c" if variant in {0, 2, 4, 6, 7, 9} else "91785e"
            bay["wall_color"] = wall
            ceiling = 3.42
            back = -min(2.04, bay["depth"] * .46)
            panel(left, right, .03, ceiling, back, "332e2b", False)
            panel(left, right, ceiling, height, 0, wall, False)
            shelf(left, right, back, .046, .079, "938779", False)
            shelf(left, right, back, .046, ceiling, "7f766b", False)
            for u in (left + .16, right - .16):
                block(u - .16, u + .16, .07, ceiling, -.42, .086, wall, False)
                panel(u - .16, u + .16, .08, .55, .106, "72645b")
                for y in (.68, 1.13, 1.58, 2.03, 2.48, 2.93):
                    panel(u - .16, u + .16, y, y + .019, .107, band)
            block(left, right, ceiling - .21, ceiling + .11, -.4, .13, band, False)
            shelf(x(.25), x(.75), -.86, -.71, ceiling - .04, "eee5cf")
            if variant == 3:
                shutter(left + .2, right - .2, 2.76, "98938a", "6a645b", back + .084)
            else:
                a, b = x(.045), x(.955)
                window(a, b, .14, 2.73, back + .027, max(2, round(width / 1.13)), "414141", "a4988d")
                pivot = x(.61 if variant % 2 else .28)
                panel(pivot - .67, pivot + .67, .14, 2.24, back + .109, "282827")
                for u in (pivot - .67, pivot, pivot + .67):
                    post(u, .14, 2.26, back + .13, steel, .042)
                panel(pivot - .69, pivot + .69, 2.22, 2.28, back + .13, steel)
                for u in (pivot - .067, pivot + .067):
                    post(u, .85, 1.17, back + .18, "c3ad8d", .033)
                panel(a, b, 2.75, 3.12, back + .12, band)
                if variant in {0, 6, 8}:
                    goods(x(.54), x(.89), .46, back + .28, 3, 5, ("84664e", "a28f72", "736658", "815246"))
                elif variant in {1, 9}:
                    panel(a, x(.39), .37, .73, back + .134, "63584c")
                    polygon([(a, .87, back + .105), (a, 1.26, back + .105),
                             (x(.4), 2.44, back + .105), (x(.4), 2.05, back + .105)], "525650")
            if variant in {0, 6, 8}:
                plants(x(.18), -.64, 1.14)
            if variant in {2, 7, 9}:
                block(x(.11), x(.36), .12, .94, back + .19, -.84, "806451")
                panel(x(.12), x(.35), .28, .89, -.81, "57493b")
            step = (height - ceiling) / (layers - 1)
            for floor in range(layers - 1):
                y = ceiling + floor * step
                a, b = x(.082), x(.918)
                bottom, cap = y + .26 * step, y + .84 * step
                window(a, b, bottom, cap, .052, max(3, round(width / 1.19)), "4d595b", "c4b9ac", variant not in {2, 5, 8})
                if width > 5:
                    u = x(.62 if variant in {1, 7, 9} else .47)
                    block(u - .12, u + .12, bottom, cap, .03, .22, wall)
                block(left, right, y + .13, y + .28, .019, .225, band, False)
                for j in range(3):
                    panel(a, b, y + .39 + .125 * j, y + .41 + .125 * j, .052, "877971")
                panel(left, right, cap + .04, cap + .123, .22, wall)
                shelf(a, b, .01, .22, cap + .1, concrete)
            panel(left, right, height - .164, height, .068, band, False)
            if variant in {1, 4, 7, 10}:
                color = {1: "456487", 4: "92644b", 7: "9a4639", 10: "50796a"}[variant]
                blade(x(.79), min(1.3, bay["clearance"] + .44), 3.62, 6.18, color, "d8c8ac")
            if variant in {6, 7}:
                shade(left, right, 3.57, 3.06, min(bay["clearance"] - .08, 1.36), "417e5d", edge="cdc6ad")
            if variant in {0, 5, 8, 9}:
                condenser(x(.79), 3.76, .18)
        elif context == "xiaheng-counter":
            corner = key.startswith("d99c4f77")
            near = key.startswith("3e98531e") and number == bay["count"] - 1
            back = -min(1.87, bay["depth"] - .23)
            wall = "d6cbb4" if corner else "c9b898" if near else "d4c5ae"
            ceiling = 3.27
            opening(wall, ceiling, pier=.29)
            window(left + .33, right - .33, .14, 2.76, back + .06, max(3, round(width / 1.2)), "3d4140", "9d9180")
            storeys(ceiling, ((.2, .4), (.62, .81)) if corner else ((.09, .46), (.54, .91)), bars=True)
            for k in range(1, layers):
                y = ceiling + (height - ceiling) * (k - 1) / (layers - 1)
                if not corner:
                    block(left, right, y + .11, y + .48, .065, .186, "845643")
                for j in range(3):
                    panel(left, right, y + .57 + j * .11, y + .594 + j * .11, .042, "ab967d")
            if corner:
                block(left, right, 2.74, 3.33, .03, .24, "d5d1bb")
                block(x(.17), x(.83), .09, .34, back + .07, -.76, "a8a498")
                for u in (.2, .49, .78):
                    post(x(u), .34, 2.75, back + .15, white, .094)
                plants(x(.14), -.42, 1.13)
            else:
                for u in (left + .145, right - .145):
                    for j in range(14):
                        panel(u - .144, u + .144, .27 + j * .21, .286 + j * .21, .05, "896b58")
                    panel(u - .025, u + .014, .11, ceiling, .064, "966f53")
                if near:
                    shutter(x(.045), x(.955), 3.08, "99988d", "67635b", -.56, bottom=1.95)
                    block(x(.14), x(.82), .09, 1.01, back + .31, -.38, "85563b")
                    panel(x(.17), x(.79), .21, .89, -.35, "b18965")
                    shelf(x(.12), x(.84), back + .21, -.31, 1.036, steel)
                    for u in (.21, .58):
                        post(x(u), 1.05, 1.78, -.53, steel)
                    block(x(.2), x(.59), 1.68, 1.78, -1.12, -.51, "c2b8a1")
                    goods(x(.22), x(.54), 1.05, -.57, 2, 5, ("c6905d", "d1ab78", "c8814d", "b4825c"))
                    for u in (.68, .75):
                        block(x(u) - .154, x(u) + .154, 1.05, 1.28, -.92, -.59, "87847e")
                        shelf(x(u) - .173, x(u) + .173, -.94, -.57, 1.292, "c3c1b6")
                else:
                    block(x(.13), x(.48), .09, .91, back + .19, -.41, "6d513f")
                    plants(x(.87), -.41, .89)
                reach = min(1.61, bay["clearance"] - .107)
                shade(left, right, 3.37, 2.86, reach, "426681" if near else "357e79", edge="d2caad")
                for u in (.09, .91):
                    post(x(u), .17, 2.66, -.13, "775840", .065)
        elif context == "jishan-fork":
            low = key.startswith("jishan-fork-eave-")
            gable = key.endswith("-gable")
            position = int(key.rsplit("-", 1)[1]) if low else number
            ceiling = 2.86 if low else 3.54
            wall = "b9afa0" if low else "e0d9c8" if gable else "c4bcad"
            back = -min(bay["depth"] * .39, 1.34 if low else 2.17)
            opening(wall, ceiling, pier=.19 if low else .26)
            window(x(.04), x(.96), .14, ceiling - .21, back + .066, 6, "383838", "84827a")
            panel(x(.07), x(.93), .83, .89, back + .158, "a69c8a")
            reach = min(bay["clearance"] - .088, 1.69 if low else 3.14)
            if low:
                muted = "b56533" if position in {1, 3} else "c67d42"
                block(left + .108, right - .108, 2.55, 3.16, -.016, .128, muted, False)
                panel(left + .14, right - .14, 2.62, 2.68, .15, "e7c18f")
                pitched_eave(left - .14, right + .14, 3.28, reach, .26, "716d61", "544d43")
                for u in (.023, .956):
                    post(x(u), .06, 2.98, reach - .08, "514b46", .083)
                if position in {1, 4}:
                    block(x(.51), x(.88), .11, .93, back + .23, -.062, "755b43")
                    goods(x(.53), x(.85), .975, -.093, 1, 4, ("a7815d", "936143", "837563"))
                if position == 2:
                    plants(x(.19), -.16, 1.21)
            else:
                if not gable:
                    storeys(ceiling, ((.08, .64), (.73, .94)), bars=True)
                pitched_eave(left, right, 3.89, reach, .53, "858178", "554f46", 5)
                for u in (left + .14, right - .14):
                    block(u - .077, u + .077, .06, 3.34, reach - .22, reach - .084, "5b5955")
                    block(u - .108, u + .108, .07, .37, reach - .257, reach - .053, concrete)
                panel(left, right, 2.82, 3.29, .08, "807564")
                shelf(x(.18), x(.82), .28, .46, 3.24, "e7dabe")
                if not gable or position == 0:
                    block(x(.46), x(.89), .11, .94, back + .19, -.26, "73604a")
                    goods(x(.48), x(.86), .971, -.32, 2, 4, ("ae7453", "b4a67b", "78846f", "a77f56"))
        elif context == "jishan-tiles":
            position = int(key.rsplit("-", 1)[1])
            wall = ("d8d0bf", "dedcd4", "e3dbc7", "c4bcad", "d2cec0", "d9cbb9")[position - 1]
            back = -min(bay["depth"] * .44, 1.46)
            opening(wall, 3.19, pier=.28)
            for u in (left + .141, right - .141):
                panel(u - .14, u + .14, .05, .41, .06, "877c68")
                for i in range(13):
                    panel(u - .14, u + .14, .46 + .21 * i, .478 + .21 * i, .055, "aaa192")
                post(u, .43, 3.14, .072, "aca69c", .016)
            if position == 2:
                shutter(left + .27, right - .27, 2.9, "215597", "1e3966", -.49)
                block(left, right, 3.02, 3.31, .02, .233, "8e887a")
            else:
                window(left + .31, right - .31, .12, 2.86, back + .06, 5, "4a4843", "8c877c")
                slot = x(.67 if position == 4 else .33)
                panel(slot - .68, slot + .68, .106, 2.34, back + .129, "282b28")
                for u in (slot - .68, slot, slot + .68):
                    post(u, .11, 2.34, back + .17, "a6a79f")
                if position in {3, 4, 6}:
                    shade(left, right, 3.35, 2.78, min(1.32, bay["clearance"] - .1), "72a581", edge="d5d6af")
            storeys(3.19, ((.075, .51), (.61, .921)), bars=position in {1, 4, 6}, balcony=position in {2, 5})
            for i in range(1, layers):
                y = 3.19 + (height - 3.19) * (i - 1) / (layers - 1)
                panel(left, right, y + .21, y + .257, .19, "8e6e5a")
            if position in {2, 3, 4}:
                for u, depth, size in ((.11, .23, 1.41), (.21, -.086, .84), (.88, .29, 1.27)):
                    plants(x(u), depth, size)
            if position in {1, 5}:
                condenser(x(.58), 4.4, .15)
        elif context == "yunlin-arcade" and key.startswith("yunlin-arcade-left-"):
            position = int(key.rsplit("-", 1)[1])
            old_brick = position in {1, 2, 5}
            wall = "9f5940" if old_brick else "c5bca9"
            back = -min(1.79, bay["depth"] * .44)
            opening(wall, 3.29, pier=.21)
            if position == 4:
                shutter(left + .24, x(.72), 2.78, "83817a", "555356", back + .13)
                window(x(.77), x(.94), .13, 2.44, back + .06, 1, "373832", "827567")
            else:
                window(x(.049), x(.94), .18, 2.64, back + .06, 5, "414344", "837962")
                panel(x(.12), x(.4), .12, 2.29, back + .17, "2d302d")
                post(x(.37), .92, 1.27, back + .21, steel)
            storeys(3.29, ((.06, .48), (.59, .92)), bars=not old_brick)
            if old_brick:
                for i in range(1, layers):
                    y = 3.29 + (height - 3.29) * (i - 1) / (layers - 1)
                    for j in range(5):
                        panel(left, right, y + .22 + j * .107, y + .239 + j * .107, .05, "bf876b")
                    for u in (.031, .532, .965):
                        block(x(u) - .071, x(u) + .071, y + .11, y + 2.87, .022, .166, "904f3c")
            reach = min(bay["clearance"] - .095, 1.89)
            if position in {1, 2}:
                shade(left, right, 3.49, 2.76, reach, "818646", edge="c9b887", stripe="c4ad58")
                if position == 1:
                    block(x(.49), x(.92), .12, .94, back + .24, -.1, "845c3b")
                    goods(x(.51), x(.9), .965, -.13, 2, 5, ("8a7350", "a89168", "86664a", "ad7352"))
                else:
                    goods(x(.64), x(.91), .39, -.29, 4, 4, ("7d684e", "c5a556", "87563c", "c09966"))
                    for i in range(3):
                        u = x(.10 + .14 * i)
                        block(u, u + .73, .12, .62 - .08 * i, -.61, -.06, ("988468", "6d7466", "805d4b")[i])
            else:
                paint = "517970" if position == 3 else "ada08b"
                block(left, right, 2.82, 3.58, .03, .23, paint)
                pitched_eave(left, right, 3.14, reach, .32, "777264", "5c584b")
                if position in {3, 5}:
                    blade(x(.18), min(1.28, reach + .35), 3.79, min(6.91, height - .13), paint, white)
                if position == 3:
                    clothing_rail(x(.53), x(.91), -.39, ("705537", "c9b4a4", "626d83", "ab8d71", "76665d"))
                elif position == 5:
                    goods(x(.51), x(.92), .47, -.32, 3, 5, ("9d6041", "958562", "63834e"))
                else:
                    plants(x(.76), -.15, .96)
            if position in {1, 4}:
                condenser(x(.5), 3.84, .056)
        elif context in {"yunlin-arcade", "daming-balconies"}:
            arcade = context == "yunlin-arcade"
            pink = key.startswith("daming-balconies-right-")
            position = number if arcade else int(key.rsplit("-", 1)[1])
            wall = "d8d3c4" if arcade else "c89487" if pink else "c8b9a4"
            accent = "a49784" if arcade else "985f51" if pink else "837466"
            back = -min(bay["depth"] * .48, 2.24 if arcade else 1.92)
            ceiling = 3.51
            bay["wall_color"] = wall
            panel(left, right, .04, ceiling, back, charcoal, False)
            panel(left, right, ceiling, height, .015, wall, False)
            shelf(left, right, back, .07, .086, "9d9387", False)
            shelf(left, right, back, .1, ceiling, "8b7869", False)
            divisions = 2 if width > 8 else 1
            for i in range(divisions):
                a, b = x(i / divisions), x((i + 1) / divisions)
                if pink and position in {1, 6}:
                    shutter(a + .31, b - .31, 2.93, "949088", "666563", back + .18, bottom=.14 if position == 6 else .67)
                else:
                    window(a + .14, b - .14, .16, 2.83, back + .066, 4, "444641", "81786b")
                    panel(a + .37, (a + b) / 2, .14, 2.3, back + .14, "2d302f")
                shelf(a + .33, b - .33, -1.08, -.91, 3.44, "e9dcba")
            for i in range(divisions + 1):
                u = left + .18 if i == 0 else right - .18 if i == divisions else 0
                block(u - .18, u + .18, .07, 3.57, -.43, .072, wall, False)
                panel(u - .18, u + .18, .08, .53, .093, accent)
                for j in range(12):
                    y = .54 + j * .221
                    panel(u - .179, u + .179, y, y + .019, .109, accent)
            block(left, right, 3.14, 3.66, -.39, .133, wall, False)
            if key.startswith("07a3f05f"):
                shade(left, right, 3.48, 2.91, 1.41, "4d9174", edge="a8bd9c")
                if number == 1:
                    goods(x(.58), x(.93), .35, -.48, 4, 6, ("8b5645", "a17747", "ad9865", "b9a66a"))
                    block(x(.12), x(.29), .11, .79, -.79, -.15, "a56a42")
                else:
                    for k in range(4):
                        plants(x(.17 + .17 * k), -.46, (.85, 1.32, .73, 1.12)[k])
                    goods(x(.65), x(.91), .39, -1.22, 3, 5, ("627542", "506939", "a95f4f"))
            elif pink and position == 6:
                block(left, right, 2.93, 3.68, .04, .24, "7eabbc")
                panel(left, right, 3.48, 3.63, .27, "e1dcd0")
            elif pink and position == 4:
                folding_grille(x(.08), x(.31), .12, 2.84, back + .24)
                blade(x(.83), 1.42, 3.83, 7.94, "254637", "dddabc")
                goods(x(.47), x(.9), .38, -.68, 4, 5, ("98724d", "9b964a", "ae8e65"))
            elif not arcade and position == 2:
                block(x(.57), x(.91), .15, .96, back + .21, -.44, "765540")
                goods(x(.58), x(.89), 1.02, -.48, 2, 4, ("916949", "847757", "ae8562"))
                panel(left, right, 2.77, 3.22, .048, accent)
                if pink:
                    blade(x(.15), 1.29, 3.86, 7.46, "34413a", "bc9b6e")
            elif pink and position == 3:
                window(x(.52), x(.92), .75, 2.26, -.72, 3, "605344", "928763")
                block(x(.51), x(.93), .12, .95, back + .27, -.51, "887d6f")
            step = (height - ceiling) / (layers - 1)
            for i in range(layers - 1):
                y = ceiling + i * step
                face = .74 if arcade else .61
                window(x(.065), x(.942), y + .42, y + .85 * step, .045, max(3, round(width / 1.27)), "50595a", steel)
                block(left, right, y - .18, y + .83, .035, face, wall, False)
                shelf(left, right, .036, face, y - .18, "867768")
                panel(left, right, y + .04, y + .11, face + .024, accent)
                panel(left, right, y + .78, y + .86, face + .024, accent)
                for u in (left + .11, right - .11):
                    block(u - .11, u + .11, y + .65, y + step, .035, face, wall)
                if pink:
                    panel(left, right, y + 1.14, y + 1.19, face + .043, "65605a")
                    for j in range(12):
                        post(x((j + .5) / 12), y + .83, y + 1.16, face + .037, steel, .044)
            if not arcade and position in {1, 3}:
                plants(x(.21), -.45, 1.17)
        elif context == "dahe-balconies" and not bay["secondary"] and key.startswith(("5579417c", "cefdd37d")):
            wall = "ccb693"
            bay["wall_color"] = wall
            panel(left, right, .03, height, .014, wall, False)
            panel(left, right, .05, .55, .042, "978975")
            step = height / layers
            for i in range(layers):
                y = i * step
                panel(left, right, y + step - .16, y + step - .058, .046, "b39b7d")
                if (number + i) % 3:
                    window(x(.41), x(.61), y + 1.32, y + 2.26, .053, 2, "5e5e57", steel, i == 0)
            if number == 1:
                condenser(x(.74), 3.74, .16)
                post(x(.84), .11, height - .52, .113, "8a8170", .06)
        elif context == "dahe-balconies":
            brick = key.startswith(("cefdd37d", "5579417c", "dahe-balconies-right-"))
            wall = "a35540" if brick else "e2e0da"
            back = -min(2.48, bay["depth"] * .48)
            ceiling = 3.22
            opening(wall, ceiling, pier=.27, inner="362e2c" if brick else "343436")
            a, b = left + .28, right - .28
            if brick:
                shutter(a, x(.61), 2.87, "6c655e", "514641", back + .094)
                window(x(.65), b, .09, 2.67, back + .097, 2, "343232", "877459")
                block(x(.6), x(.65), .09, 3.24, back + .034, back + .43, "835140")
                for u in (left + .139, right - .139):
                    post(u, .09, 3.24, .036, "d07f60", .022)
                    for j in range(12):
                        panel(u - .132, u + .132, .192 + j * .251, .212 + j * .251, .043, "c3775a")
                plants(x(.84), -.68, .87)
            else:
                window(a, b, .17, 2.87, back + .13, 4, "464947", "787977")
                block(left + .07, x(.24), .08, 3.16, back, .128, "4a4b4d")
                depth = min(1.32, bay["clearance"] - .16)
                block(left, x(.32), .04, .87, depth - .24, depth, "b5b5ac")
                block(left, x(.32), .82, .94, depth - .27, depth + .045, "4b4b4e")
                plants(x(.22), depth - .59, 1.37)
            projection = .94 if brick else 1.12
            step = (height - ceiling) / (layers - 1)
            for j in range(layers - 1):
                y = ceiling + j * step
                border = wall if brick else "464a50"
                window(a, b, y + .19, y + step - .27, .041, 5, "434242" if brick else "516063", steel)
                block(left, right, y - .08, y + .21, .01, projection, border, False)
                shelf(left, right, .01, projection, y - .082, "705043" if brick else "8e908e")
                for a1, b1 in ((left, a), (b, right)):
                    block(a1, b1, y + .21, y + step, .058, projection, wall)
                if brick:
                    block(a, b, y + .19, y + .59, projection - .16, projection, wall, False)
                    block(a, b, y + 1.26, y + 1.39, projection - .18, projection + .014, wall)
                    panel(a, b, y + .58, y + .643, projection + .02, "e1d8c8")
                    n = max(6, round((b - a) / .44))
                    for k in range(n):
                        u = a + (k + .5) * (b - a) / n
                        profile = ((.61, .061), (.71, .12), (.98, .044), (1.26, .086))
                        for (p, v), (q, w) in zip(profile, profile[1:]):
                            polygon([(u - v, y + p, projection), (u - w, y + q, projection),
                                     (u + w, y + q, projection), (u + v, y + p, projection)], "f0ebe4")
                else:
                    divider = x(.27 if j % 2 == 0 else .58)
                    block(a, divider, y + .21, y + 1.13, projection - .14, projection, wall)
                    panel(divider, b, y + .23, y + 1.09, projection, "6d8287")
                    panel(divider, b, y + 1.08, y + 1.14, projection + .016, "333a3e")
            block(left, right, height - .29, height, .021, projection, wall, False)
            shelf(left, right, .021, projection, height - .293, "66524c" if brick else "60646b")
        elif context == "daren-workshops":
            if key.endswith("-right-1"):
                bay["wall_color"] = "d4c8b3"
                panel(left, right, .03, height, 0, bay["wall_color"], False)
                panel(left, right, .05, .49, .049, "938982")
                for j in range(3):
                    u = x((j + .5) / 3)
                    if number == 0 and j == 1:
                        window(u - .61, u + .61, .13, 2.39, .07, 2, "5c5349", "786a59", True)
                        block(u - .78, u + .78, .058, .14, .02, .49, "aaa298")
                    else:
                        window(u - .58, u + .58, 1.21, 2.38, .061, 2, "545556", "a9a193", True)
                        block(u - .68, u + .68, 1.117, 1.196, .052, .218, white)
                pitched_eave(left, right, height, min(bay["clearance"] - .084, .63), .16, "928c7b", "76665a")
                if number == 0:
                    plants(x(.29), .15, .87)
            elif key.startswith(("e1853371", "539309f4")) or key.endswith(("-right-2", "-right-3")):
                low = key.startswith("e1853371")
                green = key.startswith("539309f4")
                wall = "adbbaa" if low else "6e897a" if green else "c3b598"
                trim = "635d54" if low or green else "9e4033"
                bay["wall_color"] = wall
                bay["metal_roof"] = True
                bay["roof_color"] = "687670" if low or green else "9c5543"
                lintel = min(height - .49, 3.61)
                if low or (green and number == 0):
                    panel(left, right, .04, height, .012, wall, False)
                    bottom = .95
                    panel(left, right, .04, bottom, .039, "934c3c")
                    for j in range(9):
                        y = .09 + j * .095
                        panel(left, right, y, y + .014, .075, "aa7054")
                    if green:
                        window(x(.28), x(.72), 1.83, 2.65, .124, 4, "4a5550", "999687")
                else:
                    bottom = lintel
                    back = -min(2.1, bay["depth"] * .58)
                    opening(wall, lintel, pier=.21)
                    if key.endswith("-right-3"):
                        shutter(x(.058), x(.942), lintel - .16, "908d7f", "696457", -.34)
                    else:
                        window(x(.08), x(.76), .75, lintel - .29, back + .076, 4, "3c3935", "655f51")
                        block(x(.62), x(.87), .11, .68, back + .21, -.4, "66574b")
                    for u in (left + .105, right - .105):
                        post(u, .05, lintel, .082, trim, .098)
                count = max(10, round(width / .205))
                for j in range(count):
                    post(x((j + .53) / count), bottom, height, .055, "777369", .029)
                if green:
                    window(x(.17), x(.56), height - 1.55, height - .79, .085, 4, "46564f", steel)
                block(left, right, height - .17, height, .036, .225, trim, False)
                pitched_eave(left, right, lintel + .35, min(1.38, bay["clearance"] - .099), .271, wall, trim)
            elif key.endswith(("-right-4", "-right-5")):
                garage = key.endswith("-right-4")
                back = -2.97 if garage else -1.24
                opening("c5baac", 3.23, pier=.25)
                storeys(3.23, ((.07, .45), (.56, .92)), bars=True, balcony=garage)
                shade(left, right, 3.48, 2.91, 1.31, "4e876a", edge="acbd9a")
                if garage:
                    window(x(.57), x(.88), .16, 2.54, back + .096, 3, "453d36", "947965")
                    folding_grille(left + .28, x(.21), .1, 2.61, -.63)
                    plants(x(.89), -.48, 1.13)
                else:
                    shutter(left + .27, x(.69), 2.73, "704b3c", "52382f", -.36)
                    window(x(.72), x(.93), .11, 2.61, back + .07, 2, "403d37", "927655", True)
                    post(x(.65), 2.18, 3.09, .89, dark, .031)
                    disc(x(.65), 2.44, .93, .23, "b73625")
            else:
                garage = key.startswith("97cf367b")
                back = -3.36 if garage else -1.61
                opening("dfdbcf", 3.23, pier=.37, arcade=True)
                storeys(3.23, ((.07, .45), (.56, .92)), bars=True, balcony=True)
                for y in (3.68, 6.87):
                    panel(x(.09), x(.91), y, y + .16, .51, "a05842")
                    for j in range(23):
                        u = x(.11 + j * .035)
                        polygon([(u - .061, y + .08, .53), (u, y + .15, .53),
                                 (u + .061, y + .08, .53), (u, y + .01, .53)], "603d36")
                if garage:
                    window(x(.28), x(.84), .11, 2.58, back + .12, 4, "403a35", "8f7560")
                    block(left + .04, left + .32, 1.36, 1.77, .05, .17, "92958b")
                    disc(left + .17, 1.61, .19, .082, "424746")
                    for u in (.71, .82, .93):
                        plants(x(u), -.51, .62 + .61 * u)
                else:
                    shutter(x(.09), x(.68), 2.87, "a77a44", "7d532e", -.81)
                    window(x(.72), x(.92), .09, 2.57, back + .06, 2, "3f4237", steel)
                    pitched_eave(x(.69), right, 3.23, .94, .26, "799678", "56675c")
                    condenser(x(.79), 3.88, .54)
        elif context == "dazhi-trellis":
            wall = "e4e1d5"
            back = -min(1.46, bay["depth"] * .41)
            opening(wall, 3.15, pier=.23, inner="c6c0ae")
            window(x(.072), x(.53), .14, 2.71, back + .057, 4, "525855", "92765b")
            window(x(.66), x(.9), 1.1, 2.52, back + .068, 3, "464541", steel, True)
            storeys(3.15, ((.08, .37), (.52, .94)))
            span = min(2.38, bay["clearance"] - .09)
            block(left, right, 3.02, 3.24, .022, span, wall, False)
            shelf(left, right, .035, span, 3.019, "a9a698")
            for u in (left + .15, right - .15):
                block(u - .064, u + .064, .08, 5.96, span - .19, span - .056, wall)
            block(left, right, 5.83, 6, .02, .16, wall)
            block(left, right, 5.78, 5.94, span - .14, span, wall, False)
            for k in range(13):
                u = x((k + .5) / 13)
                block(u - .042, u + .042, 5.94, 6.056, .04, span + .08, "dad9ce")
            for j in range(3):
                panel(left, right, 3.54 + j * .27, 3.594 + j * .27, span - .02, "c3c8c0")
            for j in range(17):
                post(x(j / 16), 3.21, 4.11, span, white, .043)
            for start in (.086, .427, .722):
                a, b = x(start), x(start + .18)
                block(a, b, 3.26, 3.54, span - .39, span - .032, "a66b4f")
                for k in range(5):
                    u = a + (k + .46) * (b - a) / 5
                    z = span - .19
                    polygon([(u - .17, 3.46, z), (u + .036, 3.98 - k * .046, z + .19),
                             (u + .19, 3.49, z)], ("557140", "6a814d")[k % 2])
            for u, scale in ((.18, 1.09), (.7, .86), (.81, 1.44)):
                plants(x(u), -.29, scale)
        elif context == "yanhe-lane":
            wide = key.endswith("-corner-5")
            wall = "c8beac" if wide else "d7d1c1"
            back = -min(2.12, bay["depth"] * .39)
            opening(wall, 3.04, [x(.46)] if wide else [], pier=.29, inner="393635")
            for a, b in (((.04, .42), (.5, .96)) if wide else ((.09, .91),)):
                window(x(a), x(b), .16, 2.61, back + .05, 3, "3b3937", "81735e")
                panel(x(a), x(b), .18, .49, back + .11, "68584e")
                shelf(x(a), x(b), -.89, -.76, 2.941, "e4d9bd")
                for u in (a, b):
                    panel(x(u) - .083, x(u) + .083, .07, 3.04, .065, "69605a")
                for j in range(2):
                    start = a + (b - a) * (.12 + j * .51)
                    window(x(start), x(start + (b - a) * .243), 3.97, 5.51, .056, 2, "525450", steel, True)
            block(left, right, 2.86, 3.22, .024, .29, "ad8168")
            for j in range(5):
                panel(left, right, 3.34 + .127 * j, 3.357 + .127 * j, .032, "a99e91")
            panel(left, right, 5.74, 5.89, .037, "976a56")
            if wide:
                plants(x(.67), -.56, 1.28)
                condenser(x(.46), 4.65, .093)
            else:
                block(x(.6), x(.9), .1, .42, -.43, -.14, "aba591")
                plants(x(.24), -.47, .94)
        else:
            raise ValueError(context)
        return

    if "front_detail" in bay:
        row = bay["front_detail"]
        wall, accent = row["wall"], row["accent"]
        shuita_house = tags["id"].startswith("d3d52314") and bay["index"] == 0
        linan_corner = tags["id"] == "177-301-(-484.464+464.117j)"
        dinglin_cottages = tags["id"] == "225-265-(-437.556+609.912j)"
        dinglin_west = tags["id"] == "3f1cc519-e270-4fcf-80e4-f0f79e883eca"
        doors = row["ground"].split("+")
        upper, cover = row["upper"], row["cover"]
        fixtures = row["detail"].split("+")
        layout = Random(f"{tags['id']}/{bay['index']}")
        count = len(doors)
        ceiling = min(height - .29, 3.28 if layers > 1 else 2.72)
        if tags["id"] in {"dazhi-factory-hall", "zhaode-showroom"}:
            ceiling = height-.77
        if tags["id"] == "dazhi-tea-bay":
            ceiling = 3.5
        deep = any(d in {"porch", "hall", "market", "garage", "workshop", "loading", "repair", "deli", "bins", "stall", "half", "wood", "carshade"} for d in doors)
        recess = layout.uniform(1.65, 2.63) if deep else layout.uniform(.51, 1.16)
        back = -min(bay["depth"] * .45, recess)
        arcade = back < -1.25 and "column" not in fixtures and upper not in {"metal", "gable"}
        pier = min(layout.uniform(.19, .39) if arcade else layout.uniform(.14, .28), width / count * .09)
        if dinglin_cottages:
            cuts = [left, 0, right]
        elif "section_limits" in bay and len(bay["section_limits"]) == count - 1:
            cuts = [left, *bay["section_limits"], right]
        elif doors == ["ivory", "stair", "ivory"]:
            cuts = [left, -.55, .55, right]
        elif doors == ["teal", "steel"]:
            cuts = [left, x(.76), right]
        elif tags["id"] == "zhaode-pink-recess":
            cuts = [left, x(.74), right]
        else:
            cuts = [left]
            for i in range(1, count):
                cuts.append(x(i / count) + layout.uniform(-.16, .16) * (width / count - 1.6))
            cuts.append(right)
        opening(wall, ceiling, cuts[1:-1], pier, arcade=arcade)
        if arcade:
            block(left, right, ceiling - .22, ceiling, -.5, .071, wall, False)
            shelf(left, right, -.51, .068, ceiling - .225, "70675e")
        threshold = layout.choice(("867669", "9b8372", "827d72", "958b83", "85695c"))
        if deep and back < -.8:
            joint = "686058"
            if tags["id"].startswith("43b1f46b"):
                threshold, joint = "457e68", "487362"
            if tags["id"].startswith("234-132-"):
                threshold, joint = "8fab97", "88a68d"
            if tags["id"] == "zhaode-pink-recess":
                threshold, joint = "914e3e", "e0d5ba"
            shelf(left + pier, right - pier, back, .032, .081, threshold)
            spacing = layout.choice((.41, .52, .64))
            for j in range(1, round((width - 2 * pier) / spacing)):
                u = left + pier + j * spacing
                shelf(u, u + .025, back, .034, .087, joint)
            for j in range(1, round(-back / spacing)):
                shelf(left + pier, right - pier, -j * spacing, .025 - j * spacing, .089, joint)
        tiled_gable = upper == "pediment" or upper == "gable" and "ironwork" in fixtures
        bay["metal_roof"] = upper in {"gable", "metal"} and not tiled_gable
        if tiled_gable:
            bay["roof_color"] = "a5513d" if upper == "pediment" else accent
        if bay["metal_roof"]:
            bay["roof_color"] = accent if cover != "awning" else "7b7c71"
        if tags["id"].startswith("guokeng-sheds-") and tags["id"] != "guokeng-sheds-back":
            bay["roof_color"] = "b5aa93"
        if tags["id"] == "zhongshan-metal":
            for i in range(26):
                post(x((i+.5)/26), ceiling, height, .05, "a19f92", .032)
        if tags["id"] == "zhongshan-stair-flat":
            end = -bay["depth"]
            flank = right + .17
            polygon([(flank, 0, 0), (flank, height, 0), (flank, height, end), (flank, 0, end)], wall)
            panel(right - .05, flank, 0, height, .032, wall)
            panel(right - .05, flank, 0, height, end - .015, wall)
            polygon([(flank, height, 0), (flank, height + 1.28, end * .48),
                     (flank, height + 1.28, end * .74), (flank, height, end * .74)], wall)
            block(right - 3.4, flank - .04, height, height + 1.28, end * .74, end * .48, wall)
            for level in range(5):
                y = 3.47 + level * 1.47
                z = end * (.41 if level % 2 else .54)
                size = .48 if level % 2 else .31
                for u, radius, half, color in ((.02, .4, size, "54453e"), (.04, .32, size - .09, "536163"), (.06, .03, size, "594a42")):
                    polygon([(flank + u, y - half, z - radius), (flank + u, y + half, z - radius),
                             (flank + u, y + half, z + radius), (flank + u, y - half, z + radius)], color)
        if tags["id"] == "zhongzheng-brick-yard":
            edge = bay["clearance"] - .82
            shelf(left, right, 0, edge, .052, "938d82")
            for u in (left + .13, *cuts[1:-1], right - .13):
                block(u - .096, u + .096, .04, height, -.18, .147, "9c4834")
            for a, b in ((left, x(.39)), (x(.67), right)):
                block(a, b, .06, .83, edge - .18, edge - .012, "a25a42")
                block(a, b, .83, .91, edge - .21, edge + .03, "784734")
                panel(a, b, .06, .83, edge, "a25a42", solid=True)
                for i in range(1, 6):
                    y = i * .13
                    panel(a, b, y, y + .017, edge + .02, "d19a7e")
            block(x(.022), x(.188), .07, 1.61, edge - 3.3, edge - 1.21, "373839")
            for u in (.046, .163):
                post(x(u), .07, 1.61, edge - 1.19, "77736b")
        if tags["id"].startswith("dazhong20-"):
            for u in (left + .086, right - .086):
                post(u, height - .16, height + .86, .1, "777675", .107)
            pitched_eave(left, right, height + .87, .73, .14, "867d73", "686565")
        if upper == "glazed":
            for u in (left, right - .31):
                block(u, u + .31, .08, ceiling, -.25, .14, "cbbca0")
                for j in range(10):
                    y = .17 + .29 * j
                    panel(u, u + .31, y, y + .02, .161, "a49076")
            pitched_eave(left, right, height, .61, .17, "565553", "424344")
        if tags["id"].startswith(("jishan1148-brick-", "773cdc30-")):
            for u in (left, right - pier):
                for j in range(14):
                    y = .26 + j * .20
                    panel(u, u + pier, y, y + .016, .133, "c19675")
        if tags["id"].startswith("237-43-"):
            for u in (left + .17, right - .17):
                block(u - .17, u + .17, .06, ceiling, -.33, .094, "975c4a", False)
                for j in range(15):
                    y = .12 + .205 * j
                    panel(u - .17, u + .17, y, y + .014, .115, "cea994")
        if tags["id"].startswith(("c50b9dbb", "cd0e8917", "qianshan-junction-")):
            bay["roof_color"] = "a04236"
        if tags["id"] == "dali-peach":
            for level in (3.22, 6.14, 9.18):
                shade(left, right, level+.18, level-.37, .91, "b7684a")
        if tags["id"].startswith("78c70880"):
            for u in (left + .118, 0, right - .118):
                block(u-.12, u+.12, .07, ceiling, -.16, .068, accent)
        if upper == "terrace":
            outer = bay["clearance"] - .24
            shelf(left, right, 0, outer, 3.12, charcoal)
            panel(left, right, 3.01, 3.14, outer, charcoal)
            for u in (left + .1, right - .1):
                block(u - .05, u + .05, .04, 3.12, outer - .15, outer - .04, charcoal)
            if tags["id"] == "datong-frame-4":
                shelf(right, right + 3.5, -bay["depth"] - .7, outer, .046, "c09777")
            if tags["id"] in {"datong-frame-2", "datong-white"}:
                timber = tags["id"] == "datong-frame-2"
                paint = "815f45" if timber else charcoal
                for k in range(22):
                    post(x(.05 + k * .027), .11, 1.18, outer - .23, paint, width * .02)
                for y in (.21, 1.06):
                    panel(x(.036), x(.63), y, y + .079, outer - .19, paint)
                if timber:
                    for u in (.09, .19, .41, .49):
                        plants(x(u), outer - .44, 1.74)
        if tags["id"] in {"jianguo-cycle-wall", "datong-frame-2"}:
            z = min(1.36, bay["clearance"] - .39)
            for center, paint in ((x(.33), "444346"), (x(.55), "454f5b")):
                for u in (center - .52, center + .52):
                    for j in range(12):
                        a, b = j * math.pi / 6, (j + 1) * math.pi / 6
                        polygon([(u + r * math.cos(t), .398 + r * math.sin(t), z)
                                 for t, r in ((a, .334), (b, .334), (b, .29), (a, .29))], "242527")
                for start, low, end, high in ((-.52, .4, -.16, .82), (-.52, .4, -.07, .34),
                                              (-.21, .94, -.07, .34), (-.07, .34, .34, .82),
                                              (-.16, .78, .36, .78), (.52, .39, .28, 1.05)):
                    polygon([(center + start, low, z), (center + end, high, z),
                             (center + end + .035, high + .04, z), (center + start + .035, low + .04, z)], paint)
                panel(center - .36, center - .086, .92, .99, z, dark)
                panel(center + .16, center + .39, 1.02, 1.07, z, charcoal)
                z += .28
        for i, door in enumerate(doors):
            a = cuts[i] + (pier if i == 0 else pier / 2)
            b = cuts[i + 1] - (pier if i == count - 1 else pier / 2)
            middle = (a + b) / 2
            span = b - a
            cap = ceiling - layout.uniform(.21, .39)
            frame = layout.choice(("b9b3a5", "93816a", "67615b", "847f75", "b29d77"))
            glass = layout.choice(("3e4142", "374445", "423c37", "454a43", "42403d"))
            if tags["id"] in {"datong-frame-3", "datong-frame-4"}:
                frame = white if tags["id"] == "datong-frame-3" else "2d2b28"
            if tags["id"] == "qianshan122-teal" and door == "wall":
                frame = "d7ac55"
            if tags["id"] == "qianshan122-stock":
                frame = "536e91"
            if "grate" in fixtures or tags["id"] == "jishan1148-brick-4":
                glass = "386254"
            if door in {"roller", "garage", "steel", "ivory", "blue", "teal", "half", "lattice"}:
                color = {"roller": accent, "garage": "e2d7bd", "steel": "94948b", "ivory": "e7e1cf",
                         "blue": "315879", "teal": "3e7b7a", "half": "b8af9e", "lattice": "a5a295"}[door]
                if tags["id"].startswith("xiaheng-shops-low-"):
                    color = "33778a"
                if tags["id"] == "zushi-counter":
                    color = "75889b"
                z = max(back + .106, layout.uniform(-.86, -.16))
                base = .11
                lower = "564d42" if door == "garage" else None
                if upper == "scallop":
                    color, lower, z = "bbbdb1", "343538", -.73
                if tags["id"] == "huanhe-pair-veranda":
                    cap = ceiling - .13
                if tags["id"].startswith("6964772c") and door == "half":
                    color = "3a6084"
                if door == "half":
                    base = layout.uniform(.63, 1.66)
                    window(a, b, .12, cap, back + .04, 3, glass, frame)
                    if dinglin_west:
                        color = "48877f"
                    if dinglin_cottages:
                        color, base = "617774", 1.89
                        folding_grille(a + .04, middle, .15, base, back + .19)
                if door == "lattice":
                    folding_grille(a, b, 1.14, cap, z)
                    cap = 1.16
                shutter(a, b, cap, color, "213d50" if door == "blue" else "65605a", z, base, lower)
                if door == "roller" and "couplets" in fixtures and tags["id"].startswith("4af7a9fc-"):
                    for u in (a, b):
                        post(u, .43, cap - .14, .138, "ac3529", .12)
                    panel(middle - .56, middle + .56, cap, cap + .16, .14, "c23d2d")
                if "perforations" in fixtures:
                    n = max(5, round(span / .284))
                    for j in range(3):
                        for k in range(n):
                            u = a + span * (k + .13 + .24 * (j % 2)) / n
                            y = cap - .21 - j * .121
                            panel(u, u + span * .53 / n, y, y + .068, z + .077, "504e4c")
                if span > 2.3 and door != "half":
                    u = middle if door == "garage" else a + span * layout.choice((.18, .38, .83))
                    panel(u - .093, u + .093, .78, .87, z + .066, "494643")
                    panel(u - .081, u + .081, .829, .85, z + .077, "c5c4b7")
            elif door == "carshade":
                canopies = max(1, round(span / 3.01))
                v = min(2.22, bay["clearance"] - .15)
                metal = tags["id"].startswith("2fadce97-")
                panel(a, b, .12, cap, back + .033, "28262a", False)
                for j in range(canopies):
                    start = a + span * j / canopies
                    w = span / canopies
                    arched_canopy(start, w, back, v, cap - .35, .29, accent if metal else None, steel if metal else "25252b")
                    if metal:
                        panel(start, start + w, cap - .54, cap - .49, v, steel)
                        for k in range(4):
                            u = start + k * w / 4
                            y0, y1 = (cap - .53, cap - .13) if k % 2 == 0 else (cap - .13, cap - .53)
                            polygon([(u, y0, v), (u + w / 4, y1, v), (u + w / 4, y1 + .061, v), (u, y0 + .061, v)], steel)
                    for u in (start + .054, start + w - .054):
                        block(u - .026, u + .026, .08, cap - .35, v - .13, v - .063, steel)
                        polygon([(u, .07, back), (u, .12, back), (u, cap - .35, v), (u, cap - .41, v)], steel)
            elif door == "stair":
                window(a, b, .1, cap, back + .05, 2, glass, frame)
                for k in range(8):
                    u = a + span * (k + .5) / 8
                    post(u, .11, 2.06 - .045 * k, -.17, "694d42", span * .108)
            elif door == "wood":
                z = back + .14
                wide = min(span * .43, 1.02)
                window(a, b, .12, cap, back + .04, max(2, round(span / .81)), "343738", "775d46")
                for side in (-1, 1):
                    u = middle + side * wide / 2
                    panel(u - wide * .49, u + wide * .49, .12, cap - .29, z, "654432")
                    panel(u - wide * .39, u + wide * .39, .76, cap - .43, z + .02, "393535")
                    panel(u - wide * .39, u + wide * .39, .27, .66, z + .02, "533420")
                    post(u, .76, cap - .43, z + .04, "725740", .04)
                    post(middle + side * .061, .97, 1.21, z + .06, "c3aa68", .036)
                if shuita_house:
                    tile = middle + wide * .46
                    polygon([(tile+u, 1.53+h, z+.081) for u,h in ((0, .32), (.3, 0), (0, -.32), (-.3, 0))], "a63028")
                    for l, r, low, high in ((-.13,-.1,.108,.15), (-.16,-.062,.061,.079),
                                             (-.131,-.113,-.127,.065), (-.033,.131,.112,.128),
                                             (-.011,.113,.042,.088), (-.034,.139,-.121,.002)):
                        panel(tile+l, tile+r, 1.53+low, 1.53+high, z+.086, "d7ac62")
                    for u in (-.024,.064):
                        for y in (1.428,1.492):
                            panel(tile+u, tile+u+.061, y, y+.032, z+.092, "a63028")
                if "couplets" in fixtures:
                    for u in (middle - wide, middle + wide):
                        post(u, .27, cap - .46, z + .07, "b23524", .105)
                    panel(middle - wide, middle + wide, cap - .29, cap - .14, z + .07, "b23524")
            elif door in {"repair", "loading"}:
                panel(a, b, .09, cap, back + .044, "302f2d", False)
                window(a + span * .08, a + span * .64, .94, cap - .33, back + .082, 3, glass, frame)
                panel(a, b, cap, ceiling, -.14, "575454")
                shelf(a + .2, b - .2, back * .46, back * .46 + .14, ceiling - .05, "f3e7c8")
                if door == "repair":
                    block(a + .1, middle, .09, .84, back + .16, back + .61, "6c6859")
                    goods(a + .14, middle - .04, .85, back + .57, 2, 4, ("b15a43", "d7cba1", "676f72", "9c8039"))
                    for level in range(4):
                        block(b - .76, b - .11, .1 + .175 * level, .25 + .175 * level, -.83, -.19, "313239")
                else:
                    post(b - .08, .09, ceiling, .05, frame, .095)
                    for j in range(layout.randint(2, 4)):
                        panel(a, b, cap - .125 * j, cap - .125 * j + .05, -.113, frame)
            elif door in {"porch", "glass", "shop", "market", "workshop", "hall", "deli", "bins", "stall"}:
                z = back + .08
                panes = max(2, round(span / layout.uniform(.82, 1.32)))
                window(a + .06, b - .06, .12, cap, z, panes, glass, frame)
                rail = layout.uniform(.69, .98)
                panel(a, b, rail, rail + .054, z + .08, frame)
                if door in {"porch", "glass", "shop", "hall"}:
                    size = min(layout.uniform(.59, .95), span * .26)
                    offset = .5 if "grate" in fixtures else .92 if door == "shop" else layout.choice((.16, .47, .81))
                    if upper == "terrace":
                        offset = .93
                    pivot = a + size + (span - 2 * size) * offset
                    head = min(cap - .22, layout.uniform(2.11, 2.43))
                    panel(pivot - size, pivot + size, .13, head, z + .11, "2b2d2d")
                    for q in (pivot - size, pivot, pivot + size):
                        post(q, .14, head, z + .13, frame, .058)
                    panel(pivot - size, pivot + size, head - .06, head, z + .14, frame)
                    for q in (pivot - .078, pivot + .078):
                        post(q, .93, 1.28, z + .16, "d7c6a8", .037)
                    if "grate" in fixtures:
                        folding_grille(pivot - size, pivot + size, .13, head, z + .23)
                    if door in {"porch", "hall"} and "couplets" in fixtures:
                        panel(pivot - size - .08, pivot + size + .08, head + .04, head + .19, z + .17, "a8352c")
                        for q in (pivot - size - .06, pivot + size + .06):
                            post(q, .23, head, z + .17, "b64531", .108)
                    if door == "porch":
                        panel(pivot - size, pivot + size, .15, .54, z + .142, frame)
                        for side in (-1, 1):
                            post(pivot + side * (size - .08), .53, head - .08, z + .154, steel, .024)
                    if door == "glass":
                        for j in range(panes):
                            u = a + span * (j + .11) / panes
                            w = span * .64 / panes
                            polygon([(u, 1.4, z + .18), (u, 1.69, z + .18),
                                     (u + w, 2.01, z + .18), (u + w, 1.72, z + .18)], "505c5d")
                if door in {"market", "shop", "workshop", "stall", "deli"}:
                    edge = a + layout.uniform(.43, .64) * span
                    metal = door in {"workshop", "deli"}
                    block(a + .08, edge, .12, .95, back + .17, -.09, "92938d" if metal else "886649")
                    panel(a + .12, edge - .06, .28, .83, -.067, "4e5552" if metal else "755039")
                    shelf(a + .046, edge + .035, -.57, -.033, .977, "c1b8a7")
                    if door == "deli":
                        if tags["id"].startswith("122-315-"):
                            for u, v in ((a, middle), (b, middle)):
                                polygon([(u, 2.62, .28), (v, 2.44, .33), (v, 2.08, .35), (u, 2.22, .31)], "c77783")
                        for u in (a + .11, edge - .03):
                            post(u, .98, 1.78, -.112, steel)
                        block(a + .07, edge + .01, 1.69, 1.79, -.67, -.083, "b3afa2")
                        for j in range(2):
                            panel(a + .11, edge - .03, 1 + .28 * j, 1.25 + .28 * j, -.46, "473d32")
                            panel(a + .11, edge - .03, 1 + .28 * j, 1.05 + .28 * j, -.09, steel)
                            for k in range(4):
                                u = a + .12 + (edge - a - .16) * k / 4
                                panel(u, u + (edge - a - .16) * .22, 1.05 + .28 * j, 1.17 + .3 * j,
                                      -.22, ("b3834b", "deb96e", "978054", "ab5536")[(j + k) % 4])
                    else:
                        goods(a + .13, edge - .07, 1, -.14, 2 if door == "stall" else 1,
                              layout.randint(3, 6), ("af6444", "dec584", "748775", "966b4b"))
                if door == "bins":
                    trays = max(2, round(span * .61))
                    for j in range(3):
                        v = .06 - .31 * j
                        y = .52 + .18 * j
                        block(a + .06, middle, .11, y, v - .32, v, "90674a")
                        for k in range(trays):
                            u = a + .09 + (span / 2 - .12) * k / trays
                            w = (span / 2 - .12) / trays
                            panel(u, u + w - .025, y, y + .16, v + .02, "d1c4a6")
                            shelf(u, u + w - .025, v - .32, v + .02, y + .27,
                                  ("985239", "dca645", "885c4b", "908546")[(k + 2 * j) % 4], tilt=-.109)
                    if "stock" not in fixtures:
                        goods(a + span * .69, b - .08, .34, -.19, 4, 3, ("bb9567", "76583a", "d7bd8b"))
                if door in {"hall", "porch", "workshop"}:
                    v = back * .51
                    shelf(a + .21, b - .21, v, v + .12, ceiling - .04, "ece5c6")
                    panel(a, b, ceiling - .179, ceiling, -.09, frame)
            elif shuita_house and door == "home":
                panel(a, b, .07, ceiling, back+.06, wall)
                panel(a, b, .07, .89, back+.094, "975d46")
                for k in range(6):
                    panel(a, b, .12+k*.131, .133+k*.131, back+.105, "d0b495")
                window(a+.12, b-.12, .89, 2.58, back+.11, 4, "899694", "e3e0d5")
                panel(a+.1, b-.1, .81, .91, back+.19, "e0dfd6")
            elif door in {"grille", "home", "gate"}:
                panel(a, b, .08, ceiling, back + .04, wall)
                size = min(1.95, span * layout.uniform(.29, .49))
                if "couplets" in fixtures or layout.choice((True, False)):
                    entry, sill = (a + .06, a + size), (a + size + .14, b - .078)
                else:
                    entry, sill = (b - size, b - .06), (a + .078, b - size - .14)
                courtyard = tags["id"].startswith("bcd457a5") and door == "home"
                if courtyard:
                    frame, glass = "b59a67", "678e80"
                    cap = 2.28
                window(*entry, .11, cap, back + .09, 2, glass, frame, door == "grille")
                if courtyard:
                    panel(*entry, .45, .88, back + .18, "88b0a0")
                    for y in (.82, 1.91, 2.21):
                        panel(*entry, y, y+.052, back + .21, frame)
                    for u in entry:
                        post(u, .12, cap, back + .2, frame, .084)
                panel(*entry, .11, .44, back + .16, frame)
                window(*sill, layout.uniform(.78, 1.19), cap - .12, back + .09, 3, "534e47", frame, True)
                if "couplets" in fixtures:
                    panel(entry[0] - .07, entry[1] + .07, cap, cap + .14, back + .23, "a8352c")
                    for p in entry:
                        panel(p - .054, p + .054, .24, cap - .04, back + .236, "b64531")
                if door == "gate":
                    block(*sill, .06, .5, back, .03, "665f55")
                    n = max(4, round((sill[1] - sill[0]) / .162))
                    for k in range(n):
                        post(sill[0] + (sill[1] - sill[0]) * (k + .5) / n, .48, 1.6, .06, "675847", .053)
                    panel(*sill, 1.51, 1.61, .07, "554e46")
            elif door in {"siding", "brick", "wall", "timber"}:
                panel(a, b, .06, ceiling, .03, wall)
                panel(a, b, .07, .44, .056, "7a7268")
                if door == "siding":
                    seam = layout.uniform(.19, .34)
                    sill = layout.choice((.17, .45, .87))
                    panel(a, b, .08, sill, .067, frame)
                    for k in range(round(span / seam)):
                        post(a + seam * (k + .5), sill, ceiling, .06, "817f74", .025)
                    panel(a, b, sill, sill + .07, .094, "695e52")
                    if span > 4.4 and upper != "blank":
                        u = a + span * layout.choice((.23, .54, .76))
                        window(u - .74, u + .74, cap - .69, cap - .12, .103, 3, glass, frame)
                elif door in {"brick", "timber"}:
                    rows = layout.randint(14, 20)
                    for k in range(rows):
                        y = .14 + k * (ceiling - .21) / rows
                        panel(a, b, y, y + .019, .063, "734936" if door == "brick" else "473e32")
                    if door == "timber":
                        window(middle - .61, middle + .61, 1.11, 2.25, .083, 2, "393333", frame, True)
                else:
                    size = min(span * .21, layout.uniform(.52, .95))
                    u = a + span * layout.choice((.33, .5, .67))
                    window(u - size, u + size, layout.uniform(.97, 1.42), 2.27, .065, 2, "635e54", frame, True)
                    block(u - size - .06, u + size + .06, 2.29, 2.36, .038, .31, frame)
            else:
                raise ValueError(door)
        if upper in {"gable", "metal", "pediment"}:
            if tiled_gable:
                for u in (left + .14, right - .14):
                    block(u - .14, u + .14, ceiling, height, .01, .19, wall)
                block(left, right, height - .14, height, .02, .21, "bfb8a8")
            else:
                ribs = max(9, round(width / .28))
                for k in range(ribs):
                    post(x((k + .5) / ribs), ceiling + .08, height, .046,
                         "434647" if tags["id"] == "dazhi-tea-bay" else "776f63", .028)
            if upper == "pediment" and tags["id"].endswith("-side-4") and tags["id"].startswith("a635ffdc-"):
                p, q = (height, height + 2.7) if bay["index"] == 0 else (height + 2.7, height)
                polygon([(left, height, .97), (left if p > q else right, height + 2.7, .97), (right, height, .97)], white)
                polygon([(left, p, 1), (left, p + .14, 1), (right, q + .14, 1), (right, q, 1)], "97442e")
                polygon([(left, p + .14, 1), (left, p + .14, -1.68), (right, q + .14, -1.68), (right, q + .14, 1)], "a5513d")
                shelf(left, right, .04, .97, height, "af9d87")
            elif upper != "metal":
                pediment = upper == "pediment"
                rise = min(1.81, width * .29) if pediment else min(1.18, width * .157)
                edge = .97 if pediment else .08
                roof = bay["roof_color"] if tiled_gable else accent
                polygon([(left, height, edge), (0, height + rise, edge), (right, height, edge)], white if pediment else wall)
                if pediment:
                    panel(x(.38), x(.62), height + .18 * rise, height + .5 * rise, edge + .023, "3c3b3c")
                    for j in range(6):
                        post(x(.38 + j * .048), height + .18 * rise, height + .5 * rise, edge + .045, "585652", .047)
                    block(left, right, height - .12, height, .04, edge + .06, white)
                    shelf(left, right, .04, edge + .06, height - .124, "998e7d")
                elif tiled_gable:
                    panel(-.12, .12, height, height + rise - .11, .13, "c6bfaf")
                for a, b, p, q in ((left - .08, 0, height, height + rise), (0, right + .08, height + rise, height)):
                    z = edge + .035
                    polygon([(a, p - .08, z), (a, p + .04, z), (b, q + .04, z), (b, q - .08, z)], roof)
                    polygon([(a, p + .04, z), (a, p + .04, -1.68), (b, q + .04, -1.68), (b, q + .04, z)], roof)
        if tags["id"].startswith("a635ffdc-") and tags["id"].endswith(("-side-2", "-side-4")) and upper in {"pediment", "balcony"}:
            dormer = upper == "balcony"
            y, z, r = (height + .71, -.68, 1.03) if dormer else (height - 1.14, .93, 1.09)
            for j in range(12):
                a, b = j * math.pi / 12, (j + 1) * math.pi / 12
                u, low = r * math.cos(a), y + r * math.sin(a)
                v, high = r * math.cos(b), y + r * math.sin(b)
                polygon([(0, y, z), (u, low, z), (v, high, z)], "3c484c")
                polygon([(0, y, z + .03), (u, low, z + .03), (u + .044, low + .044, z + .03)], "1e211f")
                polygon([(u, low, z + .04), (u, low + .14, z + .04), (v, high + .14, z + .04), (v, high, z + .04)], "d7bc87")
                polygon([(u, low + .14, z + .04), (u, low + .14, z - 1.91),
                         (v, high + .14, z - 1.91), (v, high + .14, z + .04)], "bba677")
            panel(-r, r, y - .11, y + .014, z + .04, "726f67")
        if layers > 1:
            step = (height - ceiling) / (layers - 1)
            opening_width = layout.uniform(.77, .91)
            mullion = layout.uniform(.84, 1.41)
            split = layout.choice((.29, .45, .57, .69)) if width >= 4.6 else None
            balcony_depth = min(layout.uniform(.49, .95), bay["clearance"] + .09)
            upper_frame = layout.choice(("aca498", "ccc3b6", "807567", "6a635f"))
            if tags["id"].startswith("dinglin-crop-"):
                opening_width, split, upper_frame = .96, None, "826456"
                pitched_eave(left, right, height + .09, .94, .23, "727164", "554e43")
                for u in (left + .06, right - .06):
                    post(u, ceiling, height, .25, "995940", .12)
            if tags["id"] == "dinglin-cage-flat":
                opening_width, upper_frame = .93, "ceccc1"
            dinglin_row = (dinglin_west and bay["index"] < 4) or tags["id"] in {
                "4af7a9fc-cacf-4f01-809c-2c4a4421a3fb-corner-1", "4af7a9fc-cacf-4f01-809c-2c4a4421a3fb-corner-2"}
            if dinglin_row:
                opening_width, balcony_depth = .99, .61
                pitched_eave(left, right, height + .12, 1.03, .16, "777469", "4d4743")
            for floor in range(layers - 1):
                y = ceiling + floor * step
                bottom = y + .27 * step
                cap = y + .84 * step
                if upper in {"band", "tile", "balcony", "rail", "arch", "barred"}:
                    a, b = -width * opening_width / 2, width * opening_width / 2
                    if split and upper in {"tile", "barred", "balcony"}:
                        sections = ((a, x(split) - .12), (x(split) + .12, b))
                        block(x(split) - .089, x(split) + .089, bottom - .12, cap + .12, .012, .17, wall)
                    else:
                        sections = ((a, b),)
                    for start, end in sections:
                        window(start, end, bottom, cap, .035, max(2, round((end - start) / mullion)), "516063", upper_frame, upper == "barred")
                    block(left, right, y + .08, y + .21, .021, .24, wall)
                    if upper in {"balcony", "rail", "arch"}:
                        depth = balcony_depth
                        block(a, b, y + .19, y + (.89 if upper == "balcony" else .43), .03, depth, wall)
                        panel(a, b, y + 1.14, y + 1.2, depth + .026, "6b655d")
                        n = max(5, round((b - a) / (.38 * mullion)))
                        for k in range(n + 1):
                            post(a + (b - a) * k / n, y + (.88 if upper == "balcony" else .41), y + 1.15, depth + .039, upper_frame, .043)
                        if tags["id"] == "f177025c-7074-47c6-8214-df8129ee1c3b-side-3":
                            block(a, b, y + .08, y + .235, .04, depth + .06, "b96442")
                            shelf(a, b, .04, depth + .06, y + .078, "b65e3d")
                        if tags["id"] == "f73b6663-9708-460a-a0f7-f00d2bd7014d" or tags["id"].startswith("heyu-"):
                            block(a, b, y + .14, y + .42, depth, depth + .1, "aa503f")
                            for u in (a, b - .14):
                                block(u, u + .14, y + .41, y + step, depth, depth + .09, "aa503f")
                            if tags["id"].startswith("heyu-") and floor == 0:
                                pitched_eave(left, right, height + .11, 1.22, .18, "717571", "8d493b")
                            if (bay["index"] == 4 or tags["id"] == "heyu-curtain") and floor == 0:
                                folding_grille(a + .15, b - .15, y + .86, cap + .18, depth + .08)
                        if upper == "balcony":
                            panel(a, b, y + .78, y + .84, depth + .017, upper_frame)
                            for u in (a, b - .135):
                                block(u, u + .135, y + .72, y + step, .022, depth, wall)
                    if upper == "arch":
                        for k in range(10):
                            p = a + (b - a) * k / 10
                            q = p + (b - a) / 10
                            lo = cap - .56 + .53 * math.sin(k * math.pi / 10)
                            hi = cap - .56 + .53 * math.sin((k + 1) * math.pi / 10)
                            polygon([(p, lo, .17), (p, cap + .08, .17), (q, cap + .08, .17), (q, hi, .17)], wall)
                    if upper == "tile":
                        for k in range(4):
                            panel(left, right, y + .21 + .13 * k, y + .23 + .13 * k, .048, "a49685")
                    if dinglin_row:
                        panel(left, right, y - .11, y + .91, balcony_depth + .054, wall)
                        panel(left, right, y - .11, y + .012, balcony_depth + .071, accent)
                        for j in range(12):
                            post(x((j + .5) / 12), y + .91, y + 1.22, balcony_depth + .074, wall, .092)
                        panel(left, right, y + 1.15, y + 1.28, balcony_depth + .082, wall)
                    if dinglin_row and (floor == 0 or dinglin_west) or tags["id"] == "dazhong20-south-2" and floor == 0:
                        cage = ("476b82" if dinglin_west else "888e81") if dinglin_row else "93523f"
                        bars = round(width * 4.5) if dinglin_row else 18
                        for j in range(bars + 1):
                            u = a + (b - a) * j / bars if dinglin_row else x(.068 + .048 * j)
                            post(u, y + .83, y + step - .13, balcony_depth + .11, cage, .031)
                        for dy in (.89, 1.26, 2.47, step - .15):
                            panel(a, b, y + dy, y + dy + .047, balcony_depth + .128, cage if dinglin_row else "96533b")
                    if tags["id"] == "dazhong20-north-6" and floor == 0:
                        block(a, b, y + .88, y + step - .13, .09, balcony_depth, "50798e")
                elif upper == "terrace":
                    inset = floor == layers - 2
                    edge = .21 if inset else .93
                    frame = white if tags["id"] == "datong-frame-3" else "565958"
                    window(x(.054), x(.605), y + .17, cap + .11, .057, 4, "3e4c50", frame)
                    block(left, x(.036), y, y + step, .02, edge, wall)
                    block(x(.64), right, y, y + step, .02, edge, accent)
                    for k in range(9):
                        panel(x(.64), right, y + .35 * k, y + .35 * k + .014, edge + .009, "706863")
                    panel(x(.735), x(.823), y + .56, cap, edge + .03, wall)
                    panel(x(.748), x(.81), y + .62, cap - .06, edge + .044, "303941")
                    block(left, x(.64), y, y + .17, .02, 1.11, wall)
                    panel(x(.04), x(.64), y + .17, y + 1.06, 1.04, "728383")
                    for k in range(5):
                        post(x(.04 + .15 * k), y + .17, y + 1.12, 1.063, charcoal, .042)
                    panel(x(.04), x(.64), y + 1.05, y + 1.11, 1.07, charcoal)
                    if inset:
                        block(left, right, height - .18, height, .03, .51, wall)
                elif upper == "lattice":
                    window(x(.047), x(.953), bottom, cap, .04, 5, "4e4d4b", white)
                    folding_grille(x(.029), x(.971), bottom - .25, cap + .15, .37)
                    pitched_eave(left, right, height + .07, .71, .12, "8a8c83", "74776e", 7)
                elif upper == "cage":
                    a, b = x(.087), x(.913)
                    window(a, b, bottom, cap, .04, 4, "484f4e", white)
                    shelf(a, b, .03, .54, bottom - .18, steel)
                    for u in (a, b):
                        for j in range(3):
                            block(u - .022, u + .022, bottom - .18, cap + .08, .07 + j * .16, .11 + j * .16, steel)
                    for j in range(19):
                        post(a + (b - a) * j / 18, bottom - .18, cap + .08, .52, white, .034)
                    for h in (bottom - .18, bottom + .35, cap - .32, cap + .05):
                        panel(a, b, h, h + .045, .545, white)
                    pitched_eave(a - .09, b + .09, cap + .26, .69, .12, "4c7763", "38624e")
                elif upper == "pediment":
                    a, b = x(.115), x(.885)
                    window(a, b, y + .31, cap, .051, 4, "4b4c46", "857869", floor == 0)
                    block(a - .11, b + .11, y + .06, y + .86, .093, .91, wall, False)
                    for j in range(4):
                        panel(a - .11, b + .11, y + .23 + .17 * j, y + .246 + .17 * j, .933, "b1977b")
                    for u in (a, b):
                        block(u - .092, u + .092, y + .78, y + step - .09, .63, .87, white)
                    panel(a - .11, b + .11, y + .84, y + .909, .943, "908776")
                    panel(a, b, y + 1.11, y + 1.16, .95, "534e49")
                    for j in range(9):
                        post(a + (b - a) * j / 8, y + .88, y + 1.14, .944, "746c65", .043)
                elif upper == "glazed":
                    a, b = x(.09), x(.91)
                    window(a, b, y + .4, cap, .022, 4, "3e4848", "565655")
                    block(a, b, y + .14, y + .39, .04, .68, wall)
                    panel(a, b, y + .39, y + .96, .66, "3c4a4d")
                    for j in range(5):
                        post(x(.09 + .205 * j), y + .4, y + 1.01, .693, "343335", .059)
                    panel(a, b, y + .97, y + 1.04, .695, "313233")
                    for u in (left + .04, b):
                        block(u, u + width * .076, y, y + step, 0, .68, wall)
                    if tags["id"].startswith(("jianguo-bend-", "jianguo-north-", "jianguo-west-", "linan-court-")):
                        block(left, a, y, y+step, .69, .83, "646264")
                        for j in range(9):
                            panel(left, a, y+j*step/9, y+j*step/9+.041, .84, "858486")
                    if tags["id"].startswith("daxin-"):
                        for j in range(5):
                            u = a + .092 * j
                            block(u, u + .038, y + .2, y + step, .73, .91, "474447")
                    p = left + width * .045
                    mid = y + step * .59
                    polygon([(p, mid - .102, .704), (p + .069, mid, .704), (p, mid + .102, .704), (p - .069, mid, .704)], "403c3b")
                elif upper == "bayglass":
                    if floor == 0:
                        a, b = x(.22), x(.78)
                        block(a, b, y + .25, height - .73, .025, .48, "d2b199")
                        window(a + .15, b - .15, y + .44, height - .93, .5, 3, "679a97", "796558")
                        for k in range(1, 2 * (layers - 1)):
                            level = y + .44 + (height - y - 1.37) * k / (2 * (layers - 1))
                            panel(a + .15, b - .15, level, level + .06, .574, "635453")
                        polygon([(a, height - .69, .51), (0, height - .17, .51), (b, height - .69, .51)], "923f33")
                        block(a - .14, b + .14, height - .82, height - .69, .03, .54, "e5c6b0")
                    for u in (.13, .87):
                        block(x(u) - .082, x(u) + .082, y, y + step, .01, .16, "b27f69")
                elif upper == "bowsill":
                    window(x(.085), x(.915), y + .37, cap, .046, 5, "464345", "ada398")
                    block(left, right, y + .05, y + .53, .035, .52, wall)
                    pitched_eave(left, right, cap + .22, .82, .17, "8b8b86", "706b69")
                    for k in range(11):
                        a, b = x(.06 + k * .08), x(.14 + k * .08)
                        za, zb = (.55 + .22 * math.sin(i * math.pi / 11) for i in (k, k + 1))
                        for v in (.56, 1.09):
                            polygon([(a, y + v, za), (b, y + v, zb),
                                     (b, y + v + .066, zb), (a, y + v + .066, za)], "c3c1b8")
                        for j in (0, .5):
                            post(a + j * (b - a), y + .53, y + 1.14, za + j * (zb - za), "c7c5bc", .037)
                elif upper == "washed":
                    window(x(.057), x(.943), bottom, cap, .059, 6, "393a39", "534d45", True)
                    block(left, right, y + .12, y + .26, .04, .21, "968d7b")
                    for u in (.05, .95):
                        block(x(u) - .094, x(u) + .094, y + .23, y + step, .01, .24, "88806e")
                    for j in range(3):
                        panel(left, right, y + .35 + j * .11, y + .375 + j * .11, .032, "827c71")
                    pitched_eave(left, right, cap + .17, .59, .14, "747a73", "665e54")
                elif upper == "scallop":
                    a, b = x(.064), x(.936)
                    window(a, b, y + .3, cap, .032, 4, "3b3c40", "5b5151")
                    block(a, b, y + .04, y + .71, .036, .79, accent)
                    for u in (left, b):
                        block(u, u + .064 * width, y, y + step, .015, .81, wall)
                    for u, side in ((a, 1), (b, -1)):
                        for j in range(5):
                            t, v = j * math.pi / 10, (j + 1) * math.pi / 10
                            polygon([(u, cap, .79), (u + side * .47 * (1 - math.cos(t)), cap + .46 * math.sin(t), .79),
                                     (u + side * .47 * (1 - math.cos(v)), cap + .46 * math.sin(v), .79)], wall)
                        panel(u + side * .24, u + side * width * .36, y + .33, y + .409, .815, "724f50")
                    panel(a, b, y + .66, y + .75, .822, "624449")
                    block(a, b, cap + .43, y + step, .015, .8, wall)
                    shelf(a, b, .015, .8, cap + .426, "813e36")
                    condenser(x(.83), y + .91, .11)
                elif upper == "diamond":
                    for u in (.22, .71):
                        a, b = x(u - .09), x(u + .09)
                        window(a, b, bottom, cap - .28, .04, 2, "52565b", steel, True)
                        shelf(a - .13, b + .13, .04, .56, cap - .21, "796e58", tilt=-.08)
                    cy = y + .39
                    for j in range(8):
                        a, b = x(j / 8), x((j + 1) / 8)
                        for s in (-1, 1):
                            for u in (a, b):
                                polygon([(u, cy, .049), (u, cy + .042, .049),
                                         ((a + b) / 2, cy + .042 + s * .26, .049), ((a + b) / 2, cy + s * .26, .049)], "776e67")
                elif upper == "wrap":
                    if floor == 0:
                        end = -.92 * bay["depth"]
                        for a, b, z, paint in ((end, -.08, .04, "562f27"), (end + .23, -.31, .063, "282426")):
                            polygon([(left - z, .07, a), (left - z, ceiling, a), (left - z, ceiling, b),
                                     (left - z, .07, b)], paint)
                        for u in (end, end * .48, -.23):
                            block(left - .19, left + .07, .04, ceiling, u, u + .22, accent)
                        for low, high in ((.06, .31), (2.65, ceiling)):
                            polygon([(left - .097, low, end), (left - .097, high, end), (left - .097, high, 0),
                                     (left - .097, low, 0)], accent)
                    path = [(left - .8, -.91 * bay["depth"]), (left - .8, -2.11), (left - .8, 0)]
                    path.extend((left - .8 * math.cos(t * math.pi / 12), .8 * math.sin(t * math.pi / 12)) for t in range(1, 7))
                    path.extend((x(t / 4), .8) for t in range(1, 5))
                    path.append((right, 0))
                    for i, ((a, p), (b, q)) in enumerate(zip(path, path[1:])):
                        pane = i < len(path) - 2
                        for low, high, color in (
                            (y, bottom, wall),
                            (bottom, cap - .17, "474049" if pane else wall),
                            (cap - .17, y + step, wall),
                        ):
                            polygon([(a, low, p), (a, high, p), (b, high, q), (b, low, q)], color)
                        if pane:
                            dx, dz = b - a, q - p
                            size = math.hypot(dx, dz)
                            u, v = a - .028 * dz / size, p + .028 * dx / size
                            r, s = u + .073 * dx / size, v + .073 * dz / size
                            polygon([(u, bottom, v), (u, cap - .17, v), (r, cap - .17, s), (r, bottom, s)], "79696a")
                        if i < 2:
                            l, m = (left, p), (left, q)
                        else:
                            l, m = (max(a, left), 0), (max(b, left), 0)
                        if pane:
                            for level, color in ((y, "858178"), (y + step, "bbb6ab")):
                                if level != ceiling and not math.isclose(level, height):
                                    continue
                                face = [(a, level, p), (b, level, q), (m[0], level, m[1])]
                                if m != l:
                                    face.append((l[0], level, l[1]))
                                polygon(face, color)
                    polygon([(left - .8, y, path[0][1]), (left - .8, y + step, path[0][1]),
                             (left, y + step, path[0][1]), (left, y, path[0][1])], wall)
                elif upper == "bow":
                    inset = .17 if linan_corner else .035
                    pane = (1 - inset * 2) / 12
                    if linan_corner:
                        bottom = y + 1.19
                        for j in range(1, 24):
                            post(x(j / 24), y, y + step, .021, "844c3c", .018)
                    for i in range(12):
                        a, b = x(inset + i * pane), x(inset + (i + 1) * pane)
                        za, zb = (.045 + .62*math.sin(t*math.pi/12) for t in (i, i+1))
                        for u, v, c in ((y+.07, bottom, wall), (bottom, cap, "586966"), (cap, y+step, wall)):
                            polygon([(a,u,za), (a,v,za), (b,v,zb), (b,u,zb)], c)
                        if linan_corner:
                            post(a, y + .07, bottom, za + .02, "784331", .023)
                            for v in (bottom, cap - .46, cap):
                                polygon([(a,v,za+.04), (a,v+.064,za+.04), (b,v+.064,zb+.04), (b,v,zb+.04)], white)
                        if not linan_corner or i % 3 == 0:
                            polygon([(a,bottom,za+.018), (a,cap,za+.018), (a+.04,cap,za+.018), (a+.04,bottom,za+.018)], "b8b7ab")
                        for level in (y+.07, y+step):
                            polygon([(a,level,.01), (a,level,za), (b,level,zb), (b,level,.01)], wall)
                elif upper == "juliet":
                    for a, b, sill in ((.086, .214, .85), (.349, .651, .15), (.786, .914, .85)):
                        window(x(a), x(b), y + sill, cap, .034, 2, "666160", steel, True)
                    block(x(.28), x(.72), y + .07, y + .258, .014, .69, "9e9285")
                    for j in range(15):
                        post(x(.29 + .03 * j), y + .22, y + 1.06, .695, steel, .046)
                    panel(x(.28), x(.72), y + 1.03, y + 1.106, .708, "6a615c")
                    for a, b in ((0, .04), (.96, 1)):
                        panel(x(a), x(b), y, y + step, .118, "c4bbb0")
                elif upper == "loggia":
                    end = x(.53 if doors[0] == "hall" else .31)
                    window(x(.075), end - .07, bottom, cap, .045, 3, "42484b", "9fa7a6")
                    window(end + .18, x(.935), y + .13, cap + .12, .045, 4, "404445", steel)
                    block(end, right, y + .01, y + .71, .015, 1.26, wall)
                    block(end, end + .21, y + .22, y + step, .015, 1.26, wall)
                    block(right - .23, right, y + .22, y + step, .015, 1.26, wall)
                    block(end, right, y + step - .21, y + step, .015, 1.26, wall)
                    panel(end, right, y + .99, y + 1.05, 1.27, steel)
                    for k in range(10):
                        post(end + k * (right - end) / 9, y + .69, y + 1.02, 1.275, steel, .037)
                elif upper in {"twin", "plain", "gable", "metal"}:
                    if tags["id"].startswith("43b1f46b"):
                        if bay["index"] == 0:
                            window(x(.29), right-.07, bottom-.35, cap, .081, 6, "717977", "e6e5de")
                        else:
                            window(left+.07, x(.24), bottom-.35, cap, .081, 2, "717977", "e6e5de")
                            for j in range(18):
                                u = x(.68 + j*.017)
                                panel(u, u + width*.019, .17, ceiling, .137 + .045*(j%2), "383b3b" if j%2 else "292b2b")
                        continue
                    if tags["id"].startswith("234-132-"):
                        count = 4 if bay["index"] == 0 else 3
                        for k in range(count):
                            u = x((k+.5)/count)
                            window(u-.62, u+.62, bottom+.38, cap-.04, .086, 2, "34403f", "bebeb5")
                        pitched_eave(left, right, height+.04, .41, .14, "9b4b3e", "864037")
                        continue
                    if tags["id"] == "dazhi-tea-bay":
                        continue
                    if tags["id"] == "xinhe-garage-flat":
                        for u in (.24, .58):
                            window(x(u) - .36, x(u) + .36, bottom, cap - .33, .04, 1, "393b3b", "645f57")
                        panel(left, right, y, y + .033, .03, "b2a593")
                        continue
                    centers = (.19, .5, .81) if tags["id"] == "qianshan98-brick" else (.23, .73) if upper == "twin" else (split or .48,)
                    for u in centers:
                        window(x(u - .135), x(u + .135), bottom + .21, cap - .17, .068, 2, "565c5d", upper_frame)
                elif upper != "blank":
                    raise ValueError(upper)
        reach = min(layout.uniform(.91, 1.93), bay["clearance"] - .075)
        if tags["id"].startswith("hougou-") and cover == "grid":
            reach = bay["clearance"] - .48
            shelf(left, right, 0, reach, .069, "9a9186")
            shelf(x(.07), x(.93), .07, reach, ceiling - .31, accent)
            for i in (2, 6):
                shelf(x(.07 + .107 * i), x(.177 + .107 * i), .07, reach, ceiling - .32, "aaaead")
        if dinglin_cottages:
            if bay["index"] == 0:
                shade(left, 0, 2.89, 2.68, .64, "276575")
            else:
                shade(left, 0, 2.86, 2.61, .75, accent)
                block(-1.63, -.38, .69, .76, -.19, .42, "91684e")
                for u in (-1.51, -.47):
                    post(u, .06, .69, .31, steel, .064)
        if linan_corner:
            shade(left, right, 3.34, 2.91, 2.14, accent)
        elif cover == "grid":
            level = ceiling - (.29 if tags["id"].startswith("hougou-") else layout.uniform(.04, .41))
            grid_eave(level, reach, accent)
            for u in (.07, .93):
                post(x(u), .13, level, reach, accent, .056)
        elif cover in {"awning", "stripe", "cloth", "visor"}:
            if cover == "visor":
                pitched_eave(left, right, ceiling + .14, reach, layout.uniform(.13, .29), accent, dark, max(3, round(width / 1.29)))
            else:
                drop = layout.uniform(.19, .47)
                shade(left, right, ceiling + .09, ceiling - drop, reach, accent, edge="e2d8bc", stripe="dbd4bf" if cover == "stripe" else None)
                if cover == "cloth":
                    panel(left + .05, right - .05, ceiling - 1.14, ceiling - drop, reach + .036, accent)
                    for u in (.12, .49, .85):
                        post(x(u), ceiling - 1.14, ceiling - .21, reach + .051, steel, .032)
        elif cover in {"fascia", "banner", "sign"}:
            level = min(ceiling + .59, height)
            block(left, right, ceiling - .49, level, .02, .23, accent, False)
            panel(left, right, level - .096, level, .256, white)
            if tags["id"].startswith("df10c934"):
                panel(left, right, ceiling - .49, ceiling - .26, .26, "426b99")
                panel(left, right, ceiling - .26, ceiling - .13, .26, white)
            if cover == "banner":
                shade(left, right, ceiling - .34, ceiling - .61, reach, "aaa288", edge="d3cbb7")
            if cover == "sign":
                blade(x(.72), 1.09, ceiling + .57, max(ceiling + 1.84, min(7.12, height - .25)), accent, "b59874")
        elif cover != "-":
            raise ValueError(cover)
        if tags["id"] == "jishan-tire-shed":
            block(x(.02), x(.98), 2.23, 3.2, .025, .23, "d7bc56", False)
            panel(x(.02), x(.98), 2.23, 2.37, .25, "ad513a")
            shelf(left, right, 0, reach, 2.28, accent, tilt=-.07)
        for item in fixtures:
            if item in {"-", "couplets", "grate", "perforations"}:
                continue
            if item in {"forecourt", "lawn"}:
                v = min(bay["clearance"] - .74, 7.21)
                if item == "lawn":
                    shelf(left, right, .02, v, .052, "78864e")
                    for u in (.13, .22, .36, .79, .91):
                        plants(x(u), v - .84, layout.uniform(.74, 1.41))
                else:
                    shelf(left, right, .02, v, .052, threshold)
                    if tags["id"].startswith("a635ffdc-") and tags["id"].endswith("-side-2") and 2 <= bay["index"] <= 4:
                        arched_canopy(left, width, .02, v, 2.99, .58, "689f92", "9eaaa5")
                    elif tags["id"].startswith("a635ffdc-"):
                        pitched_eave(left, right, 3.31, v, .34, "e1ce94", "8f8877", 7)
                        for k in range(1, 4):
                            y = 3.18 - k * .085
                            panel(left, right, y, y + .075, v * k / 4, "8f8877")
                    else:
                        pitched_eave(left, right, 3.31, v, .34, "a49f96", "505052", 5)
                for u in (left + .21, right - .21):
                    block(u - .18, u + .18, .04, 1.57, v - .59, v - .19, "726b61", False)
                    panel(u - .18, u + .18, .07, 1.57, v - .17, "8b8479", solid=True)
                    for y in (.27, .53, .79, 1.05, 1.31):
                        panel(u - .18, u + .18, y, y + .029, v - .15, "b8b1a4")
                    block(u - .21, u + .21, 1.57, 1.66, v - .63, v - .14, "b2ab9b")
                    if item == "forecourt":
                        block(u - .059, u + .059, 1.66, 3, v - .43, v - .31, "393e41")
                        block(u - .08, u + .08, 1.87, 2.21, v - .29, v - .08, "303335")
                        panel(u - .061, u + .061, 1.95, 2.14, v - .055, "d6c59d")
                if item == "forecourt":
                    for y in (2.72, 2.82, 2.92):
                        panel(left + .13, right - .13, y, y + .052, v - .17, "34373b")
                    for k in range(9):
                        post(x((k + .5) / 9), 2.72, 2.95, v - .16, "393e41", .042)
            elif item == "gravel":
                shelf(left - 3.7, right + 1.38, .2, 19.6, .047, "9e9b86")
                for i in range(78):
                    u = layout.uniform(left - 3.5, right + 1.28)
                    v = layout.uniform(.41, 19.29)
                    shelf(u, u + layout.uniform(.08, .45), v, v + layout.uniform(.05, .15), .055, "837e6e" if i % 3 else "b4ac92")
            elif item == "driveway":
                shelf(left, right + 3.43, 0, 1.72, .062, "8d867b")
                shelf(-.21, right + 3.43, 1.72, 15.57, .049, "9e9587")
                shelf(right + .11, right + 3.43, 1.72, 15.57, .056, "bdb7a9")
                for v in (4.84, 8.19, 11.54, 14.89):
                    shelf(right + .11, right + 3.43, v, v + .046, .061, "766f64")
            elif item == "roundposts":
                supports = [left + .176, right - .176]
                shuita = tags["id"].startswith(("d48279fc", "9427d0af", "224-266-"))
                if shuita:
                    supports.extend(cuts[1:-1])
                joint = "d8cdbe" if accent == "eee7da" else "c89978"
                for u in supports:
                    for j in range(8):
                        a, b = math.pi * j / 4, math.pi * (j + 1) / 4
                        shade = accent if j in {1, 2} else "c4b9aa" if accent == "eee7da" else "775642"
                        bands = []
                        low = .06
                        if shuita and j < 4:
                            for k in range(1, 14):
                                y = .18 + .204 * k
                                bands.extend(((low, y, shade), (y, y+.016, joint)))
                                low = y+.016
                        bands.append((low, ceiling, shade))
                        for bottom, top, color in bands:
                            polygon([(u + .176 * math.cos(t), y, .176 * math.sin(t) + .1)
                                     for t, y in ((a, bottom), (a, top), (b, top), (b, bottom))], color)
                    if not shuita:
                        for j in range(14):
                            y = .18 + .204 * j
                            panel(u - .152, u + .152, y, y + .016, .277, joint)
                    block(u - .195, u + .195, .073, .29, -.105, .29, "6f6154")
            elif item == "brickband":
                for floor in range(layers - 1):
                    y = ceiling + floor * step + .51
                    v = balcony_depth + .053 if upper == "balcony" else .26
                    panel(x(.09), x(.91), y, y + .16, v, "a05842")
                    for j in range(23):
                        u = x(.11 + j * .035)
                        polygon([(u - .061, y + .08, v + .014), (u, y + .15, v + .014),
                                 (u + .061, y + .08, v + .014), (u, y + .01, v + .014)], "603d36")
            elif item == "fire":
                u = cuts[1] if count > 1 else left + pier / 2
                block(u - .081, u + .081, .81, 1.23, .05, .19, "be3526")
                post(u, 1.21, 1.29, .19, dark, .042)
                panel(u - .06, u + .06, .93, 1.06, .205, white)
                for u in (left + .084, right - .084):
                    post(u, .59, 2.39, .29, "b53620", .113)
            elif item == "trellis":
                v = min(1.96, bay["clearance"] - .17)
                for u in (x(.09), x(.91)):
                    block(u - .15, u + .15, .1, height, .02, .41, "676760")
                grid_eave(height + .21, v, "424441")
                for u in (.07, .93):
                    post(x(u), ceiling, height + .24, v, "555758", .076)
            elif item == "porcelain":
                for u in (left + .154, right - .154):
                    block(u - .153, u + .153, .09, ceiling, -.28, .086, "926044")
                    panel(u - .153, u + .153, .1, .61, .109, "44725a")
                    for j in range(10):
                        y = .63 + .245 * j
                        panel(u - .153, u + .153, y, y + .025, .111, "ce9b72")
                for floor in range(layers - 1):
                    y = ceiling + floor * step
                    panel(x(.06), x(.94), y + .67, y + .75, balcony_depth + .055, "845947")
            elif item == "tank":
                u = x(.22)
                for k in range(12):
                    a, b = math.pi * k / 6, math.pi * (k + 1) / 6
                    for y, h, r, tint in ((.09, 1.39, .55, "a6a9a5" if k in {1, 4} else "c9cdca"),
                                          (.21, .27, .56, "8e928f"), (.84, .89, .56, "8e928f"), (1.33, 1.42, .57, "e5e3d9")):
                        polygon([(u + r * math.cos(t), h1, r * math.sin(t) - .38)
                                 for t, h1 in ((a, y), (a, h), (b, h), (b, y))], tint)
                    polygon([(u, 1.54, -.38), (u + .56 * math.cos(a), 1.42, .56 * math.sin(a) - .38),
                             (u + .56 * math.cos(b), 1.42, .56 * math.sin(b) - .38)], white)
            elif item == "ac":
                if tags["id"] == "heyu-silver":
                    condenser(x(.57), ceiling - .46, .23)
                    condenser(x(.78), ceiling - .46, .23)
                else:
                    condenser(x(.78), min(height - .77, ceiling + .68), .23)
            elif item == "hardware":
                panel(left, right, ceiling - .49, ceiling - .38, .256, "334a73")
                for u in (left + .14, right - .14):
                    block(u - .12, u + .12, .06, ceiling - .49, -.13, .14, white)
                shade(left, right, ceiling - .48, ceiling - .72, reach, "477e5e")
                goods(x(.068), x(.4), .35, .07, 5, 5, ("b24037", "e1cf9b", "547766", "e69743"))
            elif item == "machines":
                for j in range(3):
                    u = x(.046) + .81 * j
                    block(u, u + .76, .09, 1.86, -.83, -.17, "cb932d")
                    panel(u + .06, u + .7, .65, 1.62, -.14, "3d4043")
                    for k in range(4):
                        p = u + .14 + .144 * k
                        disc(p, .78 + .07 * (k % 2), -.103, .073, ("dd7076", "d39436", "9da05d", "cba08d")[k])
                    panel(u + .06, u + .7, .11, .54, -.14, "98653c")
                for u in (left + .24, right - .24):
                    post(u, height, height + .87, .015, dark, .12)
                pitched_eave(left, right, height + 1.16, .52, .24, "69584a", "4e4940")
            elif item == "boards":
                for u in (.06, .13, .38, .44, .53):
                    v = x(u)
                    polygon([(v, .09, -.56), (v + .38, .09, -.56),
                             (v + .26, 2.24, back + .2), (v - .12, 2.24, back + .2)], "886744")
                for j in range(5):
                    block(x(.46), x(.62), .1 + .09 * j, .17 + .09 * j, -.81, -.13, "b3875a")
            elif item == "offering":
                v = x(.19)
                panel(v, v + 1.46, 1.97, 2.59, -.35, "b23d2b")
                for y in (1.99, 2.51):
                    panel(v, v + 1.46, y, y + .055, -.31, "eeb74d")
                for u in (v, v + 1.42):
                    post(u, 2.5, ceiling, -.36, "885b36", .028)
                for j in range(7):
                    u = v + .08 + .187 * j
                    polygon([(u, 2.28, -.31), (u + .081, 2.42, -.31), (u + .16, 2.28, -.31), (u + .081, 2.14, -.31)], "e1942e")
            elif item == "appliances":
                for j in range(4):
                    condenser(left + .68 + j, .15, .16)
                for j in range(2):
                    condenser(left + .68 + j, .78, .16)
                panel(left + .16, left + 3.86, 1.48, 2.74, .13, "d2d0c2")
                panel(left + .16, left + 3.86, 1.48, 1.63, .15, "386084")
            elif item == "roofboard":
                for p in (.11, .86):
                    post(x(p), height - .39, height + 2.21, .086, dark, .1)
                block(x(.018), x(.97), height + .14, height + 2.18, .027, .15, accent, False)
                for y in (height + .23, height + .78, height + 2.01):
                    panel(x(.033), x(.95), y, y + .063, .18, white)
            elif item == "twotone":
                panel(left, right, ceiling + .34, ceiling + .56, .266, "408f40")
                panel(left, right, ceiling - .48, ceiling - .35, .266, "176693")
                for p in (.12, .86):
                    block(x(p) - .047, x(p) + .047, .12, ceiling - .53, -.14, .025, steel)
            elif item == "stripes":
                a, b = (left - .048, right + .23) if bay["secondary"] else (left - .23, right)
                block(a, b, height - 1.16, height, 0, .56, "e0e1d6", False)
                for low, high, paint in ((.19, .55, "18898f"), (.71, .84, "d46d83"), (1, 1.07, "669ba1")):
                    panel(a, b, height - high, height - low, .58, paint, False)
                shelf(a, b, -.44, .56, height - 1.17, "ccc5b1")
                shelf(left + .16, right - .16, .19, .32, height - 1.19, "f5eace")
                block(left + .02, left + .16, .08, height - 1.16, -.07, .089, "387c78")
                panel(left, right, .53, .638, back + .26, "368f90")
                panel(left, right, .42, .476, back + .26, "cc7984")
            elif item == "ironwork":
                outer = min(1.56, bay["clearance"] - .23)
                block(left, x(.72), .04, .44, outer - .18, outer, "6c6153")
                for u in (.04, .68, .96):
                    block(x(u) - .13, x(u) + .13, .05, 1.26, outer - .24, outer + .084, "594e44")
                    block(x(u) - .17, x(u) + .17, 1.24, 1.32, outer - .28, outer + .103, "a79880")
                for k in range(24):
                    u = x(.04 + .64 * k / 23)
                    post(u, .43, .93 + .12 * (k % 2), outer, "383634", .034)
                panel(x(.04), x(.68), .79, .85, outer + .01, "403d39")
            elif item == "mesh":
                for i in range(5):
                    a, b = left + width * i * .088, left + width * (i + 1) * .088
                    z = .062 + (i % 2) * .015
                    panel(a, b, .1, height, z, "898583" if i % 2 else "93908d")
                    post(a, .1, height, z + .017, steel, .031)
                    for j in range(3):
                        disc(a + .15, .79 + j * 3.2, z + .06, .066, "66605e")
                for y in (1.27, 3.78, 6.23, 8.91):
                    panel(left, x(.44), y, y + .052, .137, "bab3a9")
            elif item == "portico":
                for u in (.09, .62, .91):
                    block(x(u) - .139, x(u) + .139, .06, ceiling, -.018, 1.11, wall)
                for a, b in ((x(.037), x(.65)), (x(.65), x(.974))):
                    shelf(a, b, -.036, 1.229, ceiling + .39, "4d4842", tilt=-.53)
                    panel(a, b, ceiling - .22, ceiling - .133, 1.235, "34353a")
                for u in (.082, .89):
                    block(x(u), x(u + .032), ceiling + .23, height - .26, .02, .74, wall)
            elif item == "weathering":
                for k in range(22):
                    a = x((k + .08) / 22)
                    p = ((7 * k) % 11) * .089
                    panel(a, a + width * .034, height - .27 - 2.69 * p, height, .04, "473f36" if k % 3 else "60574a")
                for y in (3.38, 4.89):
                    panel(left, right, y, y + .039, .226, dark)
            elif item == "spandrels":
                for floor in range(layers - 1):
                    base = ceiling + floor * step
                    for a, b in ((left, x(.18)), (x(.82), right)):
                        panel(a, b, base + .18, base + step, .233, "235456")
                    panel(x(.18), x(.82), base + .25, base + step * .25, .259, "b49e6e")
                panel(left, right, height - .25, height, .25, "354b47")
            elif item == "terracotta":
                for floor in range(layers - 1):
                    y = ceiling + .5 + floor * step
                    a, b = x(.082), x(.49)
                    polygon([(a, y, .63), (a, y + .21, .025), (b, y + .21, .025), (b, y, .63)], "b0533c")
                    panel(a, b, y - .084, y, .634, "843627")
                    for k in range(12):
                        u = a + k * (b - a) / 12
                        polygon([(u, y + .01, .635), (u, y + .22, .027), (u + .053, y + .22, .027),
                                 (u + .053, y + .01, .635)], "d48960")
            elif item == "stock":
                a, b = x(layout.uniform(.54, .71)), x(.93)
                goods(a, b, .33, -.12, layout.randint(3, 5), max(3, round((b - a) / .31)),
                      ("b78663", "a44539", "8e9656", "cab986"))
            elif item in {"pots", "garden"}:
                if bay["clearance"] < .69:
                    continue
                side = layout.choice((-1, 1))
                for j in range(layout.randint(2, 4) if item == "garden" else layout.choice((1, 1, 2))):
                    inset = .76 + .82 * (j // 2)
                    if right - inset < .39:
                        break
                    u = (right - inset) * (side if j % 2 else -side)
                    v = min(bay["clearance"] - .28, layout.uniform(.37, .69))
                    plants(u, v, layout.uniform(.72, 1.24), layout.choice(("agave", "shrub", "flowers")))
            elif item == "screen":
                folding_grille(x(.13), x(.86), .11, ceiling - .39, .14)
            elif item == "column":
                for s in (.032, .968):
                    u = x(s)
                    block(u - .15, u + .15, .08, ceiling, max(-.49, back), .11, accent)
                    panel(u - .15, u + .15, .11, .53, .126, threshold)
                    for y in (.78, 1.61, 2.44):
                        panel(u - .15, u + .15, y, y + .023, .124, dark)
            elif item == "lamps":
                for u in (left + .11, right - .11):
                    block(u - .085, u + .085, 1.76, 2.12, .043, .21, "e0ca95")
                    for y in (1.71, 2.12):
                        block(u - .106, u + .106, y, y + .065, .041, .25, "51473d")
            elif item == "lamp":
                for u in (.13, .86):
                    post(x(u), 2.34, ceiling, .03, "9c8869", .036)
                    disc(x(u), 2.41, .12, .16, "b34131")
                    panel(x(u)-.08, x(u)+.08, 2.24, 2.28, .141, "d5a348")
                    post(x(u), 2.09, 2.26, .14, "c34825", .031)
            elif item == "meters":
                block(right - .31, right - .05, .93, 1.87, .02, .128, "938d80")
                for i in range(3):
                    disc(right - .18, 1.14 + .243 * i, .146, .076, "4b473f")
                post(right - .19, 1.84, height, .11, "665e56", .068)
            elif item == "blade":
                if tags["id"].startswith(("233-37-", "73c916d6")) or tags["id"] == "caiyuan-pink-rollup":
                    blade(x(.98), .88, 3.72, 5.47, accent, "c5ae84")
                elif tags["id"] == "dinglin-florist":
                    blade(x(.14), .97, 2.81, 4.31, accent, "bcb0a0")
                else:
                    blade(x(.18), 1.12, 3.39, 5.89, accent, "c5ae84")
            elif item == "bench":
                block(x(.53), x(.87), .41, .49, back + .13, -.05, "906546")
                for u in (.56, .83):
                    post(x(u), .11, .44, -.17, steel)
            elif item == "rack":
                clothing_rail(x(.16), x(.86), -.18, ("465365", "876756", "725866", "b8b2a7", "5e7d8c"), True)
            elif item == "rims":
                for i in range(3):
                    for j in range(2):
                        u, v = x(.18) + i * .45, 1.29 + .47 * j
                        disc(u, v, back + .23, .213, "2b2927")
                        disc(u, v, back + .258, .127, "ada69d")
            elif item == "posts":
                for u in (.076, .91):
                    post(x(u), .06, 2.21 if tags["id"] == "jishan-tire-shed" else ceiling - .15, reach - .04, steel, .074)
            else:
                raise ValueError(item)
        return

    node, heading = bay["elevation"]
    offset = bay["relative"].imag
    if node == 35 and heading == 233:
        opening("b88872", 3.31, pier=.139)
        window(x(.18), x(.81), .14, 2.59, back + .07, 4, "343339", "524541")
        for u in (.08, .87):
            post(x(u), .22, 2.71, -.071, "5e5a50")
        reach = min(1.57, bay["clearance"] - .08)
        shade(left, right, 3.18, 2.56, reach, "345895")
        if not bay["secondary"]:
            blade(left + .18, 1.08, 3.33, 5.32, "c08831", "574531")
            window(x(.29), x(.78), 4.14, 5.64, .12, 3, "5b5650", steel, True)
        else:
            window(x(.04), x(.57), 4.27, 5.69, .12, 3, "5b5650", steel)
            for k in range(11):
                panel(left, right, 3.31 + k * .08, 3.329 + k * .08, .03, "977153")
            panel(x(.12), x(.82), .13, 2.21, -.46, "38373b")
            for i in range(6):
                p = x(.17 + .105 * i)
                panel(p - .13, p + .13, .71, 1.62, -.19, ("65413b", "5f6366", "423235")[i % 3])
            panel(x(.10), x(.84), 1.62, 1.67, -.17, "85664b")
            return
        clothing_rail(left + .26, right - .26, -.16, ("6e747a", "81715f", "506884", "4b4140", "54607e", "747377"), True)
        return

    if node == 35 and heading == 143:
        back = -min(1.69, bay["depth"] * .36)
        if offset < 0:
            opening("39393c", 3.18, pier=.14)
            for k in range(28):
                post(x((k + .5) / 28), 3.24, height, .042, "565659", .027)
            window(x(.23), x(.66), 4.01, 5.91, .065, 3, "353738", "2d2b2a")
            near = bay["relative"].real < 10
            if near:
                condenser(x(.82), 3.67, .14)
                window(x(.09), x(.55), .31, 2.51, back + .07, 3, "43382f")
                goods(x(.09), x(.68), .17, -.61, 3, 4, ("7b6c4a", "624036", "8c8569"))
                for u in (.18, .35, .59):
                    plants(x(u), -.23, .83)
            elif bay["relative"].real < 15:
                shutter(left + .19, right - .19, 2.67, "2a5c62", "173d44", -.19)
            else:
                panel(x(.17), x(.65), .09, 2.72, -.64, "655a4a")
                block(x(.19), x(.88), .14, .81, -.73, .09, "846544")
            depth = min(1.63, bay["clearance"] - .08)
            pitched_eave(left, right, 3.27, depth, .27, "72756a", "4c4b40")
            for k in range(3):
                a, b = x(k / 3), x((k + 1) / 3)
                valance = 2.16 + .088 * k if near else 2.52 + .13 * k
                for j in range(4):
                    p = a + (b - a) * j / 4
                    q = p + (b - a) / 4
                    ya = valance - .072 * math.sin(math.pi * j / 4)
                    yb = valance - .072 * math.sin(math.pi * (j + 1) / 4)
                    color = ("a4cbb8", "a8cebd", "a5c9b6", "a2c3b3")[j]
                    polygon([(p, ya, depth + .019), (p, 2.94, depth - .03), (q, 2.94, depth - .03), (q, yb, depth + .019)], color)
                    polygon([(p, ya, depth + .036), (p, ya + .034, depth + .036), (q, yb + .034, depth + .036), (q, yb, depth + .036)], "768875")
                post(a, valance, 2.97, depth + .053, steel, .026)
            for u in (left + .08, right - .08):
                post(u, .08, 3.1, depth - .12, "686258", .064)
                polygon([(u, 2.06, .08), (u, 2.14, .08), (u, 2.98, depth - .13), (u, 2.90, depth - .13)], dark)
            return
        counter = bay["secondary"] and bay["index"] == 1
        opening("cab28c" if bay["secondary"] else "c19479", 3.16, pier=.16)
        storeys(3.31, ((.12, .72),), bars=True)
        window(x(.09), x(.91), .11, 2.69, back + .12, 5, "342f2a", dark)
        if not bay["secondary"]:
            reach = min(.53, bay["clearance"] - .05)
            shade(left, right, 3.45, 2.89, reach, "2b5994")
            clothing_rail(x(.08), x(.42), -.24, ("586274", "808d94", "5a4a3d", "4d6170", "43474d"), True)
            clothing_rail(x(.52), x(.89), -.07, ("56557a", "82755d", "695040", "877247", "485465", "3d4144", "55463b"))
            blade(x(.89), 1.12, 3.62, 6.09, "c6a03d", "554e58")
            return
        reach = 1.17
        shade(left, right, 3.67, 3.27, reach, "548e56", edge="d9cbb3")
        panel(left, right, 3.66, 3.73, .016, "3b6950")
        for u in (.09, .47, .92):
            p = x(u)
            polygon([(p, 2.73, .11), (p, 2.81, .11), (p, 3.29, reach - .07), (p, 3.22, reach - .07)], steel)
            post(p, .12, 2.89, .12, steel, .05)
        if counter:
            for i, (u, v) in enumerate(((.13, .45), (.55, .91))):
                a, b = x(u), x(v)
                post(a, .12, 2.83, .093, "91918b", .069)
                post(b, .12, 2.83, .093, "91918b", .069)
                block(a, b, .13, 1.01, back + .18, .085, "9b9280")
                panel(a + .04, b - .04, .23, .89, .11, "67a24a" if i else "ab7951")
                polygon([(a, 1.03, .07), (a, 1.46, -.34), (b, 1.46, -.34), (b, 1.03, .07)], "52423b")
                for t in range(7):
                    c = a + (t + .5) * (b - a) / 7
                    block(c - .11, c + .11, 1.08, 1.26, -.09, .073, ("9d5531", "b17b34", "996331")[t % 3])
                panel(a, b, 2.04, 2.57, .18, "d8b846")
                panel(a + .035, b - .035, 2.11, 2.17, .199, "a83e29")
                for j in range(4):
                    p = a + j * (b - a) / 4
                    panel(p, p + .035, 2.14, 2.56, .203, "af783b")
                    u = p + .19
                    polygon([(u, 1.04, .099), (u, 1.47, -.323), (u + .043, 1.47, -.323), (u + .043, 1.04, .099)], "c9ccc0")
                panel(a, b, 1.46, 1.52, -.317, steel)
                panel(a, b, 1.01, 1.055, .095, steel)
                for t in range(3):
                    c = a + (t + .5) * (b - a) / 3
                    disc(c, 1.92, .11, .059, "fff2c8")
            for u in (.47, .51):
                p = x(u)
                block(p - .114, p + .114, .07, .79, -.14, .09, "898a87")
                block(p - .085, p + .085, .79, .88, -.11, .055, "656b65")
                post(p, .88, .97, .014, "a43a28")
        else:
            panel(x(.31), x(.69), .06, 2.72, -.14, "416348")
            goods(x(.045), x(.27), .25, -.27, 3, 4, ("9f724d", "a43e2e", "c7a856"))
            plants(x(.79), .12, 1.34)
        return

    if node == 34 and heading == 236 and offset < 0:
        front = bay["relative"].real < 15
        back = -min(1.86, bay["depth"] * .34)
        opening("c3b49e" if front else "c9bda8", 3.34, pier=.23)
        window(left + .29, right - .35, .13, 2.66, back + .09, 4, "45433e", "8f8373")
        block(left, right, 3.02, 3.44, .05, .23, "9a795e" if front else "946f59")
        storeys(3.58, ((.10, .48), (.58, .94)), bars=front, balcony=not front)
        reach = min(1.20, bay["clearance"] - .08)
        if front:
            shade(left, right, 3.21, 2.82, reach, "8a755f")
            block(x(.15), x(.72), .11, 1.07, back + .12, -.33, "775947")
            panel(x(.17), x(.69), .55, .97, -.30, "414543")
            condenser(x(.72), 4.21, .17)
        else:
            pitched_eave(left, right, 3.49, reach, .23, "8b8271", "635e54")
            goods(x(.58), x(.88), .39, -.48, 3, 4, ("986d47", "8b654d", "c4ab74"))
            plants(left + .44, .05, 1.09)
        return

    if node == 34 and heading in {56, 236}:
        east = heading == 56
        side = tags["id"].endswith("-corner-6")
        near = bay["relative"].real < 13 and not side
        mid = bay["relative"].real < 22
        back = -min(2.11, bay["depth"] * .48)
        wall = "c5a294" if east and near else "b7ad9b" if east else "b6a286" if mid else "ad9f97"
        opening(wall, 3.42, (x(.54),), .31)
        for i, (a, b) in enumerate(((x(.04), x(.518)), (x(.575), x(.96)))):
            tone = "53494c" if east else "52483b"
            window(a, b, .16, 2.81, back + .16, 4, tone, "8a7a64", not near)
            for u in (a, b):
                post(u, .19, 2.91, back + .262, steel, .043)
            if near or i == 0:
                block(a + .2, a + (b - a) * .72, .11, .89, back + .44, back * .32, "725139" if east else "605349")
                goods(a + .23, a + (b - a) * .68, .94, back * .34, 2, 4, ("b2855b", "a1694c", "b6a577", "766a5f"))
            if not near:
                plants(a + .16, .036, .86 + i * .33)
        if east:
            fascias = ("3f393a", "52423f") if near else ("357768", "87805e")
        else:
            fascias = ("406852", "b49c8b") if near else ("6a5345", "725060")
        for k, (a, b) in enumerate(((left, x(.54)), (x(.54), right))):
            block(a, b, 2.89, 3.58, 0, .18, fascias[k])
            panel(a, b, 2.89, 2.98, .209, "d7c9af")
        for j in range(1, layers):
            y = 3.57 + (j - 1) * (height - 3.57) / (layers - 1)
            for u, p in ((.08, .46), (.61, .92)):
                window(x(u), x(p), y + .56, y + 2.18, .083, 4, "65575a" if east else "575855", "8f8577")
            block(left, right, y + .03, y + .52, .018, .29, "bc968b" if east else "b2a690")
            panel(left, right, y + .44, y + .50, .31, "7c685b")
            for u in (.02, .52, .95):
                post(x(u), y + .52, y + 2.36, .19, "d1b8a8", .16)
        if near:
            condenser(x(.78 if east else .24), 4.09, .21)
            if east:
                blade(x(.14), 1.21, 5.11, 6.23, "373335", "92918c", True)
                blade(x(.72), 1.27, 3.82, 6.39, "357367", "b0a088")
            else:
                blade(x(.19), 1.43, 3.55, 7.43, "34787e", "d4d2ba")
                blade(x(.74), 1.23, 3.68, 7.64, "456947", "c4b783")
                shade(x(.55), right, 3.34, 2.94, min(1.03, bay["clearance"] - .08), "a37d64")
                plants(x(.43), .14, 1.53)
        elif mid and not side:
            blade(x(.42), 1.21, 3.77, 6.95, "b09952" if east else "3f496e", "ece0ba")
            shade(left, x(.55), 3.21, 2.83, min(1.03, bay["clearance"] - .09), "7f8058" if east else "766363")
        return

    if node == 34:
        if tags["id"].startswith("fdc76a16"):
            opening("835143", 3.51, pier=.18)
            panel(left, right, 3.39, height, .03, "783f32")
            for k in range(23):
                line = 3.4 + .149 * k
                panel(left, right, line, line + .026, .047, "633b33")
            block(left, right, 3.19, 3.43, .034, .22, "563b30")
            block(left, right, height - .39, height - .26, .07, .32, "4d352e")
            bay["metal_roof"] = True
            bay["roof_color"] = "774637"
            if bay["secondary"]:
                a, b = x(.11), x(.61)
                shutter(a, b, 2.11, "756557", "453e39", back + .16)
                panel(left, x(.11), .06, 3.45, .14, "995542")
                for k in range(13):
                    t0, t1 = k / 13, (k + 1) / 13
                    p, q = a + (b - a) * t0, a + (b - a) * t1
                    y0, y1 = 2.12 + .94 * math.sin(t0 * math.pi), 2.12 + .94 * math.sin(t1 * math.pi)
                    polygon([(p, y0, .149), (p, 3.44, .149), (q, 3.44, .149), (q, y1, .149)], "9a5943")
                    polygon([(p, y0, .161), (p, y0 + .13, .161), (q, y1 + .13, .161), (q, y1, .161)], "b27960")
                window(x(.12), x(.69), 4.23, height - .79, .085, 6, "4c3931", "665349", True)
                for u in (.10, .63, .71, .93):
                    post(x(u), .07, height - .22, .16, "624436", .139)
                plants(x(.71), .16, 1.72)
            else:
                for u in (.08, .51):
                    window(x(u), x(u + .34), 4.31, 5.81, .09, 4, "48342d", "946151", True)
                    shutter(x(u), x(u + .36), 2.61, "784939", "563b35", -.23)
                shade(left, right, 3.41, 2.94, bay["clearance"] - .08, "bfa06e", edge="d8c5a5")
                for u in (.13, .66):
                    post(x(u), .12, 3.03, .27, "765243", .095)
            return
        opening("c9b8ad", 3.34, pier=.22)
        storeys(3.74, ((.04, .82),))
        window(x(.12), x(.91), .13, 2.82, back + .17, 4, "403c43", "a19b8c")
        if bay["relative"].real > 10:
            shade(left, right, 3.33, 2.95, bay["clearance"] - .07, "79655c")
            if bay["relative"].real < 16:
                condenser(x(.23), 4.43, .14)
                panel(x(.68), right - .18, .18, 2.36, -.44, "756452")
                plants(x(.22), .11, 1.27)
            else:
                goods(x(.09), x(.54), .63, -.43, 3, 4, ("876747", "ac7044", "605239"))
            return
        block(left, right, 2.86, 3.89, .013, .28, "2b2c44")
        panel(left, right, 2.79, 3.04, .29, "e9e4cf")
        goods(x(.16), x(.91), .76, -.52, 2, 6, ("b6b3a2", "cfbd83", "cad4cd"))
        blade(right - .16, 1.15, 3.89, 7.04, "29283b", "b9a57e")
        block(left + .14, x(.24), .11, 2.88, -.35, .05, "a9a8a3")
        panel(left + .11, x(.24), 3.07, 3.81, .32, "9e3534")
        for j in range(3):
            u = x(.35 + j * .188)
            panel(u, u + .47, 2.57, 3.01, .33, ("d4d5ca", "b6b2aa", "c4b283")[j])
            disc(u + .24, 2.79, .36, .133, "706961")
        plants(x(.24), .11, 1.38)
        return

    if node == 37:
        back = -min(1.89, bay["depth"] * .41)
        opening("a68d74", 3.14, pier=.24)
        storeys(3.5, ((.08, .43), (.49, .92)), bars=True, balcony=True)
        if heading == 57 and abs(offset) < 2:
            window(x(.17), x(.79), .16, 2.62, back + .12, 4, "4f5146", "6c5a4c")
            pitched_eave(left, right, 3.31, 1.19, .27, "665e51", "403a36")
            block(left, right, 3.4, 4.41, .15, .39, "564f4a")
            for k in range(14):
                post(left + .12 + k * .074, .11, 2.67, .06, "b49459" if k % 2 else "8f774c", .062)
            post(.08, 2.04, 3.17, .03, "cdb379", .04)
            disc(.08, 2.41, .17, .22, "ac4638")
            for u in (.29, .75):
                block(x(u) - .21, x(u) + .21, .44, .52, back + .16, -.33, "44734e")
                post(x(u) - .16, .16, .48, -.34, "597655")
                post(x(u) + .16, .16, .48, -.34, "597655")
            plants(x(.24), .16, .82)
        elif heading == 237 and abs(offset) < 2:
            block(x(.53), x(.59), .07, 3.23, back, .082, "b39360")
            panel(left, x(.55), 2.47, 3.62, .28, "d1cec3")
            block(x(.55), right, 2.92, 3.64, .03, .28, "34516a")
            panel(x(.57), right, 3.08, 3.13, .31, "c6a65c")
            window(x(.62), x(.94), .18, 2.57, back + .14, 4, "484846")
            shutter(left + .23, x(.52), 2.36, "434647", "373634", back + .17, bottom=1.92)
        else:
            window(x(.11), x(.85), .13, 2.73, back + .069, 5, "433c32", "9f8970")
            block(left, right, 2.94, 3.71, .02, .31, "324f63" if heading == 147 else "544233")
            shade(left, right, 3.10, 2.68, min(bay["clearance"] - .07, 1.31), "82705c")
            if heading == 57:
                for k in range(12):
                    post(x(.73 + .018 * k), .13, 2.33, .09, "a28247", .059)
                blade(x(.65), 1.17, 3.69, 6.41, "3a6251", "bfa66e")
            else:
                goods(x(.08), x(.33), .53, -.09, 3, 4, ("895b46", "a57144", "ba9868"))
        return

    if node == 136 and heading == 327:
        opening("ab705e", 2.97, pier=.19)
        bay["wall_color"] = "b87c6a"
        shutter(left + .21, right - .18, 2.76, "9d9995", "5a5754", -.19)
        block(left + .11, right - .09, 2.76, 3.03, -.02, .16, "8b8684")
        panel(left, right, 3.02, min(4.79, height), .032, "b36c5c")
        for k in range(12):
            y = 3.08 + k * .128
            panel(left, right, y, y + .02, .056, "845243")
        for u in (left + .14, right - .14):
            post(u, .15, 3.03, .061, "514242", .16)
            for k in range(13):
                y = .17 + k * .176
                panel(u - .08, u + .08, y, y + .018, .09, "8d7666")
        block(right - .32, right - .024, 1.12, 2.38, 0, .18, "9b8c7e")
        for k in range(3):
            disc(right - .17, 1.54 + k * .31, .222, .105, "514740")
        block(left + .023, left + .29, .72, 1.11, -.04, .18, "46765c")
        condenser(right - .77, 3.68, .12)
        if layers > 1:
            window(x(.16), x(.68), 4.78, 5.96, .037, 3, "5a514e", dark)
        if layers > 2:
            window(x(.19), x(.88), 7.24, 8.93, .05, 4, "514646", steel, True)
        return

    if node == 136 and heading == 147:
        if tags["id"].startswith("314bfec5"):
            opening("746355", 3.15, pier=.12)
            shutter(left + .23, x(.58), 2.76, "7d7769", "514c42", -.31)
            for k in range(17):
                y = .11 + k * .17
                panel(x(.60), right, y, y + .157, -.05, ("886350", "644435", "735441")[k % 3])
            panel(left, right, 3.18, height, .024, "b8b0a0")
            post(x(.61), .09, height, .13, "544638", .13)
            return
        back = -min(2.07, bay["depth"] * .41)
        opening("d1cbb9", 2.96, (x(.36), x(.74)), .16)
        for a, b, tone in ((.02, .35, "b36032"), (.37, .72, "b54634"), (.75, .98, "ccc7b7")):
            block(x(a), x(b), 2.61, 3.27, 0, .191, tone)
            panel(x(a), x(b), 2.54, 2.62, .20, "403f40")
            window(x(a + .02), x(b - .02), .14, 2.43, back + .03, 3, "4a4038", "6c6257")
        goods(x(.06), x(.29), .21, back + .64, 3, 3, ("a97a63", "936b48", "c6b593"))
        block(x(.4), x(.56), .12, 1.71, back + .28, -.57, "ab3d37")
        panel(x(.42), x(.54), .32, 1.63, -.51, "dad8cf")
        block(x(.58), x(.71), .15, 1.27, back + .41, -.58, "b7ac94")
        panel(x(.61), x(.69), .77, 1.1, -.54, "535454")
        for u, tone in ((.79, "b5a48b"), (.86, "e5d7c6"), (.93, "777a85")):
            p = x(u)
            post(p, .13, 1.41, .06, steel, .051)
            polygon([(p - .24, .56, .07), (p - .15, 1.41, .075), (p + .17, 1.41, .075), (p + .24, .56, .07)], tone)
            disc(p, 1.59, .083, .15, "c89a77")
        if layers > 1:
            storeys(3.51, ((.09, .46), (.62, .86)))
        return

    if node == 136:
        distance = bay["relative"].real
        back = -min(1.75, bay["depth"] * .32)
        if offset > 6:
            opening("c9c5b8", 2.96, pier=.11)
            window(left + .13, right - .13, .17, 2.58, back + .08, 3, "403532", dark)
            block(left, right, 2.64, 3.18, .01, .16, "b26940")
            shade(left, right, 2.78, 2.59, .81, "bb712f")
            block(x(.12), x(.45), .08, 1.02, -.71, -.12, "a66b44")
            goods(x(.52), x(.89), .28, -.36, 4, 3, ("a99172", "a97248", "d6b977"))
            return
        shop = offset < 0
        near = distance < 9
        wall = "9e614b" if shop else "d1b591"
        opening(wall, 3.12, pier=.22)
        storeys(3.52, ((.15, .83),), bars=shop)
        window(left + .28, right - .26, .18, 2.82, back + .07, 5, "443935", "927660")
        if shop and near:
            shade(left, right, 3.31, 2.67, bay["clearance"] - .09, "dfa64e", edge="b66530", stripe="458156")
            block(left, right, 3.27, 3.88, .02, .17, "ddd4b9")
            blade(x(.86), 1.58, 4.47, 5.64, "c6c4bb", "807659", True)
            block(x(.22), x(.68), .09, 1.06, back + .07, -.37, "74513a")
            panel(x(.24), x(.66), .46, .93, -.33, "534f46")
            goods(x(.29), x(.59), 1.09, -.47, 2, 5, ("90774f", "bf9c64", "895c41"))
            panel(x(.14), x(.26), .21, 1.73, -.019, "ead69a")
            disc(x(.20), 1.78, .032, .23, "a37d49")
        elif shop:
            block(left, right, 3.14, 3.79, .01, .24, "824b38")
            shade(left, right, 3.27, 3.01, 1.21, "c3bea5", stripe="6c9e8e")
            condenser(x(.87), 4.15, .21)
            for u in (.12, .23, .73, .91):
                plants(x(u), .082, 1.51 - .55 * u)
        else:
            block(left, right, 2.76, 3.92, 0, .29, "403832")
            panel(x(.07), x(.46), 1.03, 2.73, -.32, "a5623b")
            for k in range(3):
                u = x(.16 + .105 * k)
                disc(u, 1.87, -.21, .36, "dab379")
                for j in range(4):
                    disc(u + .137 * math.sin(j * 1.57), 1.89 + .11 * math.cos(j * 1.57), -.18, .098, ("81522c", "a95229", "bc986f", "577145")[j])
            blade(x(.66), 1.31, 3.14, 4.26, "a25c31", "d2ad75", True)
            panel(x(.71), x(.84), 2.98, 3.68, .32, "ac9e83")
            block(x(.63), x(.91), .11, .91, back + .31, -.17, "ae7953")
        return

    if node == 19 and heading == 329:
        opening("d3bd94", 3.37, pier=.25)
        window(x(.11), x(.87), .12, 2.86, back + .07, 4, "332d2b", "72644b")
        storeys(3.45, ((.08, .90),))
        block(left, right, 2.89, 3.53, 0, .17, "d9c9af")
        panel(right - .93, right - .32, .36, 2.78, .085, "a63726")
        panel(right - .89, right - .36, .49, 2.64, .109, "e7d9b6")
        for u in (.062, .87):
            block(x(u) - .063, x(u) + .063, .15, 2.91, back, .062, "aa884d")
        block(x(.08), x(.60), .17, .94, back + .14, -.32, "6b5642")
        panel(x(.11), x(.55), .51, .89, -.28, "584748")
        return

    if node == 19:
        back = -min(1.81, bay["depth"] * .39)
        distance = bay["relative"].real
        awning = offset > 0 and heading == 59
        red = offset < 0 and distance < 9
        paint = "b57660" if red else "c3b5a2"
        opening(paint, 3.29, pier=.19)
        window(left + .24, right - .22, .17, 2.68, back + .06, 5, "49403b", steel)
        if awning:
            storeys(3.41, ((.24, .58),))
            for j in range(18):
                a, b = x(j / 18), x((j + 1) / 18)
                tone = ("d8d6ce", "7190ad", "c8a6a1")[j % 3]
                shelf(a, b, -.03, .58, 3.69, tone, False, -.64)
                panel(a, b, 2.57, 3.06, .58, tone, False)
                panel(a, b, 2.57, 2.61, .594, "cab5a6")
            for u in (left, right):
                polygon([(u, 3.69, 0), (u, 3.05, .58), (u, 2.57, .58), (u, 2.91, 0)], "6b8d9e")
            for u in (.04, .46, .95):
                post(x(u), .08, 3.09, .45, "594b40", .081)
                polygon([(x(u), 1.86, .46), (x(u), 2.01, .46), (x(u), 3.21, -.91), (x(u), 3.11, -.91)], dark)
            for a, b in ((.06, .43), (.49, .91)):
                block(x(a), x(b), .13, 1.03, back + .14, .026, "795436")
                panel(x(a), x(b), .31, .89, .06, "d6ae39")
                panel(x(a), x(b), 2.14, 2.48, .18, "e0be52")
                for u in (a + .04, b - .04):
                    post(x(u), 1.01, 2.89, .14, steel, .044)
                for j in range(7):
                    u = x(a + (b - a) * (j + .5) / 7)
                    block(u - .119, u + .119, 1.06, 1.29 + .031 * (j % 4), -.42, -.03, ("bd7446", "b96f45", "d8b978")[j % 3])
                    panel(u - .072, u + .072, 1.15, 1.21, -.013, "efddbb")
            for j in range(7):
                u = x(.55 + j * .036)
                post(u, 1.65 - .063 * (j % 4), 2.18, .092, "a74a35", .081)
        else:
            for j in range(1, layers):
                y = 3.34 + (j - 1) * (height - 3.34) / (layers - 1)
                for u in (.15, .57):
                    window(x(u), x(u + .24), y + .63, y + 2.16, .077, 2, "69544b", steel)
                    if red:
                        for k in range(8):
                            h = y + .66 + k * .175
                            panel(x(u), x(u + .24), h, h + .089, .132, "aba799")
            fascia = "942c35" if red else "b49e7e" if heading == 149 else "6a6655"
            block(left, right, 2.81, 3.69, .02, .34, fascia)
            if red:
                blade(x(.43), 1.02, 3.88, 6.82, "842939", "b79374")
            for u in (.07, .9):
                block(x(u) - .109, x(u) + .109, .18, 2.83, -.38, .074, "b39a64")
                for k in range(10):
                    y = .23 + k * .241
                    panel(x(u) - .11, x(u) + .11, y, y + .024, .093, "88744f")
            block(x(.14), x(.84), .14, 1.01, back + .35, -.38, "654330")
            panel(x(.16), x(.82), .41, .97, -.35, "414244")
            for j in range(12):
                u = x(.19 + .055 * j)
                panel(u - .036, u + .036, .61, .71, -.31, "debb73")
            if distance > 9:
                plants(x(.13), .19, 1.31)
                plants(x(.81), .17, .79)
        return

    if tags["id"].startswith("3831513f"):
        bend = "curve" in bay
        fascia = "705375"
        bay["wall_color"] = "b6b1be"
        bay["roof_color"] = "514f54"
        recess = -.28 if bend else -.96
        panel(left, right, .03, 3.09, recess, "494447", False)
        shelf(left, right, recess, .18, .081, "8c8883", False)
        shelf(left, right, .19, recess, 3.11, "5a5355", False)
        panel(left, right, 3.08, height, .024, "b6b1be", False)
        if bend:
            block(left, left + .119, .04, 3.21, recess, .087, "c1bec1")
            panel(left + .07, right - .07, .31, 2.91, recess + .023, "474f55")
            panel(left + .07, right - .07, 2.36, 2.42, recess + .055, steel)
            panel(left, right, .07, .29, recess + .036, "767276")
            post(x(.54), .29, 2.38, recess + .074, "918f91", .046)
            panel(left + .12, right - .08, .78, .83, recess + .081, "8a858b")
        else:
            for i in range(2):
                a, b = x(.015 + .5 * i), x(.483 + .5 * i)
                window(a, b, .21, 2.82, recess + .062, 4, "40474a", "b5b1a4")
                block(a - .13, a + .13, .06, 3.27, recess, .16, "c4c0bf")
                panel(a, b, .13, .61, recess + .124, "756d71")
            block(right - .18, right, .06, 3.21, recess, .16, "b6b3b8")
            plants(x(.14), .12, 1.23)
        for floor in (0, 1):
            y = 4.28 + floor * 2.92
            panel(left, right, y, y + 1.61, .053, "51515a", False)
            n = 1 if bend else max(2, round(width / 1.21))
            for k in range(n):
                a, b = x(k / n), x((k + 1) / n)
                glass = ("6c8088", "93acb3", "69747a", "5e646a")[(k + floor + bay.get("curve", 0)) % 4]
                panel(a + .086, b - .082, y + .03, y + 1.53, .076, glass)
                post(a, y, y + 1.61, .122, "adaab0", .14)
                panel(a, b, y + 1.54, y + 1.59, .14, "564d58")
                panel(a + .076, b - .073, y + 1.24, y + 1.29, .101, "655e67")
                post((a + b) * .5, y + .03, y + 1.54, .113, "716b76", .046)
                if (k + floor + bay.get("curve", 0)) % 3 == 1:
                    panel(a + .118, (a + b) * .5 - .032, y + .05, y + 1.23, .092, "a2b6bd")
            block(left, right, y - .056, y + .018, .03, .16, "8d838e")
            for j in range(3):
                line = y - .16 - j * .081
                panel(left, right, line, line + .033, .054, "88838c")
        extension = math.tan(math.pi / 20) if bend else 0
        for low, high, z, color in ((3.04, 3.19, .27, "786578"), (3.19, 3.96, .21, fascia), (3.94, 4.07, .29, "aba3ad"),
                                    (5.98, 6.07, .19, "989298"), (8.98, 9.17, .19, "9a929b")):
            lip = z * extension
            panel(left - lip, right + lip, low, high, z, color, False)
            polygon([(left - lip, low, z), (left, low, .01), (right, low, .01), (right + lip, low, z)], "655d66")
        roof = height + 1.55
        lip = extension * 1.10
        polygon([(left, roof + .14, -1.68), (right, roof + .14, -1.68), (right + lip, roof, 1.10), (left - lip, roof, 1.10)], "514e50")
        panel(left - lip, right + lip, roof - .17, roof + .018, 1.10, "626066", False)
        panel(left, right, height, roof + .08, -.84, "48464c")
        for k in range(3 if bend else 8):
            p = x((k + .5) / (3 if bend else 8))
            shelf(p - .034, p + .034, -.61, 1.08, roof - .032, "342f32", tilt=-.077)
        edge = extension * .24
        panel(left - edge, right + edge, 3.31, 3.38, .24, "584362")
        panel(left - edge, right + edge, 3.77, 3.82, .24, "98809a")
        for u in ((.07,) if bend else (.07, .43, .89)):
            post(x(u), height - .28, roof, .19, "49484c", .096)
            polygon([(x(u), height, .22), (x(u), height + .12, .22), (x(u), roof - .09, 1.05), (x(u), roof - .17, 1.05)], "6d676c")
        if not bend and abs(offset) < 6:
            blade(x(.68), 1.12, 4.11, 6.48, "644a7a", "a595a2")
            blade(x(.68), 1.21, 6.61, 7.55, "38383f", "88858a", True)
        return

    if node == 20 and heading == 57:
        back = -min(1.84, bay["depth"] * .37)
        opening("c5bba9", 3.44, pier=.25)
        window(x(.23), x(.91), .16, 2.72, back + .04, 5, "3d3837", "72635a")
        storeys(3.75, ((.16, .56), (.62, .88)), bars=True)
        block(left, right, 3.07, 3.99, .01, .34, "3b5688")
        panel(left, right, 3.91, 4.00, .35, "dbccb1")
        blade(right - .19, 1.34, 3.73, 6.79, "24417e", "e3dbc1")
        panel(left + .04, right - .04, 3.11, 3.18, .364, "d0b674")
        for u in (.08, .37, .62, .90):
            p = x(u)
            shelf(p - .048, p + .048, .16, .77, 4.11, "554f44")
            block(p - .085, p + .085, 4.025, 4.18, .67, .82, "807967")
            shelf(p - .071, p + .071, .656, .79, 4.017, "e7ddbe")
        shade(left, right, 3.33, 2.63, bay["clearance"] - .07, "d9bc87", edge="9d7552", stripe="ebe0cb")
        for u in (.05, .96):
            block(x(u) - .15, x(u) + .15, .07, .69, -.03, .12, "77665a")
            for k in range(5):
                post(x(u) - .12 + k * .06, .69, 3.32, .07, "8c8270", .018)
        clothing_rail(x(.09), x(.42), .42, ("534349", "58495d", "62505a", "736360", "343137", "473840", "3f454c", "725965"))
        clothing_rail(x(.56), x(.91), -.32, ("715143", "817466", "785350", "624d6c", "4a4b54", "737279", "454355"))
        for u, tone in ((.51, "e8e4d7"), (.90, "715568")):
            p = x(u)
            block(p - .021, p + .021, .1, .81, .33, .381, steel)
            shelf(p - .19, p + .19, .17, .54, .12, steel)

            def form(level, radius, k):
                return p + radius * math.cos(k * math.pi / 3), level, .37 + radius * math.sin(k * math.pi / 3)

            for j in range(6):
                for y0, y1, r0, r1, color in ((.48, .96, .293, .144, tone), (.96, 1.45, .144, .231, tone),
                                          (1.45, 1.56, .231, .070, tone), (1.56, 1.68, .063, .063, "ba956c")):
                    polygon([form(y0, r0, j), form(y1, r1, j), form(y1, r1, j + 1), form(y0, r0, j + 1)], color)
            for s in (-1, 1):
                polygon([(p, .97, .51), (p + s * .14, 1.0, .46), (p + s * .15, 1.42, .49), (p, 1.5, .57)], tone)
            panel(p - .18, p + .18, .94, 1.02, .512, "836150" if u < .8 else "403034")
        plants(right - .29, .14, .85)
        return

    if node == 20 and heading == 327:
        back = -min(2.07, bay["depth"] * .37)
        if offset < 0:
            opening("a09881", 3.23, pier=.21)
            storeys(3.51, ((.12, .46), (.56, .91)), bars=True, balcony=True)
            window(x(.28), right - .16, .18, 2.91, back + .09, 5, "433831", "938978")
            block(x(.37), right - .41, .08, 1.09, back + .14, -.28, "d5c6ac")
            for i in range(14):
                post(x(.39 + i * .038), .11, 1.02, -.25, "a89a87", .023)
            panel(x(.38), right - .4, 1.05, 1.15, -.21, "815447")
            shelf(left, right, .01, .96, 3.15, "a57348", False)
            for i in range(4):
                shelf(x(.24), right - .4, .05 + i * .22, .116 + i * .22, 3.12, "f8ecd1")
            block(left, right, 3.15, 3.4, 0, .98, "424450")
            panel(x(.39), right - .26, 3.41, 4.29, .82, "d0d4c6")
            panel(x(.39), right - .26, 3.47, 3.67, .84, "548774")
            post(x(.48), .13, 2.91, -.12, steel, .031)
            post(x(.86), .13, 2.91, -.12, steel, .031)
            block(right - .11, right + .53, .045, height, -.16, .043, "b6aa92")
            shelf(right - .21, right + .53, back, .082, .13, "8b7c69")
            goods(x(.47), x(.73), 1.18, -.44, 1, 3, ("a68064", "927d67", "b79068"))
            return
        if offset < 6.4:
            a, b = left + .23, x(.57)
            opening("d5d7d3", 3.15, (x(.61),), .22)
            shutter(a, b, 2.51, "263633", "172523", back + .26)
            block(left, x(.64), 2.91, 3.38, -.1, .041, "d6d8d4")
            shelf(left, x(.64), back, .035, 2.89, "323033")
            for j in range(5):
                u = a + (b - a) * (j + .5) / 5
                shelf(u - .077, u + .077, -.57, -.45, 2.858, "f8e9be")
            block(a + .32, a + 1.03, .13, .91, back + .65, -.41, "898474")
            panel(a + .36, a + .97, .65, .79, -.38, "c2bda8")
            block(a + 1.16, a + 1.82, .14, 1.32, back + .71, -.63, "95a485")
            for k in range(3):
                block(a + 1.19, a + 1.73, 1.32 + k * .132, 1.44 + k * .132, -1.11, -.71, "af8757")
            shelf(a + 1.15, a + 1.96, -.71, -.09, .84, "bfc0b5")
            for s in (-1, 1):
                z = a + 1.55
                polygon([(z + .24 * s, .1, -.12), (z + .19 * s, .1, -.12), (z - .24 * s, .84, -.12), (z - .19 * s, .84, -.12)], steel)
            block(b - .44, b - .14, .09, .62, -.48, -.19, "364e86")
            panel(left, x(.65), 3.38, 4.35, .16, "37343d")
            for c in (left + .09, x(.54)):
                for i in range(3):
                    for j in range(4):
                        u = c + .122 * i
                        y = 3.46 + .2 * j
                        panel(u, u + .055, y, y + .055, .184, "b3955d")
            panel(x(.64), right - .12, .17, 3.25, back + .08, "974d3a")
            panel(x(.68), right - .36, .33, 2.43, back + .12, "ca945a")
            pitched_eave(x(.64), right, 3.44, 1.45, .17, "b5b5a8", "747368")
            block(x(.64), right, 3.41, height, 0, .14, "999793")
            for k in range(14):
                y = 3.46 + k * .196
                panel(x(.64), right, y, y + .025, .18, "605f60")
            for y in (3.9, 4.91):
                condenser(right - .57, y, .19)
            blade(right - .17, 1.27, 4.21, 6.88, "334d7a", "cac2a9")
            for s in (-1, 1):
                for i, (y0, y1, frame) in enumerate(((3.46, 4.18, "d19f41"), (3.57, 4.08, "366b71"), (3.91, 4.01, "bdceb9"))):
                    face = right - .17 + s * (.11 + .018 * i)
                    z = .36 + .042 * i
                    polygon([(face, y0, z), (face, y1, z), (face, y1, 1.18 - .042 * i), (face, y0, 1.18 - .042 * i)], frame)
            panel(right - .28, right - .06, 3.46, 4.18, 1.18, "a67d37")
            shelf(right - .28, right - .06, .36, 1.18, 3.46, "7a6846")
            block(left - .016, x(.62), 4.34, 4.54, .04, .208, "c8c3ab")
            panel(left + .04, x(.61), 4.37, 4.48, .225, "406857")
            panel(x(.65), right - .19, 3.12, 3.37, .13, "d7ddca")
            panel(x(.65), right - .19, 3.13, 3.21, .151, "4c755f")
            return
        opening("b1a48d" if offset < 13 else "988a73", 3.11, pier=.17)
        storeys(3.35, ((.09, .91),), bars=True)
        if offset < 13:
            shutter(left + .19, x(.7), 2.72, "175766", "103f4d", -.23)
            panel(x(.72), right - .13, .13, 2.62, -.26, "3b3433")
            goods(x(.74), right - .21, .54, -.12, 4, 4, ("cbc9aa", "56878d", "997049", "ab6154"))
        else:
            window(left + .22, right - .21, .18, 2.65, back + .12, 4, "4e4637")
            goods(x(.15), x(.53), .34, -.27, 3, 5, ("ae8767", "705a3a", "b7947a", "c4ad87"))
        reach = min(1.92, bay["clearance"] - .05)
        shade(left, right, 3.14, 2.78, reach, "248bc4")
        for j in range(8):
            a, b = x(j / 8), x((j + 1) / 8)
            polygon([(a, 3.15, 0), (a, 2.79, reach), (b, 2.79, reach)], "3b9ed2" if j % 2 else "338fc0")
        for u in (left + .12, right - .13):
            polygon([(u, 3.12, .04), (u, 2.42, .04), (u, 2.56, reach - .01), (u, 2.79, reach - .01)], "257cb4")
        return

    if node == 20 and heading == 147:
        back = -min(2.11, bay["depth"] * .38)
        opening("d2c8ad", 3.36, pier=.22)
        if offset < 0:
            panel(x(.32), right - .13, .15, 2.85, back + .11, "ccc2a7")
            window(x(.38), x(.66), .73, 2.27, back + .136, 2, "aba894")
            block(x(.67), x(.91), .11, 2.41, back + .16, back + .22, "403d38")
            post(x(.73), .94, 1.41, back + .246, steel, .039)
            window(left + .19, x(.30), .13, 2.65, back + .19, 3, "4c4143")
            plants(x(.49), back + .46, 1.42)
            block(x(.49) - .31, x(.49) + .31, .09, .56, back + .32, back + .81, "d9d3c6")
            block(x(.29), x(.34), .07, 3.39, back, .023, "b9b2a1")
        else:
            shutter(left + .19, x(.33), 2.57, "aaa18f", "655f53", back + .46)
            block(x(.33), x(.36), .1, 3.26, back, -.31, "e0dccf")
            window(x(.36), x(.52), .16, 2.51, back + .13, 1, "464237")
            panel(left, x(.57), 2.74, 3.12, -.108, "c1aa8f")
            for k in range(7):
                disc(x(.095 + .043 * k), 2.71 + .083 * (k % 2), .186, .11, "4c6b5f" if k % 2 else "d49c85")
            panel(x(.58), right, 2.73, 3.28, .067, "813737")
            goods(x(.61), right - .23, .29, -.32, 4, 5, ("9e6a4c", "ac5544", "b09275"))
            disc(x(.78), 2.48, .11, .16, "af4330")
            for row in range(9):
                for col in range(8):
                    a = left + .04 + col * .48
                    z = back + .06 + row * .24
                    shelf(a, a + .46, z, z + .226, .081, ("826e60", "ac9c85", "c8bead", "d4cbb9", "ab9886", "cbad9e", "e1cfba")[(row * 3 + col * 5 + row * col) % 7])
        block(left, right, 2.69, 3.48, 0, .14, "b3b1a9")
        for j in range(1, layers):
            y = 3.48 + (j - 1) * (height - 3.48) / (layers - 1)
            for k in range(3):
                a, b = x((k + .045) / 3), x((k + .955) / 3)
                panel(a, b, y, y + .75, .04, "c39f87" if k % 2 else "a6a8a5")
                window(a + .13, b - .14, y + .84, y + 2.35, .043, 2, "6f7a76", "5c554f")
                post(b, y, y + 2.36, .077, "b69881", .15)
                if k % 2:
                    for r in range(7):
                        panel(a, b, y + .12 * r, y + .12 * r + .016, .057, "8a6a58")
            if j == 1:
                condenser(x(.71), y + .85, .08)
        return

    if node == 21 and heading == 150:
        side = bay["secondary"]
        lane_shop = tags["id"].startswith("21-150-")
        if lane_shop and bay["relative"].real > 14:
            opening("d4c8a8", 2.64, pier=.23)
            storeys(2.94, ((.09, .48), (.54, .91)))
            window(x(.16), x(.56), .67, 2.21, -.15, 3, "484540", steel, True)
            panel(x(.63), x(.88), .14, 2.38, -.12, "756851")
            for u in (.14, .91):
                post(x(u), height - .14, height + .86, .06, "6b665e", .071)
            for y in (height + .18, height + .81):
                panel(x(.14), x(.91), y, y + .055, .08, dark)
            return
        if side:
            wall = "e0d2af" if lane_shop else "d6c6a5"
            bay["wall_color"] = wall
            panel(left, right, .01, height, .018, wall, False)
            panel(left, right, .01, .31, .05, "99917a")
            if lane_shop:
                post(left + .11, .09, height, .07, "a69e84", .098)
                condenser(left + .71, 1.03, .04)
                block(left + .29, left + 1.39, .09, .51, 0, .26, "74846a")
                for k in range(6):
                    panel(left + .33, left + 1.31, .13 + .059 * k, .15 + .059 * k, .28, "98b49e")
                panel(left + .21, left + .43, 1.83, 2.56, .08, "a68f6a")
            else:
                width_end = max(left + .29, right - 4.4)
                panel(width_end, right, .12, 3.64, .05, "c4bc9e")
                for i in range(27):
                    post(width_end + (right - width_end) * (i + .5) / 27, .18, 3.64, .071, "918674", .027)
                panel(width_end, right, 1.86, 2.35, .103, "705e4b")
                for i in range(30):
                    post(width_end + (right - width_end) * (i + .5) / 30, 1.86, 2.35, .129, "a6957b", .046)
                block(width_end, right, 3.62, 3.71, .01, .14, "6e5a4c")
                panel(x(.27), x(.30), 2.01, 2.40, .10, "786f5a")
                plants(right - .36, .042, 1.68)
            return
        if lane_shop:
            back = -min(2.28, bay["depth"] * .46)
            opening("cbbca5", 3.47, pier=.17)
            shutter(x(.27), right - .19, 2.83, "928778", "514639", back + .16)
            panel(left + .18, x(.25), .11, 2.76, back + .13, "383b35")
            shelf(left + .14, right - .12, back, .05, .087, "9d876c")
            for i in range(10):
                y = .17 + i * .14
                panel(left + .18, x(.25), y, y + .065, back + .16, "5c5547")
            for i in range(3):
                u = x(.22 + i * .07)
                block(u - .11, u + .11, .09, .79, back + .44, back + .71, "8d918e")
                block(u - .09, u + .09, .79, .86, back + .46, back + .69, "6b6960")
                post(u, .84, .96, back + .64, "a23b2a", .10)
            block(left + .23, x(.19), .08, 1.25, back + .23, -.45, "746252")
            goods(left + .24, x(.19), 1.29, -.54, 2, 4, ("76523b", "985942", "7c9b54", "c6aa70"))
            pitched_eave(left, right, 3.75, 1.62, .17, "6d665f", "443b36", 6)
            for u in (.23, .69):
                shelf(x(u) - .53, x(u) + .53, .23, .35, 3.42, "eee2bc")
            for j in range(8):
                t0, t1 = j / 8, (j + 1) / 8
                a, b = left + .04 + (width - .43) * t0, left + .04 + (width - .43) * t1
                sag0, sag1 = .116 * math.sin(math.pi * t0), .116 * math.sin(math.pi * t1)
                for y0, y1, tone in ((2.36, 2.73, "8f904c"), (2.73, 3.04, "e5dfcf"), (3.04, 3.082, "8d8772")):
                    polygon([(a, y0 - sag0, 1.55 + sag0), (a, y1 - sag0, 1.55 + sag0),
                             (b, y1 - sag1, 1.55 + sag1), (b, y0 - sag1, 1.55 + sag1)], tone)
            for u in (.02, .47, .89):
                post(x(u), 2.98 if u != .47 else 2.88, 3.57, 1.54, "8a8372", .04)
            tube = [(x(.22), 3.25, .04, 0), (x(.22), 3.25, .65, 0), (x(.27), 3.22, 1.04, .9), (x(.41), 3.165, 1.16, math.pi * .5)]
            def duct(p, k, radius):
                u, y, z, turn = p
                angle = k * math.pi / 5
                return (u + radius * math.cos(angle) * math.cos(turn), y + radius * math.sin(angle),
                        z - radius * math.cos(angle) * math.sin(turn))
            for k in range(10):
                for a, b in zip(tube, tube[1:]):
                    polygon([duct(a, k, .185), duct(a, k + 1, .185), duct(b, k + 1, .185), duct(b, k, .185)], "a7a49a" if k % 2 else "92918b")
                end = tube[-1]
                polygon([duct(end, k, .185), duct(end, k + 1, .185), duct(end, k + 1, .146), duct(end, k, .146)], "ccc7b5")
                polygon([duct(end, k, .146), duct(end, k + 1, .146), duct(end, k, 0)], "302e2c")
            for u in (.05, .93):
                post(x(u), .09, 3.55, 1.52, "614f40", .083)
            for u in (.06, .14, .20):
                plants(x(u), .18, 1.31 - u)
            for i in range(1, layers):
                y = 3.71 + (i - 1) * (height - 3.71) / (layers - 1)
                window(x(.042), x(.53), y + .47, y + 2.04, .035, 5, "655f56", "d5cbad")
                folding_grille(x(.034), x(.55), y + .46, y + 2.1, .189)
                panel(x(.04), x(.57), y + .21, y + .26, .09, "a46154")
                for j in range(5):
                    panel(x(.02), x(.55), y + .05 + j * .075, y + .066 + j * .075, .129, "8d8176")
                polygon([(x(.23), y + .082, .15), (x(.29), y + .41, .15), (x(.35), y + .082, .15)], "615650")
                post(x(.58), y + .01, y + 2.62, .104, "b4a389", .09)
            blade(right - .16, 1.68, 3.39, 4.31, "ece3c9", "a49d90", True)
        else:
            opening("cdbd9c", 3.35, pier=.17)
            storeys(3.42, ((.05, .42), (.46, .93)), bars=True)
            window(left + .24, x(.63), .23, 2.74, back + .13, 5, "564d43")
            if bay["index"] == 0:
                goods(x(.68), right - .24, .36, back + .65, 4, 4, ("bf905b", "8a5451", "bda283"))
            else:
                block(x(.69), x(.89), .09, 1.06, back + .11, -.41, "8c7462")
                window(x(.69), x(.89), 1.09, 2.71, -.53, 4, "564846")
            pitched_eave(left, right, 3.32, .59, .16, "8e836f", "4e4c46")
            if bay["index"] == 0:
                block(left + .03, left + .76, .51, 2.82, .02, .10, "ebe0c5")
                panel(left + .59, left + .71, .65, 2.71, .14, "9e4837")
                plants(left + .53, .17, 1.04)
        return

    if node == 21 and heading == 60:
        garage = bay["index"] == 1
        back = -min(2.34, bay["depth"] * .47)
        opening("c3b6a0" if garage else "b2aea4", 3.63, pier=.26)
        if garage:
            window(left + .31, right - .31, .26, 2.88, back + .12, 8, "473f3c", "827569", True)
            block(left + .19, right - .19, .09, .82, back + .08, back + .35, "695949")
            block(x(.52), x(.55), .09, 3.62, back + .48, .04, "c5b4a1")
            for u in (.21, .52, .88):
                post(x(u), .05, 3.54, .16, "74665c", .09)
                shelf(x(u) - .49, x(u) + .49, .48, .61, 3.41, "eee7d7")
        else:
            window(x(.11), x(.83), .28, 2.58, back + .08, 5, "393b42")
            goods(x(.07), x(.46), .36, -.42, 3, 5, ("80554e", "837965", "b6ada3", "687c8d"))
            for i in range(9):
                u = x(.49 + .05 * i)
                hem = 1.05 + .12 * (i % 3)
                post(u, 2.48, 2.87, .055, "968771", .022)
                polygon([(u - .19, hem, .024), (u - .16, 2.52, .024), (u + .16, 2.52, .024), (u + .20, hem, .024)], ("273a67", "354c7b", "263b59")[i % 3])
                post(u - .08, hem, 2.36, .045, "455477", .026)
        reach = 2.81 if garage else 2.28
        pitched_eave(left, right, 3.71, reach, .33, "72675e", "493f38", 9)
        panel(left, right, 3.19, 3.42, reach, "605751")
        for i in range(1, layers):
            y = 3.65 + (i - 1) * (height - 3.65) / (layers - 1)
            if garage:
                window(x(.06), x(.92), y + .65, y + 2.39, .065, 6, "5f5851", "baafa2")
                for k in range(4):
                    block(x(.025 + k * .31), x(.05 + k * .31), y + .06, y + 2.61, 0, .45, "d2c3ac")
                block(left, right, y, y + .73, 0, .48, "d5c7ae")
                panel(left + .27, x(.61), y + .14, y + .58, .51, "387266")
                for k in range(19):
                    u = left + .36 + k * width * .029
                    polygon([(u, y + .17, .535), (u + .048, y + .17, .535), (u + .16, y + .56, .535), (u + .11, y + .56, .535)], "609788")
                    polygon([(u + .12, y + .17, .552), (u + .173, y + .17, .552), (u + .061, y + .56, .552), (u + .01, y + .56, .552)], "639582")
                folding_grille(x(.66), x(.948), y + .68, y + 2.44, .53)
                panel(x(.63), right, y + .30, y + .38, .52, "a45447")
                panel(left, right, y + .046, y + .113, .538, "e0d5c0")
            else:
                window(x(.33), x(.72), y + .63, y + 2.28, .059, 4, "6c6657")
        if not garage:
            block(left, right, 3.18, 4.61, reach - .18, reach + .02, "b5b5b1")
            for i in range(28):
                post(x((i + .5) / 28), 3.23, 4.59, reach + .04, "8c8c89", .032)
        return

    if node == 21 and heading == 330:
        bay["roof_color"] = "875142"
        bay["wall_color"] = "d1c2a8"
        if bay["secondary"]:
            panel(left, right, .02, height, 0, "dfd1b5", False)
            panel(left, right, .02, .47, .032, "a39885")
            pitched_eave(left, right, height, .4, .19, "894b35", "6c4234")
            return
        opening("a3563f", 3.29, pier=.34)
        pitched_eave(left, right, height, .52, .29, "994f38", "723f30", 8)
        for u in (left, right - .34):
            for j in range(16):
                y = .16 + j * .188
                panel(u, u + .34, y, y + .02, .045, "bf8465")
        if tags["id"].startswith("21-330-(-21."):
            shutter(left + .34, right - .34, 2.78, "657b8d", "475867", -.47)
            radius = width / 2 - .34
            for j in range(14):
                t, v = math.pi * j / 14, math.pi * (j + 1) / 14
                a, b = radius * math.cos(t), radius * math.cos(v)
                p, q = 2.13 + .68 * math.sin(t), 2.13 + .68 * math.sin(v)
                polygon([(a, p, .025), (a, 3.31, .025), (b, 3.31, .025), (b, q, .025)], "a3563f")
                polygon([(a, p, .047), (a, p + .21, .047), (b, q + .21, .047), (b, q, .047)],
                        "8d4737" if j % 2 else "be765a")
            return
        window(x(.16), x(.92), .13, 2.57, back + .13, 4, "4d4340", "7a6854")
        if tags["id"].startswith("21-330-(-25."):
            shade(left, right, 3.24, 2.79, 1.51, "376d95", edge="b8cfdf")
            block(x(.08), x(.66), .13, .92, back, -.16, "998768")
            panel(x(.08), x(.66), .35, .85, -.12, "4d6261")
            goods(x(.09), x(.62), .99, -.12, 2, 5, ("857347", "bc8762", "c59973"))
            plants(x(.86), .06, 1.19)
        elif tags["id"].startswith("21-330-(-31."):
            shade(left, right, 3.17, 2.67, 1.52, "d7ba62", "ddcf9a", "618351")
            goods(x(.07), x(.52), .49, -.26, 4, 6, ("b27347", "b94534", "c5a453"))
            for k in range(7):
                u = x(.68) + k * .18
                post(u, .29, 1.76 + .08 * (k % 3), -.19, "ab7541", .144)
                post(u, .65, 1.18, -.17, "b53125", .15)
        else:
            goods(x(.05), x(.49), .59, back + .59, 3, 4, ("8c7259", "a38058", "b9ab87"))
            shade(left, right, 3.19, 2.81, min(1.36, bay["clearance"] - .08), "317fb0", "e0dfcb")
        return

    if node == 142 and heading == 208:
        bay["wall_color"] = "c6c396"
        bay["roof_color"] = "8e7552"
        bay["metal_roof"] = True
        panel(left, right, .015, height, 0, "c6c396", False)
        for k in range(24):
            post(x((k + .5) / 24), .05, height, .036, "ada878", .025)
        polygon([(left, height, .048), (x(.5), height + .69, .048), (right, height, .048)], "c2c294")
        for a, b, h0, h1 in ((left - .1, x(.5), height, height + .74), (x(.5), right + .11, height + .74, height)):
            polygon([(a, h0 - .064, .075), (a, h0 + .066, .075), (b, h1 + .066, .075), (b, h1 - .064, .075)], "595e41")
        return

    if node == 85:
        slot = bay["index"]
        back = -min(2.45, bay["depth"] * .39)
        opening("d2c390", 3.45, (0,), .27)
        for i, (a, b) in enumerate(((left + .17, -.16), (.16, right - .17))):
            if (slot, i) in {(0, 1), (2, 0)}:
                shutter(a, b, 2.76, "c7c1b5", "92928b", back + .33, lower="716f63", join=.24)
            else:
                window(a + .13, b - .16, .14, 2.58, back + .15, 4, "4d4946", "6c5a4c", slot == 1)
                panel(a + .09, b - .14, 1.04, 1.09, back + .24, "928069")
            panel(a, b, 2.78, 3.08, back + .23, "94836d")
            for u in (a, b):
                post(u, .18, 3.47, -.09, "66645d", .21)
                post(u, .99, 2.43, -.035, "ab3b2c", .089)
            if i == 0:
                disc((a + b) * .5, 2.55, back + .25, .134, "b9422a")
            block(a, b, 3.12, 3.45, .01, .38, "c4b68e")
            block(a, b, 3.55, 5.11, .02, .27, "e4d9b8")
            panel(a, b, 5.11, 5.97, .17, "575149")
            window(a + .52, b - .66, 5.14, 5.96, .22, 3, "4d4745", dark)
            condenser(a + .51, 4.74, .28)
            shelf(a, b, .025, 2.12, 3.24, "6c665b", False, -.08)
            panel(a, b, 3.035, 3.16, 2.11, "3e3d3a")
            for u in (a + .16, b - .16):
                polygon([(u, 3.144, 2.1), (u, 3.22, 2.1), (u, 5.54, .29), (u, 5.46, .29)], "686253")
                shelf(u - .046, u + .046, .04, 2.09, 3.08, dark, tilt=-.035)
                block(u - .067, u + .067, 5.39, 5.53, .15, .43, "554d47")
        for u in (-.09, .09):
            post(u, .19, 3.17, .06, "695f5a", .084)
        for u in (.25, .75):
            window(x(u - .19), x(u + .19), 6.36, 8.91, .084, 4, "403f3b", dark)
            block(x(u - .21), x(u + .21), 6.42, 7.06, 0, .38, "d8cca0")
            panel(x(u - .21), x(u + .21), 7.07, 7.13, .39, "766957")
        return

    if node == 221:
        distance = bay["relative"].real
        left_row = offset < 0
        red = left_row and distance < 13
        blue = not left_row and distance < 10
        wall = "ac5f49" if red else "b1ca6a" if blue else "adad99"
        back = -4.09 if red else -min(2.5, bay["depth"] * .41)
        opening(wall, 3.31, pier=.18)
        if blue:
            shutter(left + .22, right - .22, 2.82, "314c76", "223854", -.31)
            shade(left, right, 3.39, 3.14, .89, "714d3d")
            for u in (.1, .25, .38):
                block(x(u) - .18, x(u) + .18, .07, .47, -.23, .09, "804b3a")
        elif red:
            panel(left, right, .08, 3.30, back + .04, "d6c9af")
            if distance < 9:
                window(x(.14), x(.59), .86, 2.57, back + .12, 3, "52463e", "746451", True)
                window(x(.67), x(.92), .14, 2.78, back + .11, 2, "493f37", "867155")
                disc(x(.38), 2.91, back + .13, .13, "a33d2f")
                post(x(.64), 1.58, 2.67, back + .13, "a33d2f", .13)
            else:
                folding_grille(x(.13), x(.91), .13, 2.61, back + .11)
                plants(x(.66), -.62, 1.12)
            for p in (left + .11, right - .11):
                block(p - .13, p + .13, .06, 3.42, back, .064, "e1dccb")
            shade(left, right, 3.36, 3.09, 1.04, "8c654d")
        elif left_row:
            if distance < 25:
                panel(left, right, .07, 3.27, -.16, "8d8579", False)
                window(x(.16), x(.62), 1.56, 2.57, -.11, 4, "383c3b", steel, True)
                block(left, right, .07, 1.19, -.28, .11, "918874")
                for u in (.19, .42, .76):
                    plants(x(u), .25, 1.43 + u * .58)
            else:
                window(x(.11), x(.76), .16, 2.71, back + .10, 3, "454541", "b3a795")
                folding_grille(x(.64), x(.95), .09, 2.78, -.24)
                shade(left, right, 3.43, 3.08, .96, "817560")
        elif width > 9:
            shutter(x(.03), x(.46), 2.79, "858784", "6c6861", -.43)
            block(x(.47), x(.51), .08, 3.31, back, .09, "beb4a4")
            shutter(x(.51), x(.98), 2.97, "3c5279", "293856", -.21, bottom=2.64)
            window(x(.69), x(.94), .15, 2.56, back + .09, 3, "413f3b", "786857")
            goods(x(.57), x(.74), .35, -.96, 2, 5, ("8a4236", "797870", "687565"))
            for u in (.26, .38, .43, .52, .91):
                plants(x(u), -.22, .81 + .32 * u)
        else:
            window(x(.12), x(.84), .16, 2.74, back + .082, 4, "52463e", "846e55")
            shade(left, right, 3.67, 2.99, 1.03, "8a968a")
            for u in (.12, .23, .81):
                plants(x(u), .04, .99 + .34 * u)
        for j in range(1, layers):
            base = 3.34 + (j - 1) * (height - 3.34) / (layers - 1)
            if red:
                window(x(.11), x(.89), base + .55, base + 2.46, .045, 3, "514039", "6f4e46")
                block(left, right, base + .01, base + .91, 0, .48, wall)
                for q in range(12):
                    post(x((q + .5) / 12), base + .89, base + 1.25, .51, "b7ada3", .036)
                panel(left, right, base + 1.21, base + 1.27, .53, "d3c6b4")
                for q in range(5):
                    y = base + .12 + q * .15
                    panel(left, right, y, y + .017, .497, "8f4f3e")
            elif blue:
                block(left, right, base, base + 1.1, .02, .15, "b9cd8e")
                window(x(.21), x(.68), base + 1.34, base + 2.62, .19, 2, "669080")
            else:
                window(x(.23), x(.82), base + .61, base + 2.48, .066, 4, "635c53", steel)
                block(left, right, base + .14, base + .57, .02, .56, "cbc7ad")
                if j == 1:
                    condenser(x(.18), base + .39, .25)
        if red:
            bay["wall_color"] = "e3dfd1"
        return

    if node == 182 and tags["id"].startswith("b78b52f1"):
        opening("bca98c", 3.19, (x(.53),), .18)
        shutter(left + .23, x(.51), 2.97, "d2bd9f", "a68d75", -.17, lower="363b3c", join=.23)
        shutter(x(.55), x(.88), 2.97, "c8b493", "947e68", -.19, lower="36383b", join=.23)
        window(x(.89), right - .14, .05, 2.76, -.11, 2, "3a3837", dark, True)
        for u in (.24, .70):
            panel(x(u) - .15, x(u) + .14, 1.25, 1.34, -.045, "99412b")
        block(left, right, 3.09, 3.36, 0, .13, "5a5041")
        for k in range(9):
            y = 3.51 + k * .087
            panel(left, right, y, y + .015, .03, "947e68")
        window(left + .11, right - .16, 4.41, 5.99, .07, 10, "6e665b", "897869")
        for u in (.09, .36, .42, .75, .87):
            panel(x(u), x(u + .055), 4.49, 5.94, .14, "534e47")
        return

    if node in {177, 182}:
        alley = node == 182
        right_side = offset > 0
        distance = bay["relative"].real
        warehouse = node == 177 and right_side and distance < 12
        back = -min(1.75, bay["depth"] * .36)
        opening("ccbd9f" if warehouse else "ac8b77" if right_side else "a68c7a", 3.22, pier=.16)
        if warehouse:
            for u in (.31, .70):
                block(x(u) - .14, x(u) + .14, .06, 3.24, back, .15, "976554")
            shutter(x(.02), x(.30), 2.91, "716d67", "554e44", -.16)
            window(x(.34), x(.66), .11, 2.49, back + .08, 4, "54483f", "938878", True)
            shutter(x(.72), x(.98), 2.81, "42475c", "35364a", -.27)
            panel(left, right, 3.23, height, .04, "d7d2b9")
            for i in range(30):
                post(x((i + .5) / 30), 3.27, height, .071, "b7ae93", .031)
            for u in (.09, .51, .79):
                window(x(u), x(u + .13), 4.68, 5.82, .083, 2, "565451", "9f9b8f", True)
            shelf(left, right, .04, .72, height - .41, "874039", False, -.09)
            return
        window(x(.07), x(.77), .15, 2.54, back + .09, 4, "464340", "805443", True)
        if distance < 21:
            goods(x(.11), x(.42), .37, -.15, 3, 5, ("9c563a", "986b43", "d3ab6a", "976e64"))
        shade(left, right, 3.39, 2.87, 1.35, "467c93" if not right_side else "824837", edge="c8bdab", stripe="e3ccb5" if right_side else None)
        storeys(3.44, ((.11, .81),), bars=not right_side, balcony=True)
        if distance < 23 and (right_side or bay["index"] == 0):
            u = x(.91) if right_side else x(.09)
            tone = "345579" if not alley else "e4b874"
            end = 1.36 if not alley else 1.53
            for y in (3.73, 5.84):
                shelf(u - .053, u + .05, .065, end, y, "665d52")
            for t in (u - .067, u + .067):
                polygon([(t, 3.61, .32), (t, 5.93, .32), (t, 5.93, end), (t, 3.61, end)], tone)
                for y in (3.68, 5.81):
                    p = t + (.02 if t > u else -.02)
                    polygon([(p, y, .34), (p, y + .05, .34), (p, y + .05, end), (p, y, end)], white)
            panel(u - .067, u + .067, 3.61, 5.93, end, "ddd6c1")
        for u in (.66, .82):
            plants(x(u), .015, 1.1 if u > .72 else .72)
        return

    if node == 88:
        if offset < 0:
            back = -min(1.83, bay["depth"] * .46)
            opening("b8bab5", 3.31, pier=.11)
            shutter(x(.25), right - .12, 2.36, "675953", "483a35", back + .16)
            block(left + .12, x(.21), .04, 1.29, back + .19, -.32, "58433b")
            block(left, right, 3.13, 4.68, 0, .29, "bcbdb9")
            for i in range(19):
                post(x((i + .5) / 19), 3.16, 4.67, .32, "767776", .023)
            for i in range(10):
                panel(left, right, 3.2 + i * .15, 3.218 + i * .15, .322, "797976")
            window(x(.19), x(.81), 4.91, 6.13, .055, 4, "484543", "c1b9ab", True)
            window(x(.12), x(.69), 7.25, 8.87, .047, 3, "485251")
            panel(x(.10), x(.94), 2.32, 3.09, .15, "619382")
            panel(x(.15), x(.93), 2.38, 2.51, .17, "c1caba")
            for u in (.14, .53):
                disc(x(u), .38, -.08, .313, "27292a")
                disc(x(u), .38, -.055, .264, "73736e")
                disc(x(u), .38, -.034, .228, "322e2f")
            polygon([(x(.14), .38, -.02), (x(.16), .37, -.02), (x(.30), .92, -.035), (x(.28), .93, -.035)], steel)
            polygon([(x(.53), .38, -.02), (x(.51), .35, -.02), (x(.42), 1.08, -.035), (x(.44), 1.10, -.035)], steel)
            polygon([(x(.36), .35, -.01), (x(.38), .39, -.01), (x(.44), .85, -.03), (x(.42), .89, -.03)], steel)
            panel(x(.14), x(.37), .36, .407, -.026, steel)
            panel(x(.28), x(.44), .80, .85, -.019, steel)
            post(x(.29), .75, 1.02, -.031, steel, .045)
            panel(x(.25), x(.34), .96, 1.04, .01, dark)
            panel(x(.42), x(.48), 1.08, 1.15, .01, dark)
            return
        side_wall = bay["secondary"] or tags["id"].startswith("93807e7b")
        opening("c3bfb5", 3.05, pier=.16)
        if side_wall:
            panel(left, right, .12, 3.02, -.015, "928e83")
            for location in ((.47,) if bay["secondary"] else (.34, .61) if bay["index"] == 1 else ()):
                u = x(location)
                condenser(u, 1.92, .07)
                post(u + .33, .17, 3.55, .08, "827d75", .054)
            panel(left, right, 2.88, 2.96, .08, "5a5d5d")
        else:
            panel(left + .18, right - .18, .12, 2.93, back + .05, "222321")
            panel(left + .18, right - .18, 2.28, 2.88, -.19, "47453c")
            for step in range(6):
                y = 2.33 + step * .092
                panel(left + .18, right - .18, y, y + .024, -.16, "31312c")
            block(x(.37), x(.71), .07, .82, back + .11, -.57, "51483d")
            goods(x(.09), x(.31), .39, back + .59, 3, 4, ("887f65", "6d6e69", "b0aa9a"))
            polygon([(left, 2.58, .08), (left, 2.7, .08), (right, 3.12, .08), (right, 3.02, .08)], "4d4942")
            for u in (.04, .33, .89):
                post(x(u), .09, 3.09, .075, "4b4540", .085)
            shelf(left, right, -.12, .35, 3.18, "d5d0c4", False)
            panel(left, right, 3.03, 3.21, .36, "bcb7ac")
        for j in range(1, layers):
            y = 3.33 + (j - 1) * (height - 3.33) / (layers - 1)
            panel(left, right, y + .13, y + 2.76, .052, "995d4c")
            for k in range(10):
                line = y + .34 + k * .22
                panel(left, right, line, line + .019, .07, "754539")
            window(x(.12), x(.67), y + .68, y + 2.31, .089, 3, "4d524d", "b9b5a8")
            block(left, right, y + .08, y + .39, 0, .19, "e1ddd0")
            block(left, right, y + 2.46, y + 2.78, 0, .21, "d8d1c6")
        return

    if node == 41 and offset < 0:
        opening("c58e7f", 3.21, pier=.17)
        window(x(.09), x(.54), .58, 2.46, -.34, 5, "78655a", "c1aea0", True)
        block(x(.07), x(.61), .06, 1.03, -.36, .061, "ba8578")
        window(x(.67), x(.95), .1, 2.58, back + .08, 3, "50413e", "897361")
        block(x(.6), x(.65), .09, 3.2, back, .17, "c3bfb4")
        for k in range(13):
            y = 3.43 + .146 * k
            panel(left, right, y, y + .019, .051, "886450")
        shade(left, x(.63), 2.91, 2.57, .59, "ded3bb", edge="ae9275")
        window(x(.21), x(.74), 5.28, 6.32, .05, 4, "4c4441")
        window(x(.25), x(.84), 7.4, 8.80, .055, 4, "5a4e4b")
        return

    if node == 41 and layers > 1:
        near = bay["relative"].real < 15
        back = -2.67 if near else -1.38
        opening("ac8e84", 3.17, pier=.19)
        if near:
            window(x(.08), x(.57), .14, 2.53, back + .11, 3, "423c33", "8b7b68")
            pitched_eave(left, right, 3.23, 1.39, .25, "ad5847", "8e453b")
            panel(x(.63), right, .08, 2.91, -.12, "c5bb9e")
            for i in range(11):
                post(x(.64 + .033 * i), .11, 2.89, -.08, "a29b85", .039)
            for i in range(4):
                u = x(.64 + .068 * i)
                polygon([(u, .07, .68), (u + .31, .07, .68), (u + .31, 1.92, .07),
                         (u, 1.92, .07)], ("8e7560", "ba987a", "a68963", "be9f84")[i])
        else:
            shutter(x(.08), x(.67), 2.69, "8b8571", "63564d", -.23)
            window(x(.73), right - .18, .16, 2.45, -.12, 2, "45433e")
            plants(x(.81), .17, .88)
            shade(left, right, 3.19, 2.91, 1.08, "a75f42")
        for j in range(1, layers):
            y = 3.28 + (j - 1) * (height - 3.28) / (layers - 1)
            for u in (.09, .43):
                window(x(u), x(u + .23), y + .64, y + 2.21, .07, 2, "5d524e", "c4baad", True)
            panel(x(.79), x(.93), y + 1.52, y + 1.92, .075, "473e38")
            for k in range(7):
                panel(left, right, y + .12 + .39 * k, y + .14 + .39 * k, .038, "8e7262")
        return

    if node == 74:
        if offset > 0:
            opening("d8d0bc", 3.07, (0,), pier=.13)
            storeys(3.36, ((.06, .47), (.53, .95)))
            for a, b in ((left + .16, -.08), (.09, right - .16)):
                shutter(a, b, 2.69, "847c5c", "675f48", -.154)
            block(left, right, 2.69, 3.16, -.05, .34, "4e6052")
            panel(left, right, 3.09, 3.21, .35, "8f5740")
            shade(left, right, 3.67, 3.42, .85, "5d4e3f")
            if bay["secondary"]:
                block(x(.34), right, 4.39, 5.72, .02, .28, "b7b397")
                panel(x(.34), right, 4.43, 4.65, .301, "3f6976")
                for i in range(3):
                    a = x(.39 + i * .20)
                    panel(a, a + .96, 4.78, 5.53, .31, ("7590a4", "977866", "948f7c")[i])
            return
        opening("807565", 2.81, pier=.19)
        polygon([(left, height, .06), (x(.5), height + 1.08, .06), (right, height, .06)], "776d5e")
        for a, b, u, v in ((left, x(.5), height, height + 1.07), (x(.5), right, height + 1.07, height)):
            polygon([(a, u - .1, .11), (a, u + .07, .11), (b, v + .07, .11), (b, v - .1, .11)], "a05a4c")
            polygon([(a, u + .07, .11), (a, u + .07, -3), (b, v + .07, -3), (b, v + .07, .11)], "704938")
        panel(left, x(.62), .11, 2.83, .043, "655e4f")
        post(x(.62), .09, 2.8, .085, "b6a489", .18)
        for j in range(2):
            y = 3.27 + j * 1.78
            window(x(.13), x(.23), y, y + .81, .063, 1, "a3a297" if j else "70816b")
            window(x(.53), x(.62), y + .05, y + .76, .063, 1, "b2afa5")
            panel(left, right, y - .38, y - .31, .032, "605648")
            for k in range(17):
                u = x(.012 + (k + .25 * j) * .056)
                polygon([(u, y + 1.09, .036), (u + .24, y + 1.13, .036), (u + .11, y - .04 + .22 * (k % 5), .036)], "706659")
        for u in (.29, .49, .9):
            plants(x(u), .08, 1.44)
        return

    if node == 121:
        bay["metal_roof"] = True
        bay["roof_color"] = "4a5453"
        bay["wall_color"] = "555e5b"
        back = -min(6.4, bay["depth"] * .81)
        if bay["index"] == 2:
            panel(left, right, .04, height, back, "687165", False)
            for u in (.10, .29, .53):
                panel(x(u), x(u + .17), .23, 2.06, back + .02, "4c5646")
                plants(x(u), back + .45, 1.51)
        else:
            panel(left, right, .04, .69, back, "828577", False)
            for u in (.13, .45, .77):
                block(x(u) - .08, x(u) + .08, .10, height - .22, back - .15, back + .07, "65695e")
        shelf(left, right, back, .02, .06, "968f7f", False)
        shelf(left, right, back, .56, height - .05, "46504c", False, -.14)
        panel(left, right, height - .33, height - .17, .56, "566560", False)
        for z in (.08, back + .33):
            for u in (left + .095, right - .095):
                block(u - .07, u + .07, .07, height - .19, z - .068, z + .068, "777e77", False)
                block(u - .17, u + .17, .08, .63, z - .17, z + .17, "949083")
            panel(left, right, height - 1.04, height - .96, z, "717d78")
            for k in range(10):
                a, b = x(k / 10), x((k + 1) / 10)
                y0 = height - (.97 if k % 2 else .27)
                y1 = height - (.27 if k % 2 else .97)
                polygon([(a, y0, z), (a, y0 + .062, z), (b, y1 + .062, z), (b, y1, z)], "758280")
        for k in range(6):
            u = x((k + .5) / 6)
            shelf(u - .063, u + .063, back, .51, height - .24, "79827e")
        if bay["index"] == 2:
            block(x(.69), x(.84), .16, 2.16, -.32, .22, "396451")
            for u in (.15, .53, .64):
                plants(x(u), -.44, .95)
        return

    if node == 238:
        if bay["secondary"] and bay["index"] == 0:
            bay["wall_color"] = "675e58"
            panel(left, right, .04, height, 0, bay["wall_color"], False)
            for j in range(1, layers):
                y = height * j / layers
                panel(left, right, y, y + .097, .032, "504a42")
                window(x(.29), x(.45), y + .73, y + 1.93, .063, 2, "434249")
            return
        back = -min(2.02, bay["depth"] * .6)
        opening("bc6959", 3.55, (x(.58),), pier=.29)
        for j in range(1, layers):
            y = 3.62 + (j - 1) * (height - 3.62) / (layers - 1)
            panel(x(.06), x(.94), y + .22, y + 2.7, .04, "d3c0a8")
            window(x(.19), x(.44), y + .94, y + 2.15, .08, 3, "484247", dark)
            window(x(.65), x(.87), y + .94, y + 2.15, .08, 3, "513f3f", dark)
            panel(x(.49), x(.54), y + 1.42, y + 1.9, .075, "353331")
        block(left, right, 3.29, 3.53, 0, .62, "694c42")
        if bay["secondary"]:
            shutter(left + .33, x(.56), 2.79, "6f625a", "554d46", back + .15)
            plants(x(.59), .09, 1.87)
        else:
            window(x(.14), x(.44), .19, 2.43, back + .17, 3, "413c3e")
        for i in range(4):
            u = x(.63 + i * .061)
            block(u - .16, u + .16, .09, 1.52 + .31 * (i % 3), back + .37, -.25, ("ad8460", "886143", "aa7239", "91664d")[i])
        return

    if node in {26, 35, 137}:
        end = -min(3.85, bay["depth"] - .14)
        lip = right + .034
        color = "b18964" if node == 35 else "d3c7b9"
        polygon([(lip, .08, 0), (lip, 3.13, 0), (lip, 3.13, end), (lip, .08, end)], color)
        for i in range(16):
            y = .2 + i * .18
            u = lip + .023
            polygon([(u, y, 0), (u, y + .022, 0), (u, y + .022, end), (u, y, end)], "8f806c")
        for i in (0, .56, .98):
            z = end * i
            block(right + .01, right + .12, .08, 3.12, z - .076, z + .027, "594b44")
        block(right, right + .18, 2.96, 3.14, end, .07, "52463f")
        if node == 35:
            block(right, right + .19, 2.19, 2.99, -1.24, .066, "ae4229")
            block(right + .02, right + .148, .09, 2.22, -2.2, -1.45, "4f403a")
        elif node == 26:
            block(right, right + .12, 2.47, 3.18, -.91, -.23, "c08642")
            block(right + .019, right + .14, 1.16, 2.19, -2.82, -1.21, "554c43")
        else:
            block(right + .012, right + .18, 1.31, 1.88, -.47, -.22, "494748")
            plants(right + .05, -.81, .84)

    if node == 13:
        opening("d38d9d", 3.11, pier=.21)
        panel(left, right, .09, 3.12, -.33, "c5b7ad")
        panel(left, right, 3.18, 5.28, .04, "cfb9a8")
        panel(left, right, 5.29, height, .05, "be4968")
        for i in range(24):
            post(x((i + .5) / 24), .14, 3.11, -.28, "a28f85", .028)
        for u in (.01, .96):
            block(x(u), x(u + .03), 3.14, height, 0, .17, "dda5ac")
        return

    if node in {41, 92, 232}:
        gray = node == 232 and offset > 0
        tone = "49494a" if gray else "8b4f3c" if node == 232 else "ada89e"
        roof = "3e4242" if gray else "944f40" if node != 92 else "afa596"
        bay["metal_roof"] = True
        bay["roof_color"] = roof
        opening(tone, 2.74, pier=.12)
        for i in range(27):
            post(x((i + .5) / 27), 2.75, height, .038, "373c3e" if gray else "746862", .039)
        if gray:
            window(x(.05), x(.68), .22, 2.1, back + .049, 2, "292c2a", dark)
            window(x(.31), x(.73), 3.2, 4.5, .08, 3, "272c30")
            post(x(.14), .18, height, .14, "a6aa9f", .12)
            shade(left, right, 3.15, 3.06, 1.27, roof)
        elif node == 232:
            panel(x(.52), right, .07, 2.79, -.12, "88432c")
            for j in range(15):
                post(x(.52 + .03 * j), .14, 2.74, -.086, "603a2d", .042)
            post(x(.55), .08, 2.75, .05, white, .063)
            shade(left, right, 3.15, 2.74, 1.19, roof)
            goods(x(.08), x(.36), .31, back * .55, 2, 4, ("886541", "7c4430", "424d70"))
        elif node == 41:
            shutter(left + .14, right - .14, 2.49, "89877a", "686960", -.19)
            panel(x(.13), x(.56), 1.31, 1.44, -.08, "984e42")
            shade(left, right, 2.87, 2.59, .78, roof)
        elif bay["secondary"]:
            tone = "236d97"
            shutter(x(.035), x(.29), 2.58, tone, "1c5065", -.16, lower="a29886", join=.24)
            shutter(x(.31), x(.56), 2.58, tone, "1c5065", -.16, lower="a29886", join=.24)
            shutter(x(.59), x(.97), 2.56, "7b7772", "51504d", -.19, bottom=2.01)
            shade(left, right, 3.06, 2.9, .92, "acaaa0")
            shade(left, right, 4.09, 3.91, 1.32, "a8a699")
            for u in (.025, .3, .575, .975):
                post(x(u), .09, 3.81, .05, "9c6f58", .14)
            for i in range(4):
                u = x(.09 + i * .052)
                block(u - .18, u + .18, .05, .48, .11, apron, "a65638" if i < 3 else "47667a")
        else:
            panel(left, right, .03, 2.77, .13, "c0b2a5")
            window(x(.37), x(.52), 1.27, 2.22, .18, 3, "49484a")
            shutter(left + .26, x(.31), 2.53, "38677c", "2b5262", .16, lower="93867b", join=.26)
            shade(left, x(.59), 3.13, 2.86, .81, "8d7769")
            post(x(.32), .13, 2.97, .25, "985a50", .14)
            for u in (.11, .74):
                window(x(u), x(u + .14), 3.66, 4.79, .17, 2, "4d4e50")
        return

    if node == 152:
        back = -min(2.11, bay["depth"] * .3)
        if offset > 2.5:
            opening("99533c", 3.36, pier=.22)
            goods(x(.15), x(.73), .16, back + .27, 3, 4, ("a37543", "745431", "8d6541"))
            for i in range(6):
                u = x(.22 + .10 * i)
                polygon([(u, .09, -.08), (u + .13, .09, -.08), (u - .09, 1.25 + (i % 4) * .18, back + .71), (u - .17, 1.16 + (i % 4) * .18, back + .71)], "a4784f")
            for k in range(29):
                y = 3.43 + k * .206
                panel(left, right, y, y + .021, .047, "6d4639")
                for q in range(4):
                    post(x(.05 + .105 * (k % 2) + q * .23), y, y + .205, .049, "765043", .017)
            for u in (.05, .91):
                block(x(u), x(u + .05), 3.37, height, .04, .118, "69584e")
            for y in (3.51, 6.36):
                block(left, right, y, y + .119, .06, .14, "7b6757")
            block(x(.73), x(.92), 4.32, 6.48, .061, .27, "3b4987")
            return
        if offset < -1:
            opening("99735b", 3.18, (x(.32), x(.66)), .28)
            for u in (.03, .355, .69):
                window(x(u), x(u + .275), .18, 2.21, back + .11, 4, "393834")
            storeys(3.24, ((.03, .29), (.364, .615), (.69, .95)), balcony=True)
            for u in (.03, .32, .65, .95):
                block(x(u), x(u + .023), 3.1, height, .18, .52, "865744")
            shade(left, right, 3.17, 2.96, 1.25, "847560")
            shutter(x(.69), x(.96), 2.67, "716253", "554c43", back + .32)
            shade(x(.67), right, 2.89, 2.72, 1.19, "b9aea2", edge="968873")
            for k in range(2):
                y = 3.34 + k * (height - 3.35) / 2
                block(left, right, y + .11, y + .88, .23, .55, "cfc4b4")
                panel(left, right, y + .88, y + .963, .56, "63503f")
                for u in (.02, .32, .65, .96):
                    block(x(u), x(u + .025), y, y + 1.15, .23, .59, "99735b")
            plants(right - .5, .17, 1.46)
        else:
            opening("b57560", 3.27, (x(.61),), .22)
            window(x(.06), x(.56), .15, 2.32, back + .07, 4, "494342", "c0a68a")
            goods(x(.66), x(.91), .47, back + .4, 3, 3, ("825344", "b29264", "ac7932"))
            for j in range(1, layers):
                y = 3.32 + (j - 1) * (height - 3.32) / (layers - 1)
                window(x(.05), x(.58), y + .61, y + 2.2, .061, 3, "705c51", "cec7b4")
                block(left, x(.61), y + .05, y + .73, .02, .21, "d8d0c6")
                for t in range(10):
                    post(x(.03 + .055 * t), y + .07, y + .72, .23, "998e84", .028)
                for t in range(7):
                    panel(x(.61), right, y + .3 + t * .34, y + .325 + t * .34, .05, "915642")
            panel(x(.57), x(.69), 1.11, 3.41, .16, "2e4887")
            condenser(x(.12), 4.33, .16)
            plants(x(.09), .21, 1.5)
            plants(x(.57), .18, .86)
        return

    if node == 165:
        opening("c9b999", 3.12, (x(.36),), .19)
        window(x(.05), x(.33), .08, 2.27, back + .08, 3, "493734", dark, True)
        window(x(.41), x(.94), .12, 2.47, back + .08, 4, "615d55", white, True)
        block(x(.36), right, 2.39, 2.73, -.14, .12, "3a6e7a")
        block(x(.41), x(.89), 2.65, 2.77, -.14, .23, "bab2a5")
        panel(x(.54), x(.76), 2.04, 2.32, back + .31, "b58a54")
        block(x(.89), right - .07, .14, 2.28, -.9, -.25, "bfbbaa")
        storeys(3.14, ((.07, .32), (.43, .94)), bars=True, balcony=True)
        return

    if node == 224:
        if "view" not in tags:
            opening("81766a", 2.85)
            shutter(left + .18, x(.61), 2.61, "345674", "2e3c49", -.13)
            post(x(.72), .15, height, .09, "725b50", .14)
            panel(x(.6), right, .11, 2.92, .11, "7b7767")
            storeys(3.21, ((.17, .51),), bars=True)
            plants(x(.9), .14, 1.56)
            return
        bay["metal_roof"] = True
        bay["roof_color"] = "984934"
        bay["wall_color"] = "d8c9ad"
        panel(left, right, .01, height, .03, "d8c9ad", False)
        polygon([(left, height, .05), (x(.45), height + .94, .05), (right, height, .05)], "d9cbb6")
        for a, b, y, z in ((left, x(.45), height, height + 1.0), (x(.45), right, height + 1.0, height)):
            polygon([(a, y - .12, .09), (a, y + .08, .09), (b, z + .08, .09), (b, z - .12, .09)], "963f35")
        for u in (.12, .69):
            window(x(u), x(u + .18), 3.19, 4.27, .08, 2, "69685a", "927c68")
        post(x(.83), .17, height, .15, "9b5d49", .11)
        return

    if node == 98 and offset < 0:
        opening("9a9183", 2.66, pier=.105)
        bay["metal_roof"] = True
        bay["roof_color"] = "76574b"
        shade(left, right, 3.06, 2.66, .63, "745647")
        shutter(left + .14, right - .15, 2.42, "556e7a", "3d545a", -.22, lower="859977", join=.34)
        for i in range(16):
            post(x((i + .5) / 16), 2.55, 3.1, .05, "55443d", .037)
        if bay["relative"].real < 6:
            block(x(.14), x(.67), .04, 1.58, -.2, apron, "2a5484")
            panel(x(.17), x(.63), .15, 1.46, apron + .016, "456f99")
            for u in (.22, .41, .57):
                panel(x(u), x(u + .08), 1.08, 1.26, apron + .035, "b8b9a3")
            post(x(.7), .06, 2.77, .42, "836046", .105)
            block(x(.72), x(.91), .09, 1.35, -.19, .15, "305eb2")
            for y in (.35, .98):
                panel(x(.72), x(.91), y, y + .073, .18, "233f62")
        return

    if node == 98:
        opening("d6c5b4", 3.18, pier=.19)
        storeys(3.21, ((.13, .91),), bars=True)
        block(left, right, 2.88, 3.55, 0, .63, "ceb9a7")
        for y in (3.06, 3.3, 3.48):
            panel(left, right, y, y + .025, .655, "a5988c")
        if bay["index"] == 1:
            window(x(.08), x(.91), .41, 2.77, -.12, 5, "4b4039", "d6cab5", True)
            n = 11
            for step in range(n):
                a, b = x(.08 + .83 * step / n), x(.08 + .83 * (step + 1) / n)
                polygon([(a, 2.31, .07), ((a + b) / 2, 2.58, .07), ((a + b) / 2, 2.48, .07), (a + .035, 2.24, .07)], white)
                polygon([((a + b) / 2, 2.58, .07), (b, 2.31, .07), (b - .035, 2.24, .07), ((a + b) / 2, 2.48, .07)], white)
            block(x(.16), x(.92), .08, .48, -.08, apron, "d6c7b2")
            for u in (.25, .48, .65, .84):
                plants(x(u), apron - .1, .78)
        else:
            window(x(.12), x(.57), .09, 2.48, back + .05, 3, "46434a")
            window(x(.62), x(.94), .52, 2.51, -.17, 3, "424345", "d6ccb2", True)
            shade(left, right, 3.44, 3.02, 1.20, "719382")
            plants(x(.94), .06, 1.36)
        return

    if node == 137:
        opening("b4a592", 2.88, (0,), .19)
        for a, b in ((left + .21, -.12), (.12, right - .21)):
            shutter(a, b, 2.58, "b3aa95", "8a806e", -.17, lower="677369", join=.31)
            panel(a, b, .92, .997, -.08, "48574b")
            for j in range(11):
                p = a + (b - a) * (j + .3) / 11
                panel(p, p + .083, 2.29, 2.36, -.09, "5b554d")
            block(a, b, 2.84, 3.04, 0, .47, "786e68")
            disc((a + b) / 2, 2.73, .12, .104, "a23926")
            panel((a + b) / 2 - .56, (a + b) / 2 + .56, 2.49, 2.66, .127, "9e3d2d")
        storeys(3.17, ((.08, .4), (.53, .91)), balcony=True)
        block(left, right, 3.04, 3.17, -.05, .57, "535451")
        condenser(x(.53), 3.51, .34)
        for u in (.04, .53, .94):
            plants(x(u), apron - .12, .86)
        for u in (.61, .80, .96):
            post(x(u), height - .08, height + .71, .02, "55565a", .086)
        shelf(x(.53), right, -2, .37, height + .78, "49484a", False, -.12)
        return

    if node == 26:
        back = -min(bay["depth"] * .45, 2.15)
        opening("d5d2c4", 3.18, (x(.54),), .21)
        window(x(.09), x(.48), .18, 2.32, back + .04, 3, "3d3938", steel)
        shutter(x(.58), right - .21, 2.73, "9b8f76", "756b5e", -.97)
        for u in (.03, .54, .97):
            for k in range(16):
                y = .14 + k * .19
                panel(x(u) - .086, x(u) + .086, y, y + .015, .055, "908a82")
        for u in (.25, .39):
            block(x(u) - .22, x(u) + .22, .66, .76, back + .42, -.33, "856241")
            for p in (-.18, .18):
                post(x(u) + p, .11, .69, -.37, steel, .05)
        storeys(3.21, ((.11, .43), (.55, .93)), bars=True)
        block(left, right, 3.21, 3.85, -.06, .27, "d7d2c6")
        panel(x(.57), x(.87), 3.48, 3.81, .29, "575051")
        for i in range(8):
            u = x(.58 + .04 * i)
            post(u, 3.47, 3.83, .31, white, .046)
            post(u, 3.53, 3.66, .34, white, .082)
            post(u, 3.72, 3.78, .34, white, .069)
        for j in range(4):
            y = 3.21 + .16 * j
            panel(left, x(.56), y, y + .018, .291, "9d9993")
        for j in range(16):
            post(x(.035 * j), 3.21, 3.84, .293, "a4a096", .014)
        panel(right - .34, right - .08, 2.02, 2.66, .15, "c99742")
        panel(right - .29, right - .14, 2.11, 2.54, .18, "393d60")
        panel(x(.54), x(.83), 2.67, 2.84, -.08, "a5392d")
        post(x(.32), 2.72, 3.21, -.22, steel, .025)
        disc(x(.32), 2.68, -.19, .14, "ac382f")
        return

    if node == 35:
        opening("9a907b", 3.27, pier=.14)
        storeys(3.31, ((.11, .87),), bars=True)
        panel(x(.08), x(.79), .09, 2.43, -.27, "d9c4a1")
        window(x(.77), x(.94), .1, 2.41, back + .09, 1, "2e2321")
        panel(x(.32), x(.73), .91, 1.85, -.18, "2a2829")
        for y in (.91, 1.35, 1.80):
            shelf(x(.30), x(.74), -.24, .22, y, "8b8779")
            panel(x(.30), x(.74), y - .046, y, .22, steel)
        goods(x(.34), x(.70), .98, .09, 1, 5, ("918c81", "858178", "876655"))
        post(x(.05), .05, 2.55, .09, steel, .14)
        block(x(.05), x(.15), .08, .96, -.18, .14, "757978")
        block(x(.07), x(.17), .17, .69, .14, .23, "39587b")
        shade(left, right, 3.49, 3.24, .81, "53433b")
        for i in range(7):
            a, b = x(.08 + i * .12), x(.193 + i * .12)
            panel(a, b, 2.34, 3.19, .82, "dbbc6e")
            panel(a + .028, b - .028, 2.40, 2.82, .84, "dfd5bd")
            panel(a + .025, b - .035, 2.38, 2.42, .86, "534f5c")
            for j in range(2):
                cy = 2.65 + .34 * j
                disc((a + b) / 2, cy, .868, .143, ("754529", "8c6132", "6f4728", "955534")[(i + j) % 4])
                for m in range(3):
                    angle = i + 2 * m + j
                    u = (a + b) / 2 + math.cos(angle) * .064
                    v = cy + math.sin(angle) * .057
                    disc(u, v, .88 + .01 * m, .057, ("d49745", "daba83", "90613a", "687746")[(m + i + j) % 4])
        panel(x(.32), x(.71), 1.95, 2.18, -.14, "bf8650")
        for k in range(9):
            post(x(.34 + .043 * k), 1.96, 2.14, -.11, dark, .024)
        for u in (.17, .24):
            block(x(u) - .13, x(u) + .13, .09, .79, -.02, .22, "bcbdb9")
            post(x(u), .79, .96, .12, steel, .087)
        panel(x(.9), x(.99), 1.38, 3.18, .72, "a34227")
        for u in (.16, .89):
            plants(x(u), .02, .64)
        return

    if node == 181:
        opening("557078", 2.97, pier=.13)
        bay["roof_color"] = "475e68"
        for k in range(28):
            post(x((k + .5) / 28), 2.86, height, .043, "415864", .033)
        panel(left, right, 2.77, 3.65, .055, "c1b59b")
        for k in range(20):
            post(x((k + .5) / 20), 2.77, 3.62, .081, "a79b87", .032)
        shade(left, right, 2.98, 2.74, 1.35, "a24e43")
        for j in range(1, layers):
            y = 3.68 + (height - 3.68) * (j - 1) / (layers - 1)
            for u in (.085, .408, .714):
                window(x(u), x(u + .19), y + .29, y + 1.59, .09, 2, "4f4546", "97746a", True)
        condenser(x(.14), 3.71, .22)
        if abs(offset) < 3:
            window(x(.18), x(.78), .09, 2.52, back + .05, 5, "414342", "a09885")
            goods(x(.59), x(.76), .43, -.16, 4, 3, ("c5b899", "776b51", "9a674e"))
            shutter(x(.78), right - .16, 2.54, "46646f", "364348", -.18, bottom=1.28)
            block(x(.14), x(.24), .1, 1.17, -.08, .29, "2f6954")
            block(x(.83), x(.95), 3.24, 4.96, .01, .55, "e2e1d4")
            for u in (.11, .42):
                panel(x(u), x(u + .04), 1.04, 2.11, -.13, "ac3629")
            plants(x(.89), .11, 1.2)
        else:
            window(x(.12), x(.87), .09, 2.52, -.13, 5, "484749", steel, True)
        return

    if node == 90:
        bay["wall_color"] = "424b4e"
        bay["metal_roof"] = True
        bay["roof_color"] = "384243"
        panel(left, right, 0, height, 0, "424b4e", False)
        for i in range(45):
            post(x((i + .5) / 45), .02, height, .043, "636c6b", .036)
        panel(left, right, 3.45, 3.57, .086, "77847f")
        window(x(.08), x(.47), height - 1.94, height - .26, .09, 4, "242d35", "858988")
        window(x(.36), x(.68), 1.26, 2.72, .09, 4, "303a3e", "5a6665", True)
        return

    if node == 189 and heading == 47:
        depth = bay["relative"].real
        back = -3.8 if depth < 25 else -2.69
        wall = "d8d3c8" if depth < 19 else "8c8986"
        opening(wall, 3.21, pier=.31, inner="58504a")
        storeys(3.22, ((.12, .44), (.56, .88)))
        block(left, right, 3.15, 3.73, -.08, .20, wall, False)
        if depth < 18:
            window(x(.60), x(.92), .11, 2.62, back + .06, 2, "393c3c", steel)
            shutter(left + .33, x(.53), 2.73, "958e80", "696457", back + .12, bottom=2.11)
            block(x(.53), x(.57), .08, 3.21, back, back + .31, "aeaca5")
        elif depth < 25:
            window(x(.08), x(.34), .16, 2.50, back + .06, 2, "333033", dark)
            window(x(.44), x(.87), 1.17, 2.53, back + .07, 3, "4b4845", steel, True)
            panel(left, right, 3.28, 3.34, .23, "585455")
            plants(x(.89), -.57, .79)
        elif depth < 31:
            window(x(.16), x(.86), .13, 2.55, back + .12, 4, "404040", "73716c")
            shutter(left + .32, right - .32, 2.94, "81807a", "625f59", -.41, bottom=2.40)
            for u in (.09, .19, .78):
                plants(x(u), -.07, .72 + u * .31)
        else:
            window(x(.19), x(.59), .10, 2.61, back + .08, 2, "413d39", "826e54")
            folding_grille(x(.67), x(.94), .12, 2.76, -.13)
            pitched_eave(left, right, 3.29, .91, .14, "707a74", "485755")
        block(left, right, height - .26, height + .11, 0, .24, "bdb8ae")
        return

    if node == 189 and heading == 137:
        opening("d6c175", 2.55, pier=.12)
        bay["roof_color"] = "7c8797"
        panel(left, x(.39), .08, 2.64, -.50, "ddd08d")
        window(x(.04), x(.32), 1.39, 2.20, -.47, 3, "526466")
        window(x(.41), x(.95), .41, 2.5, back + .08, 4, "394448")
        block(x(.42), right, 2.34, 2.73, -.24, .44, "317351")
        for i in range(3):
            post(x(.42 + .28 * i), .12, 2.68, .23, "9f7142", .13)
        for a, b, y, tilt in [(left, x(.69), 2.8, .88), (x(.69), right, 3.68, -.56)]:
            polygon([(a, y - .18, .52), (a, y, .52), (b, y + tilt, .52), (b, y + tilt - .18, .52)], "8896a5")
            polygon([(a, 2.54, .36), (a, y, .36), (b, y + tilt, .36), (b, 2.54, .36)], "e2dcb4")
            polygon([(a, y, .52), (a, y, -3), (b, y + tilt, -3), (b, y + tilt, .52)], "7b8da1")
        block(left, x(.16), .10, 1.52, -.09, .31, "c0c2bf")
        for i in range(17):
            u = x(.17 + i * .028)
            h = 1.4 + .25 * math.sin(i * math.pi / 16)
            post(u, .09, h, .28, "555650", .049)
            if i < 16:
                panel(u, u + .028 * width, h - .06, h, .29, "4c514d")
        for y in (.23, .99):
            panel(x(.17), x(.62), y, y + .064, .29, "434a4c")
        return

    if node == 189:
        opening("787f87", 2.99, pier=.15)
        for j in range(1, layers):
            y = 3.05 + (j - 1) * (height - 3.05) / (layers - 1)
            panel(left, x(.60), y, y + 2.65, .03, "656b73")
            panel(x(.61), right, y, y + 2.65, .03, "ced0c9")
            window(x(.19), x(.55), y + .69, y + 2.33, .065, 2, "465260")
            window(x(.71), x(.93), y + .73, y + 2.32, .058, 2, "9d9b94")
            block(x(.61), x(.69), y + .48, y + 2.61, .04, .29, "ccbb8e")
            for k in range(6):
                panel(left, x(.57), y + k * .45, y + k * .45 + .037, .046, "4e5457")
        if offset < 7:
            shutter(left + .17, x(.49), 2.61, "6b7274", "434847", -.14)
            shutter(x(.54), right - .17, 2.61, "838480", "50565a", -.16)
            block(x(.48), x(.55), .09, 2.98, back, .04, "686869")
        else:
            shutter(left + .18, right - .18, 2.74, "958f81", "5a564d", -.18)
        shade(left, right, 3.12, 2.99, 1.32, "455053")
        for i in range(7):
            u = x(i / 6)
            shelf(u - .03, u + .03, .06, 1.28, 2.93, "252829")
        if offset < 7:
            post(x(.51), 1.89, 2.92, .21, charcoal, .098)
            disc(x(.51), 2.05, .23, .32, "382e32")
            disc(x(.51), 2.05, .24, .27, "c4c4bc")
            panel(x(.48), x(.55), 1.45, 1.63, .08, "ba524b")
            for k, color in enumerate(("965a45", "34526a", "b57556")):
                a = x(.21 + k * .073)
                block(a, a + .36, .10, .47 + .11 * k, .09, .38, color)
        return

    if node in {32, 45, 145} or (node == 146 and heading == 328):
        color, roof = {
            32: ("527999", "7f3d33"), 45: ("a19781", "804735"), 145: ("968473", "95594c"),
            146: ("a5ad78", "667459")
        }[node]
        opening(color, 2.32, pier=.17)
        bay["metal_roof"] = True
        bay["roof_color"] = roof
        for k in range(31):
            post(x((k + .5) / 31), 2.37, height - .06, .039, "86877f" if node != 32 else "325873", .033)
        shelf(left - .11, right + .11, -.14, .56, height - .09, roof, False, -.13)
        panel(left - .11, right + .11, height - .30, height - .18, .56, roof, False)
        if node == 32:
            panel(left, x(.45), .06, 2.42, .047, color, False)
            for k in range(12):
                post(x((k + .5) / 28), .06, 2.39, .087, "395d83", .032)
            window(x(.11), x(.36), .08, 1.76, .11, 3, "373740", charcoal)
            panel(x(.11), x(.36), .085, 1.08, .19, "a32847")
            shutter(x(.46), right - .14, 2.24, "9f5940", "5e3e38", -.17)
            panel(left + .05, left + .41, .48, 1.04, .151, "c8bd47")
        elif node == 45:
            opening_tone = "47697b" if offset > 1 else "497c8e" if offset > -1 else "4f777a"
            shutter(left + .25, right - .27, 2.19, opening_tone, "334955", -.12)
            post(x(.49), .05, 2.23, -.033, steel, .083)
            for j in range(2):
                post(x(.47 + j * .04), .83, 1.13, .001, "be8b52", .041)
            if offset < 0:
                plants(left + .58, -.11, .68)
        elif node == 145:
            panel(left, right, .09, 2.29, back + .03, "a3947a")
            panel(left, right, .04, 1.31, .24, "70675e", False)
            for k in range(5):
                panel(left, right, .18 + k * .25, .207 + k * .25, .27, "4d4940")
            if offset < 0:
                window(x(.63), x(.91), .09, 2.21, back + .09, 3, "53473f", steel)
                pitched_eave(left, x(.52), 2.69, 1.27, .39, "bdbfbd", "a7b2b8", 8)
                pitched_eave(x(.52), right, 2.92, 1.25, .27, "ac5e52", "b5b8af", 8)
                block(x(.21), x(.31), .07, 1.72, .18, .31, "854237")
                clothing_rail(x(.57), x(.92), -.57, ("6e4850", "79847e", "676970", "b99691", "beb5a2"))
            else:
                window(x(.07), x(.27), .76, 2.23, back + .09, 2, "514a44", steel, True)
                window(x(.48), x(.77), .69, 2.20, back + .11, 3, "644f3d", steel, True)
                pitched_eave(left, x(.57), 2.92, 1.25, .27, "ac5e52", "b5b8af", 9)
                pitched_eave(x(.57), right, 2.67, .94, .23, "874438", "793a33", 5)
                for y in (.92, 1.63):
                    condenser(x(.37), y, -.52)
                block(x(.24), x(.44), .06, 1.27, .18, .32, "9a4133")
                block(x(.70), right, .08, 1.78, .21, .39, "8d6657")
                for i in range(10):
                    post(x(.72 + .03 * i), .08, 1.78, .42, "886f64", .068)
        elif node == 146:
            if offset < 0:
                for u in (.07, .57, .94):
                    post(x(u), .06, 2.53, .13, "d7b545", .11)
                panel(x(.09), x(.47), .26, 1.68, -.26, "305979")
            else:
                panel(left, x(.57), .07, 2.7, .106, color)
                panel(x(.04), x(.51), 1.08, 2.21, .13, "ded5be")
                window(x(.63), x(.91), .19, 2.15, back + .05, 2, "524b35", steel)
        return

    if node == 127:
        tea = abs(offset) < 1.2
        opening("f3ebd9" if tea else "a85039" if offset < 0 else "cbc5b3", 3.31, pier=.29)
        storeys(3.42, ((.08, .43), (.50, .91)), balcony=not tea)
        if tea:
            shutter(left + .32, right - .32, 2.65, "827871", "68615a", back + .09)
            block(left, right, 3.13, 4.31, 0, .29, "28262a", False)
            for y in (3.24, 4.16):
                panel(left + .14, right - .14, y, y + .038, .33, "dcb576")
            for u in (left + .14, right - .14):
                post(u, 3.23, 4.19, .33, "dcb576", .038)
            disc(x(.31), 3.71, .34, .27, "dbbe87")
            disc(x(.31), 3.71, .36, .22, "383435")
            panel(x(.44), x(.74), 3.63, 3.71, .34, "dbbe87")
            block(x(.20), x(.81), 2.65, 3.02, .12, .41, "eee7de")
            plants(left + .34, .1, .88)
        elif offset > 0:
            shutter(left + .32, right - .32, 2.74, "a7a497", "86847d", back + .14, bottom=.78)
            block(left, right, 3.15, 4.18, 0, .18, "298568")
            panel(left, right, 3.13, 3.31, .23, "f3e4ca")
            for a, b, lo, hi in ((.14, .29, 3.64, 3.79), (.19, .24, 3.47, 3.96)):
                panel(x(a), x(b), lo, hi, .24, "e9e1d9")
        else:
            shade(left, right, 3.18, 2.94, 1.06, "577485", stripe="d7c4b1")
            panel(left, right, 2.38, 2.89, 1.07, "e1dfc9")
            panel(x(.86), right, 2.38, 2.89, 1.09, "4b7296")
            shutter(left + .3, right - .3, 2.73, "46708a", "384c52", -.21, lower="91816b", join=.24)
            for k in range(16):
                panel(right - .27, right, .11 + k * .20, .133 + k * .20, .059, "833f30")
            plants(right - .59, .13, 1.21)
        return

    if node == 159:
        slot = min(range(7), key=lambda k: abs(offset - (-20.9, -17.3, -13.55, -4.68, 1.4, 7, 10.97)[k]))
        stone = ("b99070", "ab8665", "929177", "b8a48c", "d5cbb3", "a5876b", "956d5b")[slot]
        back = -min(1.72, bay["depth"] * .32)
        opening(stone, 3.25, pier=.22)
        if slot == 4:
            shutter(left + .2, x(.52), 2.79, "9b8368", "766250", -.35)
            shutter(x(.53), right - .23, 2.79, "a19575", "665644", -.32)
            panel(left, right, 4.68, height, .037, "dbd2b9")
            for i in range(20):
                post(x((i + .5) / 20), 4.68, height, .08, "bfb69d", .046)
            window(left + .24, right - .19, 3.50, 4.47, .07, 5, "7c9b8c")
            block(left, right, 4.53, 4.73, 0, .19, "a04036")
            shade(left, right, 3.29, 2.81, 1.13, "9d6868")
            condenser(right - .45, 3.67, .29)
        else:
            shade(left, right, 3.39, 2.92, 1.16, ("675955", "96665a", "8e4843", "695643", "a65c4d", "734b44", "7b6654")[slot])
            window(left + .19, right - .17, .19, 2.52, back + .041, 3, "524c44", "766953")
            for j in range(1, layers):
                y = 3.27 + (j - 1) * (height - 3.27) / (layers - 1)
                window(left + .25, right - .26, y + .52, y + 2.24, .036, 3, "485458" if j % 2 else "69624f", steel, slot in {2, 3, 6})
                block(left, right, y + .06, y + .37, 0, .37, stone)
                if slot in {1, 3, 6}:
                    for i in range(8):
                        post(x(i / 7), y + .32, y + .76, .39, dark)
                    panel(left, right, y + .75, y + .82, .4, dark)
            if slot in {2, 3, 6}:
                rise = 1.1 if slot == 2 else .42
                for u in (.03, .36, .62, .95):
                    block(x(u) - .076, x(u) + .076, height - .1, height + rise, -.09, .14, dark)
                block(left, right, height + rise - .14, height + rise, -.16, .53, "4c4942")
                shelf(left - .12, right + .08, -1.6, .55, height + rise + .1, "534b43", False, -.16)
            if slot % 2:
                plants(x(.86), 0, 1.3)
        return

    if node == 203:
        opening("bbb7a4", 3.68, pier=.22)
        storeys(3.68, ((.06, .46), (.54, .92)), bars=True, balcony=True)
        shutter(x(.07), x(.71), 2.65, "aaadb0", "62636c", -.15)
        window(x(.73), x(.92), .15, 2.56, back + .09, 3, "353835", steel, True)
        block(x(.04), x(.96), 2.68, 3.23, -.19, .15, "aca8a2")
        post(x(.713), .05, 2.94, .13, "59544c", .13)
        condenser(x(.46), 3.36)
        for i in range(12):
            a, b = x(.05 + i * .075), x(.125 + i * .075)
            h0 = 3.81 + .49 * (1 - ((i - 6) / 6)**4)
            h1 = 3.81 + .49 * (1 - ((i - 5) / 6)**4)
            polygon([(a, h0, .08), (a, h0 - .06, 1.36), (b, h1 - .06, 1.36), (b, h1, .08)], "729777")
            polygon([(a, 3.65, 1.36), (a, h0 - .06, 1.36), (b, h1 - .06, 1.36), (b, 3.65, 1.36)], "789780")
            post(a, 3.65, h0 - .04, 1.38, steel, .042)
            shelf(a, a + .048, 0, 1.41, 3.62, "474640")
        for v in (0, .65, 1.32):
            panel(x(.05), x(.95), 3.56, 3.64, v, "605c56")
        for u in (.046, .953):
            post(x(u), 2.8, 3.91, .15, steel, .09)
            block(x(u) - .17, x(u) + .17, .89, 1.38, -.05, .16, "748174")
            disc(x(u), 1.23, .19, .09, "323934")
            post(x(u), 1.37, 3.62, .20, "a09b90", .061)
            block(x(u) - .20, x(u) + .20, .52, .88, .01, .22, "326b52")
            panel(x(u) - .11, x(u) + .11, .62, .73, .24, "d76b37")
            for j in range(10):
                panel(x(u) - .23, x(u) + .23, 1.44 + j * .111, 1.472 + j * .111, .108, "957d6f")
        block(x(.05), x(.95), 3.15, 3.32, 0, .27, "6c5c55")
        for u in (.11, .26, .4, .55, .7, .85):
            shelf(x(u) - .033, x(u) + .033, -.14, 1.34, 3.96, "4e544d", tilt=.14)
        plants(x(.058), .34, .71)
        return

    if node == 23:
        opening("99978c", 4.57, pier=.09)
        panel(left, right, 2.9, 4.57, -.24, "252629")
        sheet = min(.4, apron)
        for i in range(8):
            a, b = x(i / 8), x((i + 1) / 8)
            z0 = sheet - (.11 if i % 4 == 0 else .022 * (i % 3))
            z1 = sheet - (.11 if (i + 1) % 4 == 0 else .022 * ((i + 1) % 3))
            panel(a, b, .04, 3.36, -.14, "118984", False)
            polygon([(a, .04, z0), (a, 3.42, z0), (b, 3.39, z1), (b, .04, z1)],
                    ("199599", "199ea4", "179ca0", "159596")[i % 4])
            if i in (0, 4):
                post(a + .04, .05, 3.43, z0 + .06, "276866", .032)
                post(a + .07, .05, 3.43, z0 + .064, "59a4a3", .033)
                polygon([(a + .07, .19, z0 + .1), (a + .09, .19, z0 + .1), (a + .20, 3.42, z0 + .11)], "477b7a")
            polygon([(a, 3.39, z0), (a + .14, 3.14, z0 + .08), (b, 3.43, z1)], "158588")
        for u in (.15, .55, .88):
            bar = (u - .4) * .21
            polygon([(x(u - .07), 3.18, sheet + .066), (x(u - .07), 3.25, sheet + .066),
                     (x(u + .07), 3.25 + bar, sheet + .066), (x(u + .07), 3.18 + bar, sheet + .066)], "c4bfb3")
            post(x(u), 3.37, 4.52, -.153, "727773", .095)
        block(left, right, 3.36, 3.56, -.26, .48, "c69755")
        block(left, right, 3.56, 3.67, -.22, .51, "d0c9bd")
        shelf(left, right, 0, .75, 4.55, "69574f", False, -.12)
        panel(left, right, 4.35, 4.47, .75, "7e4335", False)
        for j in range(17):
            u = x((j + .5) / 17)
            shelf(u - .045, u + .045, -.21, .69, 4.48, steel, tilt=-.11)
        storeys(4.58, ((.1, .42), (.54, .83)))
        return

    if node == 247:
        depth = bay["garage_apron"]
        tile = "c8beb4"
        opening(tile, 3.4, pier=.20)
        storeys(3.42, ((.07, .38), (.49, .69), (.74, .94)))
        for k in range(1, layers):
            y = 3.42 + (k - 1) * (height - 3.42) / (layers - 1)
            center = x(.59)
            cap = y + 2.46
            window(center - .75, center + .75, y + .69, cap, .094, 4, "625e5c", "514945", True)
            for j in range(8):
                a, b = math.pi * j / 8, math.pi * (j + 1) / 8
                polygon([(center, cap, .106), (center + .75 * math.cos(a), cap + .43 * math.sin(a), .106),
                         (center + .75 * math.cos(b), cap + .43 * math.sin(b), .106)], "534a43")
                polygon([(center, cap, .14), (center + .75 * math.cos(a), cap + .43 * math.sin(a), .14),
                         (center + .75 * math.cos(a + .06), cap + .43 * math.sin(a + .06), .14)], white)
            panel(left, right, y + .03, y + .15, .20, "ac9590")
        block(left, right, .08, 3.1, -.04, depth, tile, False)
        shelf(left - .07, right + .07, -.10, depth + .25, 3.56, "555c5f", False, -.09)
        panel(left - .07, right + .07, 3.39, 3.48, depth + .25, "858483", False)
        panel(left, right, 2.96, 3.35, depth - .21, "3d393a", False)
        for u in (.015, .49, .98):
            post(x(u), 2.77, 3.51, depth + .05, "b2b4b2", .10)
        for y in (2.72, 2.91, 3.06):
            panel(left, right, y, y + .025, depth + .044, "867e79")
        for k in range(31):
            post(x((k + .5) / 31), 2.68, 3.10, depth + .078, "867e79", .018)
        shutter(left + .18, x(.448), 2.56, "729798", "425554", depth + .065)
        shutter(x(.53), x(.92), 2.56, "386478", "32475a", depth + .065)
        panel(x(.93), right - .05, .09, 2.56, depth + .065, "909587")
        panel(x(.94), x(.974), 1.36, 1.63, depth + .102, "a84f37")
        for k in range(7):
            panel(x(.45), x(.53), .20 + k * .34, .23 + k * .34, depth + .082, "94877a")
        if bay["index"] == 0:
            panel(x(.45), x(.49), 1.35, 1.96, depth + .105, "cd9c9d")
            block(x(.49), x(.529), 1.08, 1.44, depth + .08, depth + .21, "504b45")
            plants(x(.04), depth + .32, 1.76)
            plants(x(.12), depth + .31, .75)
            plants(x(.47), depth + .42, 1.30)
            plants(x(.42), depth + .68, .7)
        return

    if node in {195, 208, 176, 158, 216, 174}:
        y = 3.05 if layers > 1 else height - .47
        variants = {
            195: ("a3ab96", .63, "7da9c0", "3277a2", "3080a9", "91a3a9"),
            208: ("d8b68e", .74, "478fb8", "aaa8a1", None, None),
            176: ("c98f75", .53, "797573", "777674", None, None),
            158: ("c7bfb5", .58, "8d8579", "868994", None, None),
            216: ("804139", .52, "243a72", "263674", None, None),
            174: ("d7c8a9", .5, "366973", "366973", None, None)
        }
        color, split, lcolor, rcolor, lower, bottom = variants[node]
        mid = x(split)
        double = node not in {174, 216} and not (node == 208 and offset > 3)
        if node == 208 and not double:
            lcolor = rcolor
        opening(color, y + .22, (mid,) if double else (), .19)
        seam = "475864" if node in {195, 208, 216} else "605851"
        if double:
            shutter(left + .21, mid - .115, y, lcolor, seam, -.17, lower=lower, join=.25)
            shutter(mid + .115, right - .21, y, rcolor, seam, -.17, lower=bottom, join=.43)
        else:
            shutter(left + .2, right - .2, y, lcolor, seam, -.17)
        if node == 208 and double:
            post(x(.60), .11, y, -.093, "878580", .11)
            post(x(.60), 1.03, 2.77, -.052, "bc613b", .061)
            block(left, mid, 2.92, 3.32, -.16, .08, "295068")
            panel(x(.17), x(.49), 3.01, 3.17, .11, "aa4129")
            for k in range(3):
                block(mid - .10, mid + .08, .94 + .26 * k, 1.12 + .26 * k, .015, .14, "8c8175")
                disc(mid - .012, 1.03 + .26 * k, .162, .067, "4e514f")
            for y in (3.35, 3.47):
                polygon([(left, y + .25, .14), (left, y + .28, .14), (mid, y + .018, .14), (mid, y, .14)], "514948")
                polygon([(mid, y, .14), (mid, y + .018, .14), (right, y - .18, .14), (right, y - .20, .14)], "514948")
        elif node == 195:
            panel(left + .2, right - .2, .08, .39, -.082, "a59f8f")
            for y in (.15, .22, .30):
                panel(left + .2, right - .2, y, y + .015, -.059, "817568")
        elif node == 216:
            panel(left, right, .04, .48, .09, white)
            for k in range(20):
                post(x(k / 19), .48, 1.23, .13, steel, .044)
            panel(left, right, 1.18, 1.24, .16, steel)
        elif node == 174:
            block(left, right, y + .21, y + .31, 0, .34, "92473b")
            plants(left + .31, .03, .92)
        if layers > 1:
            if node == 195:
                for i in range(30):
                    post(x((i + .5) / 30), 3.27, height - .05, .025, "909f8c", .032)
            storeys(3.26, ((.15, .37), (.62, .88)), bars=True)
            if node == 176:
                shade(left, right, 3.74, 3.35, 1.12, "386794", white)
                condenser(right - .76, 4.02)
            if node == 158:
                block(x(.12), x(.61), y + .26, y + 1.08, 0, .18, "416888")
                disc(x(.22), y + .67, .21, .27, "cbcfc0")
                disc(x(.22), y + .67, .23, .196, "6788a2")
                block(left, x(.11), y + .24, y + .4, -.1, .24, "9a4f46")
        return

    if node == 166:
        brick = "aa604b"
        back = -min(bay["depth"] - .2, 4.24)
        opening(brick, 3.26, (x(.47), x(.81)), .28)
        shutter(x(.04), x(.45), 2.63, "af9c85", "696055", max(back + .04, -1.12))
        shutter(x(.50), x(.78), 2.63, "a59888", "6d604e", back + .04)
        window(x(.82), right - .12, .19, 2.81, max(back + .11, -1.10), 2, "465050")
        for u in (.02, .47, .81, .98):
            center = x(u)
            for j in range(9):
                panel(center - .118, center + .118, .19 + j * .32, .216 + j * .32, .057, "794938")
            block(center - .114, center + .115, 1.27, 1.59, 0, .128, "635850")
            disc(center, 1.43, .15, .083, "aba496")
        storeys(3.35, ((.055, .42), (.5, .78), (.84, .97)))
        for j in range(1, layers):
            base = 3.35 + (j - 1) * (height - 3.35) / (layers - 1)
            for a, b in ((.02, .45), (.49, .8)):
                block(x(a), x(b), base, base + .58, 0, .54, "a85e49")
                panel(x(a), x(b), base + .44, base + .59, .57, white)
                for i in range(4):
                    y = base + .02 + i * .101
                    panel(x(a), x(b), y, y + .008, .57, "844635")
                    for k in range(5):
                        u = x(a + (b - a) * (k + .25 + .5 * (i % 2)) / 5)
                        panel(u, u + .014, y, y + .088, .575, "874c3e")
                for k in range(9):
                    u = x(a + (b - a) * (k + .5) / 9)
                    panel(u, u + .012, base + .44, base + .59, .586, "9d9389")
            for u in (.02, .47, .81):
                block(x(u) - .12, x(u) + .12, base, base + (height - 3.35) / (layers - 1), 0, .56, brick)
        plants(x(.81), .09, .68)
        return
    if node in {107, 148, 153, 245}:
        trim = {148: "d0ccba", 107: "b9995f", 153: "9e8e7e", 245: "a84335"}[node]
        ceiling = 3.26 if layers > 1 else height - .28
        opening(trim, ceiling, pier=min(.31, width * .073))
        if node != 153:
            storeys(ceiling, ((.08, .41), (.53, .89)), bars=node in {148, 245})
        if node == 148:
            block(left, right, ceiling, ceiling + .78, 0, .20, "969b90")
            for j in range(21):
                post(x((j + .5) / 21), ceiling + .16, ceiling + .73, .23, "82887f", .035)
            condenser(x(.75), ceiling + .16, .27)
            shade(left - .12, right + .12, 3.38, 2.91, 1.01, "386ba8", "d6dfdd")
            for u in (.09, .91):
                post(x(u), .56, 1.99, .107, "b83528", .116)
                block(x(u) - .12, x(u) + .12, .64, 1.14, .12, .20, "ded1ad")
            center = x(.39)
            y = 2.52
            post(center, 2.52, 3.04, .19, "6b3523", .034)
            disc(center, y, .19, .291, "af3427")
            for j in range(5):
                panel(center - .19, center + .19, y - .2 + j * .093, y - .182 + j * .093, .23, "843324")
            counter = max(back + .18, -.49)
            block(x(.14), x(.72), .075, 1.21, back * .73, counter, "e19b23")
            panel(x(.15), x(.71), .20, 1.13, counter + .018, "f1b238")
            for j in range(6):
                a = x(.16 + j * .091)
                panel(a, a + .033, .26, 1.06, counter + .038, "934529")
                for k in range(5):
                    panel(a + .04, a + .17, .49 + k * .122, .53 + k * .122, counter + .047, "744126")
            block(x(.13), x(.74), 1.86, 2.22, back * .69, .04, "6a451e")
            for j in range(6):
                u = x(.18 + j * .099)
                disc(u, 2.04, .066, .139, "dcd0af")
                disc(u, 2.04, .09, .107, ("965728", "5e753b", "b48239", "87693c", "647338", "7a4e35")[j])
            for j in range(4):
                a = x(.48 + j * .061)
                block(a, a + .10, 1.21, 1.42 + j * .037, counter - .25, counter - .084, ("e8cdc7", "e3b688", "e1dacb", "ddd7c9")[j])
            for u in (.19, .81):
                disc(x(u), 2.49, .096, .17, "a93327")
                post(x(u), 2.25, 2.36, .13, "b98231", .04)
            disc(x(.24), 1.47, .10, .193, "938d7d")
            disc(x(.24), 1.47, .14, .15, "3d4446")
            for j in range(4):
                a = math.pi * j / 2
                c, s = .153 * math.cos(a), .153 * math.sin(a)
                polygon([(x(.24), 1.47, .175), (x(.24) + c, 1.47 + s, .175), (x(.24) + .63 * c + .45 * s, 1.47 + .63 * s - .45 * c, .175)], white)
        elif node == 107 and offset < -2:
            shade(left, right, 3.6, 2.26, 1.26, "dcc079", "ded8bc", "598865")
            for k in range(3):
                block(x(.12 + .26 * k), x(.35 + .26 * k), .08, .72, back, .03, "6e5d3e")
                block(x(.12 + .26 * k), x(.35 + .26 * k), .72, .91, back * .56, .04, ("b88342", "879242", "c26d3b")[k])
            for u in (left + .15, right - .15):
                for j in range(5):
                    post(u - .12 + j * .06, .13, 3.14, .08, ("c59956", "9d753f")[j%2], .058)
            goods(x(.14), x(.52), .93, .04, 2, 5, ("b0763e", "cdad59", "988051", "ba764f"))
        elif node == 107:
            window(x(.34), x(.84), .16, 2.61, back + .029, 4, "4d4740", "857563")
            block(x(.28), right, 3.03, 3.32, -.08, .81, "666c70")
            shade(left - .16, x(.25), 3.36, 2.00, 1.05, "d8c993", "dbcc9b", "809763")
            block(left + .04, x(.25), .12, .73, back + .03, -.18, "74573f")
            goods(left + .08, x(.23), .82, -.11, 2, 3, ("c78f50", "c7b77b", "79503f"))
            block(x(.265), x(.86), 2.46, 2.73, -.21, .21, "594137")
            for u in (.28, .93):
                block(x(u) - .19, x(u) + .19, .09, 3.15, -.34, .17, "ac864e")
                for j in range(4):
                    post(x(u) - .14 + j * .091, .2, 3.03, .197, "926e41", .024)
            for k in range(3):
                u = x(.38 + .16 * k)
                y = (2.90, 2.81, 2.94)[k]
                post(u, y, 3.12, .32, dark, .021)
                polygon([(u - .23, y, .34), (u - .05, y + .126, .34), (u + .19, y, .34), (u - .05, y - .125, .34)], "d77839")
                polygon([(u + .13, y, .36), (u + .31, y + .14, .36), (u + .33, y - .13, .36)], "bf5432")
                disc(u - .10, y + .02, .37, .026, charcoal)
            for x0 in (.31, .84):
                plants(x(x0), 0, 1.32)
            for u in (.45, .76):
                block(x(u) - .24, x(u) + .24, .11, 1.54, -.41, -.16, "a08b78")
                panel(x(u) - .19, x(u) + .19, .42, 1.46, -.14, "d1b99a")
                panel(x(u) - .13, x(u) + .13, .89, 1.36, -.12, "8e6a59")
                for k in range(4):
                    post(x(u) - .14 + k * .09, .26, .86, -.09, ("ba8470", "eee2d1", "e1bdaa", "a4867c")[k], .071)
            panel(x(.33), x(.89), 3.43, 4.03, .069, "e2c3b9")
            panel(x(.33), x(.89), 3.43, 3.55, .079, "bb7a89")
            shutter(x(.945), right, 2.86, "315f83", "2b4d65", .04)
        elif node == 153:
            panel(left, right, ceiling, height, .024, "416c3f", False)
            block(left, right, 3.19, height - .14, 0, .19, "345a35")
            for j, color in enumerate(("bcb341", "b84f40", "d0b743", "3791c5", "945256", "386cad", "905387", "c85e37", "7e487d")):
                u = x((j + .5) / 9)
                radius = min(width / 24, .36)
                panel(u - radius, u + radius, 3.89, height - .68, .22, color)
                for edge, sign in ((3.89, -1), (height - .68, 1)):
                    for k in range(5):
                        a, b = math.pi * k / 5, math.pi * (k + 1) / 5
                        polygon([(u, edge, .22), (u + radius * math.cos(a), edge + sign * radius * math.sin(a), .22),
                                 (u + radius * math.cos(b), edge + sign * radius * math.sin(b), .22)], color)
            for u in (.08, .19, .28, .72, .81, .92):
                post(x(u), 2.68, 3.31, .15, dark)
                disc(x(u), 2.74, .161, .28, "c82f20")
                post(x(u), 2.17, 2.49, .16, "d79e43", .04)
            for a, b in ((.05, .31), (.73, .95)):
                goods(x(a), x(b), .36, back * .5, 5, 5, ("d3a555", "bf8843", "ded1ac", "808c3b"))
                plants(x(b), .11)
            for u in (.32, .67):
                block(x(u), x(u + .032), .09, 3.12, back, -.34, "969986")
            shelf(x(.31), x(.71), back, .05, 2.81, white)
            panel(x(.31), x(.71), 2.68, 2.8, .055, "b4a68c")
            goods(x(.39), x(.62), .44, back + .35, 5, 6, ("b9b9a0", "a28353", "77775c", "89947d"))
            for k in range(3):
                a = x(.87) - k * .25
                block(a, a + .59, .09 + k * .31, .4 + k * .31, -.03, .30, "ad8657")
                panel(a + .16, a + .49, .19 + k * .31, .36 + k * .31, .32, white)
        elif node == 245:
            block(left, right, 3.12, 4.02, 0, .17, "d5d2b9")
            for j in range(7):
                a, b = x(j / 7), x((j + 1) / 7)
                y = .12 * math.sin(math.pi * j / 7)
                z = .12 * math.sin(math.pi * (j + 1) / 7)
                polygon([(a, 3.43 + y, .19), (a, 3.74 + y, .19), (b, 3.74 + z, .19), (b, 3.43 + z, .19)], "247454")
            shade(left, right, 3.13, 2.76, 1.33, "385b9c", "b5c4d8")
            goods(x(.35), x(.62), .28, back + .35, 4, 4, ("784e4d", "472e35", "9d766c", "424552"))
            for a, b in ((.13, .43), (.67, .93)):
                block(x(a), x(b), .2, .45, back, -.20, "426c46")
                panel(x(a), x(b), 1.93, 2.01, -.26, "b6aba2")
                for j in range(6):
                    u = x(a + (b - a) * (j + .5) / 6)
                    s = min(.12, width * .023)
                    post(u, 1.76, 1.98, -.26, steel, .018)
                    color = ("c7968d", "dac28d", "72767e", "673b3e", "969187", "774936")[j]
                    polygon([(u - s, .72, -.22), (u - s * .73, 1.76, -.22), (u + s * .73, 1.76, -.22), (u + s, .72, -.22)], color)
                    polygon([(u - s * 1.45, 1.53, -.18), (u, 1.89, -.18), (u + s * 1.45, 1.53, -.18)], color)
                    if j % 2 == 0:
                        panel(u - s, u + s, 1.06, 1.105, -.166, "dbccc6")
                for j in range(3):
                    panel(x(a), x(b), .19 + j * .125, .217 + j * .125, -.179, "24392a")
            post(x(.52), .075, 1.86, .04, "8a8263")
            panel(x(.44), x(.60), 1.47, 1.83, .095, "e1b74e")
            polygon([(x(.44), .54, .19), (x(.47), 1.35, .08), (x(.60), 1.35, .08), (x(.63), .56, .19)], "be7978")
            polygon([(x(.38), 1.12, .18), (x(.52), 1.44, .12), (x(.66), 1.12, .18)], "b77573")
        return

    if node == 231:
        opening("bcafa1", 3.24, pier=.185, inner="938c80")
        storeys(3.31, ((.11, .34), (.57, .86)), bars=True, balcony=True)
        window(x(.15), x(.37), .67, 2.53, back + .026, 3, "454039", steel, True)
        window(x(.49), x(.68), .1, 2.55, back + .026, 2, "3a3937", steel, True)
        panel(x(.74), x(.89), .09, 2.42, back + .04, "4e4238")
        for j in range(15):
            post(x((j + .5) / 15), .07, 3.13, back + .012, "a3988a", .022)
        for u in (.73, .90):
            post(x(u), .76, 2.36, back + .11, "a73621", .116)
        for u in (.28, .81):
            panel(x(u - .09), x(u + .09), 2.47, 2.87, -.14, "a33023")
            for j in range(5):
                a = x(u - .074 + j * .03)
                polygon([(a, 2.78, -.12), (a + .12, 2.57, -.12), (a + .21, 2.78, -.12)], "d09637")
        post(x(.69), 2.31, 3.09, -.24, dark, .028)
        disc(x(.69), 2.40, -.19, .164, "b83826")
        reach = min(2.85, bay["clearance"] - .4)
        shelf(left, right, back, reach, 3.54, "787a7d", False, -.26)
        panel(left, right, 3.07, 3.33, reach, "9da0a3", False)
        for j in range(9):
            y = 3.38 - .22 * j / 8
            block(left, right, y - .07, y, back + (reach - back) * j / 9, back + (reach - back) * j / 9 + .092, "726d65")
        for u in (.13, .84):
            a = x(u)
            block(a - .061, a + .061, .08, 3.25, reach - .24, reach - .11, "c6c3b9")
            shelf(a - .086, a + .086, back, reach, 3.12, "595950", tilt=-.11)
        if offset < 0:
            post(x(.79), .08, 2.64, reach - .01, "838992", .118)
            polygon([(x(.79) - .06, 2.63, reach), (x(.8), 2.63, reach),
                     (x(.75), 3.12, reach), (x(.73), 3.12, reach)], "8f9599")
        for u in (.14, .68, .78):
            a = x(u)
            block(a - .34, a + .34, .13, .64, -.15, .44, "946c50")
            block(a - .38, a + .34, .64, .73, -.26, .51, "c5aa83")
            block(a - .30, a + .28, .73, 1.01, -.09, .25, "786553")
        shelf(x(.07), x(.37), -.05, .91, .86, white)
        for u in (.09, .29, .77, .89):
            plants(x(u), 1.31, .56 + u * .53)
        return

    if node in {99, 163}:
        arch = node == 99
        if arch:
            section = round(bay["relative"].real / 6)
            hand = int(offset > 0)
            tint = ("8f6960", "785e59", "b08774", "937571", "916359")[(section + 2 * hand) % 5]
        else:
            back = -4.73 if layers == 3 else -4.46
            tint = "d2cbc1" if layers == 3 else "aa9681"
        opening(tint, 3.25, pier=.19)
        if arch:
            windows = ((.08, .91),) if section % 2 else ((.06, .47), (.54, .92))
            storeys(3.28, windows, bars=True, balcony=True)
            window(left + .32, right - .32, .2, 2.51, back + .08, 4, "383d3c", "787369", True)
            reach = min(.9, apron + .44)
            shelf(left, right, 0, reach, 3.37, "797978", False, -.14)
            panel(left, right, 3.12, 3.24, reach, "9b9488")
            for slot in range(6):
                u = x((slot + .5) / 6)
                polygon([(u, 3.04, 0), (u, 3.13, 0), (u, 3.24, reach), (u, 3.17, reach)], "665d51")
            for u in (.05, .95):
                block(x(u) - .045, x(u) + .045, .09, 3.15, reach - .12, reach - .04, "b6b3a9")
            block(left, right, 3.31, 3.56, -.12, .51, "4e433f")
            color = ("836b5f", "96796b", "a37c66", "887469")[(section + hand) % 4]
            for k in range(9):
                u = x((k + .5) / 9)
                post(u, 3.57, height - .12, .18, color, .052)
            for k in range(layers - 1):
                y = 3.38 + k * (height - 3.28) / (layers - 1)
                panel(left, right, y + .85, y + .94, .20, dark)
            post(x(.79 if hand else .19), .1, height, .52, "80776f", .071)
            if section % 3 == 0:
                condenser(x(.29 if hand else .66), 4.52, .54)
            if (section + hand) % 3 == 1:
                for u in (.08, .87):
                    post(x(u), 2.27, 3.08, .25, "8a6a39", .026)
                    disc(x(u), 2.43, .32, .16, "bd452f")
            panel(left, right, .09, 1.08, .02, "8f7364", False)
            gate = x(.16 + .07 * (section % 3) if hand else .84 - .07 * (section % 3))
            block(gate - .55, gate + .55, .09, 1.88, .0, .17, "6e5345")
            for k in range(8):
                post(gate - .48 + .138 * k, .32, 1.8, .196, "383434", .034)
            for k in range(8):
                u = gate - .72 + k * .18
                a = 1.93 + .17 * math.sin(k * math.pi / 8)
                b = 1.93 + .17 * math.sin((k + 1) * math.pi / 8)
                polygon([(u, a, .23), (u, a + .142, .23), (u + .18, b + .142, .23), (u + .18, b, .23)], "b39c83")
            for j in range(4):
                u = x((j + .5) / 4)
                if abs(u - gate) > .79:
                    polygon([(u - .51, .2, .06), (u, .87, .06), (u + .51, .2, .06)], "b68570")
            panel(left, gate - .55, 1.06, 1.15, .05, "cbb697")
            panel(gate + .55, right, 1.06, 1.15, .05, "cbb697")
            post(gate - .51, .63, 1.56, .23, "a93827", .12)
            if section % 2:
                for k in range(13):
                    post((gate + .66) + (right - gate - .66) * k / 12, 1.10, 2.35, .085, dark, .035)
                panel(gate + .66, right, 2.32, 2.4, .08, dark)
            plants(x(.49), .02, .72)
        elif layers == 3:
            window(x(.27), x(.94), .13, 2.66, back + .08, 4, "544e45", "c8b999")
            for j in range(20):
                y = .09 + j * .125
                polygon([(left + .21, y, back + .37), (left + .21, y, -.83),
                         (left + .21, y + .104, -.83), (left + .21, y + .104, back + .37)], "493f3b")
            folding_grille(x(.48), x(.93), .16, 2.19, back + .19)
            post(x(.23), 1.16, 2.43, back + .1, "9e3b35", .12)
            panel(x(.47), x(.82), 2.78, 2.91, back + .08, "8e372d")
            shelf(left + .2, right - .2, back, .06, .082, "a9a59c")
            panel(left + .19, right - .19, .07, .11, .066, "a26350")
            for j in range(2):
                y = 3.2 + j * 3.2
                window(x(.21), x(.93), y + .63, y + 2.85, .06, 4, "413b39", "b7a78f")
                block(left, right, y, y + 1.17, 0, .59, tint, False)
                for i in range(8):
                    panel(left, right, y + .14 * i, y + .14 * i + .024, .61, "89837b")
                for i in range(15):
                    post(x(i / 15), y + .02, y + 1.18, .62, "968982", .022)
            condenser(x(.72), 4.45, .56)
        else:
            garage = offset < 3
            pitched_eave(left, right, 3.29, .86 if garage else .66, .20, "96463e", "78352f")
            pitched_eave(left, right, height, .74, .19, "554c41", "71372d")
            window(x(.33), x(.56), 3.74, 5.96, .06, 2, "464544", "884e43", True)
            window(x(.75), x(.87), 4.18, 5.79, .07, 1, "383432", "544d49", True)
            if garage:
                window(x(.08), x(.68), .16, 2.40, back + .08, 3, "33353a", dark)
                panel(left, right, 2.58, 3.06, .79, "bea37c", False)
                for i in range(29):
                    post(x(i / 29), 2.58, 3.04, .81, "9b865f", .03)
                block(x(.75), x(.79), .08, 2.61, .59, .78, "b9c0c2")
                block(right - .12, right, .08, 3.06, .09, .85, "853d32")
                plants(x(.87), .26, .83)
                for i in range(8):
                    post(x((i + .5) / 8), 3.38, 6.04, .46, "778fa1", .036)
                for y in (3.42, 4.24, 4.83, 5.37, 6.01):
                    panel(left, right, y, y + .047, .49, "7f95aa")
            else:
                window(x(.14), x(.48), .17, 2.44, back + .07, 2, "4c4136", "635240")
                window(x(.56), x(.92), .93, 2.41, back + .06, 2, "393b38", "695e4c", True)
                block(x(.52), x(.56), .07, 3.08, -.53, -.35, "796f64")
                block(x(.74), x(.91), .09, .72, -1.57, -.78, "835642")
                shelf(x(.73), x(.92), -1.62, -.74, .72, "a87569")
                panel(x(.73), x(.92), .29, .73, -.74, "c5908b")
                folding_grille(left, right, 3.42, 4.47, .54)
                for u, y in ((.16, 3.68), (.62, 4.42), (.64, 3.5)):
                    condenser(x(u), y, .49)
            post(left + .08, 2.71, height - .19, .73, "d9c9bb", .094)
        return

    if node == 28:
        opening("b99493", 3.28, pier=.24)
        panel(left + .13, right - .13, .08, 3.28, -.20, "ba9794", False)
        entry = bay["index"] == bay["count"] - 1
        storeys(3.31, ((.085, .39), (.54, .93)), bars=True)
        for j in range(20):
            y = .14 + j * .46
            panel(left, right, y, y + .014, .021 if y > 3.3 else -.18, "95777a")
        if entry:
            x0, x1 = x(.55), x(.95)
            window(x(.05), x(.34), .92, 2.23, -.141, 3, "575551", "a09085", True)
            window(x0, x1, .32, 2.78, -.118, 2, "5a5544", "b79d71")
            for j in range(3):
                block(x0 - .19, x1 + .13, .02, .16 + .115 * j, -.21, 1.02 - .29 * j, "939390")
            block(x0 - .38, x1 + .21, 2.97, 3.12, -.04, 1.10, "878981")
            for u in (x0 - .25, x1 + .08):
                post(u, .04, 3.06, .98, "a5abaa", .054)
            for u in (x(.30), x(.40)):
                plants(u, .10, .91)
            post(x(.47), .05, height, .14, "8e8885", .082)
            panel(x0 + .22, x0 + .46, 1.64, 2.09, -.022, "a13325")
            panel(x1 - .48, x1 - .22, 1.64, 2.09, -.022, "a13325")
        else:
            window(x(.16), x(.87), .91, 2.32, -.134, 4, "545556", "867b6c", True)
            condenser(x(.71), 5.62)
            condenser(x(.15), 8.04)
            post(x(.94), .07, height, .09, "786f6a", .064)
        return

    if node in {14, 146, 142}:
        tiny = node == 14 and layers == 1
        if tiny:
            panel(left, right, .01, height, 0, "d5bf83", False)
            bay["wall_color"] = "d5bf83"
            for j in range(16):
                post(x((j + .5) / 16), .035, 3.14, .032, "b9a365", .019)
            for u in (.0, .92):
                block(x(u), x(u + .08), .03, 3.17, 0, .15, "99522b")
            block(left - .16, right + .16, 3.08, 3.2, -.24, .32, "94502b")
            for u in (.57, .70):
                panel(x(u), x(u + .105), 1.18, 1.68, .075, "dfd9c8")
                post(x(u + .05), 1.23, 1.62, .096, "5b6582", .037)
                for j in range(4):
                    y = 1.28 + j * .082
                    panel(x(u + .013), x(u + .09), y, y + .023, .114, "60637e")
            plants(x(.81), .11, .66)
            return
        if node == 14:
            section = round(bay["relative"].real / 5.8)
            if offset < 0:
                stone = ("e0ded7", "bbb4a6", "d8c18d", "a39877", "cba8a0")[section - 1]
            else:
                stone = ("bfb8a5", "dbd5cb", "aa6248", "a39282")[section - 2]
            opening(stone, 3.12, pier=.22)
            if offset < 0 and section == 1:
                panel(left, right, .14, height, .057, "e0ded7")
                for j in range(1, layers):
                    cap = j * 3.2 + 1.98
                    window(x(.72), x(.86), cap - .94, cap, .085, 1)
                block(left, right, height - .14, height + .03, -.03, .28, "bdb6a3")
                post(right - .16, .17, height, .19, "908d84", .084)
                return
            if offset < 0:
                if section == 2:
                    shutter(left + .24, right - .24, 2.82, "70695a", "4d493e", -.46)
                    shade(left, right, 3.26, 2.94, 1.36, "489483", edge="35655c")
                    storeys(3.21, ((.06, .94),), bars=True, balcony=True)
                    plants(x(.90), -.06, .82)
                elif section == 3:
                    panel(left + .23, right - .23, .08, 3.08, back + .03, "d5c493")
                    window(x(.10), x(.42), .68, 2.66, back + .09, 2, "51493d", "d3c496")
                    window(x(.49), x(.90), .11, 2.66, back + .09, 3, "605449", "e3d6aa", True)
                    for u in (.06, .94):
                        post(x(u), 1.19, 2.61, back + .07, "a0362f", .14)
                    panel(x(.48), x(.9), 2.72, 2.86, back + .07, "a43d2c")
                    shade(left, right, 3.24, 2.98, 1.02, "c9b890")
                    storeys(3.24, ((.10, .90),), bars=True)
                    plants(x(.11), .12, 1.32)
                    plants(x(.88), .16, 1.56)
                elif section == 4:
                    window(x(.61), x(.94), .15, 2.59, back + .08, 2, "403a34", "785d49")
                    folding_grille(left + .27, x(.19), .10, 2.65, -.37)
                    pitched_eave(left, right, 3.46, 1.78, .46, "72816b", "485342")
                    for u in (left + .12, right - .12):
                        block(u - .06, u + .06, .08, 2.96, 1.56, 1.69, "545448")
                    storeys(3.48, ((.14, .51), (.58, .87)), bars=True)
                else:
                    window(x(.11), x(.83), .17, 2.55, back + .08, 5, "383432", steel, True)
                    block(left, x(.31), .07, 1.12, -.32, .16, stone)
                    for u in (.34, .94):
                        block(x(u) - .19, x(u) + .19, .09, 1.41, -.29, .19, stone)
                    panel(x(.37), x(.91), .11, 1.23, .12, "beb9ad", False)
                    post(x(.64), .12, 1.23, .16, "686962", .041)
                    storeys(3.24, ((.08, .36), (.54, .93)))
                    pitched_eave(left, right, height, .68, .32, "934835", "823d31")
                return
            spans = ((.07, .43), (.57, .93)) if section % 2 else ((.12, .83),)
            storeys(3.17, spans, bars=True, balcony=True)
            if section == 2:
                window(left + .32, x(.89), .13, 2.57, back + .041, 3, "49413a", "8b8272", True)
                condenser(x(.64), 2.29, .33)
                block(x(.08), x(.88), .04, .51, -.14, .25, "827764")
                panel(x(.08), x(.88), 1.99, 2.12, .232, "797567")
                for k in range(15):
                    post(x(.11 + k * .052), .47, 2.01, .219, "8a857a", .05)
                for j in range(3):
                    disc(x(.94), 1.28 + .25 * j, .16, .094, "797875")
                for u in (.17, .28, .42, .71):
                    plants(x(u), .42, .56 + u * .79)
            elif section == 3:
                shutter(x(.07), x(.70), 2.84, "82796a", "595449", -.62)
                window(x(.76), x(.94), .16, 2.54, back + .08, 1, "393831", steel)
                block(x(.71), x(.75), .09, 3.10, back, .15, "d6d3c9")
                block(x(.71), x(.75), 1.31, 1.64, .16, .29, "a33a33")
                condenser(x(.78), 3.69, .51)
                plants(x(.11), -.28, .82)
            elif section == 4:
                window(x(.22), x(.64), .15, 2.51, back + .11, 2, "443937", "9a7453")
                window(x(.69), x(.93), .87, 2.61, back + .08, 2, bars=True)
                for u in (.18, .67):
                    post(x(u), 1.08, 2.64, back + .12, "9b2c25", .15)
                pitched_eave(left, right, 3.29, .84, .26, "b24934", "853c2d")
                post(x(.89), 2.28, 3.04, .62, dark, .04)
                disc(x(.89), 2.48, .63, .20, "b5372c")
                for i in range(3):
                    plants(x(.09 + .11 * i), .09, .64 + .28 * i)
            else:
                window(x(.21), x(.81), .17, 2.62, back + .08, 3, bars=True)
                folding_grille(left + .23, x(.58), .14, 2.19, -.15)
                block(x(.63), right, .08, .73, -.09, .31, "78604d")
                plants(x(.77), .45, 1.67)
            return
        opening("d7d4be", 3.36, pier=.17, inner="a6a691")
        block(left, right, .04, height, back + .04, -.04, "cecbb7", False)
        for j in range(31):
            post(x((j + .5) / 31), .10, height - .06, -.009, "afad9d", .023)
        band = "5e8198" if node == 146 else "767466"
        if node == 146:
            shutter(left + .1, x(.27), 2.75, "6e6b68", "504f50", .032)
            for u in (.35, .65, .91):
                post(x(u), .04, 3.4, .051, band, .065)
            window(x(.43), x(.61), .15, 2.7, .043, 1, "d3cab6", band)
            window(x(.66), x(.90), .76, 2.56, .045, 4, "69766f", band)
            panel(left, right, .53, .59, .13, band)
            for j in range(7):
                post(x(.68 + j * .032), .84, 2.24, .13, "a3b1a1", .06)
            for y in (.21, .62, .94):
                panel(left, x(.92), y, y + .032, apron + .04, "dedfd8")
            for u in (.06, .37, .72):
                post(x(u), .05, 1.06, apron + .05, "b3b9b7", .052)
        else:
            window(x(.12), x(.34), .89, 1.93, .04, 3, "5f675e", white, True)
            window(x(.74), x(.89), .1, 2.65, .051, 2, "403e38", steel, True)
            for u in (.13, .21, .28, .42, .55):
                plants(x(u), .03, .48 + u)
            post(x(.95), .09, height, .11, "8b8778", .082)
        block(left, right, 3.26, 3.46, -.08, .28, band)
        return

    if node in {40, 211, 168, 187, 102, 113}:
        color = {40: "bda78b", 211: "e0ded6", 187: "d2d4c7", 168: "d7cdb7", 102: "c9c6bf", 113: "c4b7a9"}[node]
        back = -min(bay["depth"] * .66, 2.17)
        if node == 211 and heading == 95:
            opening("929298", 3.48, pier=.25, inner="302e2e")
            for j in (0, .5):
                a, b = x(j + .042), x(j + .453)
                window(a, b, .23, 2.61, back + .065, 3, "363a40", "544e4b")
                for u in (a, b):
                    block(u - .095, u + .095, .07, 3.03, back, .18, "433b39")
                block(a, b, .09, .31, back, -.56, "76716e")
            for k in range(1, layers):
                base = 3.48 + (k - 1) * (height - 3.48) / (layers - 1)
                cap = 3.48 + k * (height - 3.48) / (layers - 1)
                for j in (0, .5):
                    a, b = x(j + .08), x(j + .42)
                    window(a, b, base + .29, cap - .34, .036, 2, "30363e", charcoal)
                    block(a - .38, a - .02, base, cap, 0, .72, "a5a5a8")
                    panel(a, b, base + .92, base + 1.01, .73, "323538")
                    for m in range(6):
                        post(a + m * (b - a) / 5, base + .21, base + .95, .73, charcoal, .043)
                    polygon([(a, base + .64, 1.21), (a, base + .74, 1.21), (a + .68, base + 1.48, .09), (a + .68, base + 1.38, .09)], charcoal)
            block(left, right, 2.83, 3.1, -.18, 1.23, "302f31")
            if offset > 0:
                panel(left, right, 2.42, 3.02, 1.26, "ddd5cc")
                panel(x(.67), right, 2.51, 2.73, 1.28, "953d40")
            else:
                for u in (.13, .63):
                    post(x(u), .89, 1.64, -.33, "97352b", .078)
                plants(x(.43), 0, .94)
            return
        opening(color, 3.51, pier=.27)
        if node == 211:
            block(left, right, 2.84, 3.38, 0, .51, white)
            for j in (0, .5):
                a, b = x(j + .05), x(j + .45)
                block(a, b, .06, 2.89, back, back + .16, "3d3d40")
                window(a + .14, b - .94, .82, 2.42, back + .18, 3, "705842", "403b35")
                for k in range(13):
                    post(a + .2 + (b - a - 1.28) * k / 12, .84, 2.33, back + .27, "917353", .058)
                block(a, b, .08, .64, back + .2, back + .45, "716856")
                window(b - .86, b - .04, .19, 2.47, back + .51, 1, "56524b", "393735")
                post(b - .23, .93, 1.35, back + .58, "c8c3a4", .024)
                block(b - .96, b + .05, .03, .18, back + .52, back + .93, "8e897e")
                block(x(j + .02), x(j + .06), .08, 2.82, back, .21, "42454a")
            for u in (.48, .88):
                plants(x(u), 0, 1.16)
            storeys(3.54, ((.08, .44), (.55, .92)), balcony=True)
            for k in range(1, layers):
                y = 3.61 + (height - 3.54) * (k - 1) / (layers - 1)
                for j in range(12):
                    post(x((j + .5) / 12), y + .49, y + 1.04, .54, "565858", .035)
                panel(left, right, y + .99, y + 1.07, .56, charcoal)
            return
        if node == 40 and bay["relative"].real > 12:
            storeys(3.42, ((.13, .49), (.65, .9)), bars=True)
            block(x(.08), x(.94), 3.39, 4.35, 0, .23, "86715e")
            shutter(x(.12), x(.68), 2.66, "857a70", "5b4b42", -.91)
            window(x(.71), x(.96), .18, 2.44, -.53, 3, "494441")
            return
        if node == 40:
            window(x(.29), x(.86), .1, 2.52, back + .025, 4, "4d3f38", "665341")
            panel(left, right, .1, .53, back + .10, "85543f")
            block(left, right, 2.72, 3.21, .01, .27, "513c32")
            shelf(left, right, .04, 1.55, 3.42, "443e39", False, -.18)
            for u in (.08, .48, .92):
                post(x(u), .1, 3.34, 1.37, "453f35", .061)
            for u in (.14, .23, .78, .93):
                plants(x(u), .03, .82 + u * .42)
            storeys(3.54, ((.15, .8),), balcony=True)
            for u in (.04, .87):
                block(x(u), x(u + .08), 3.3, height, 0, .64, "665b54")
            return
        if node in {168, 187}:
            for j in range(1, layers):
                base = 3.52 + (j - 1) * (height - 3.52) / (layers - 1)
                gap = (height - 3.52) / (layers - 1)
                block(left, right, base, base + .23, 0, .29, "b9aa93")
                spans = (.32, .66) if node == 168 and offset < 0 else (.16, .39, .63, .85) if node == 168 else (.29, .56, .81)
                for u in spans:
                    center = x(u)
                    radius = .61 if node == 168 else .66
                    rise = base + gap * .57
                    low = base + .52
                    glass = "958c80" if node == 168 and offset > 0 and u < .4 else "4b4a46"
                    window(center - radius, center + radius, low, rise, .078, 2, glass, "9f927b")
                    for i in range(8):
                        a, b = math.pi * i / 8, math.pi * (i + 1) / 8
                        def arc(theta, r):
                            return center + r * math.cos(theta), rise + r * math.sin(theta), .146
                        polygon([(center, rise, .146), arc(a, radius), arc(b, radius)], glass)
                        polygon([arc(a, radius), arc(a, radius + .108), arc(b, radius + .108), arc(b, radius)], "c8ba9f")
                    panel(center - radius, center + radius, rise - .08, rise + .013, .16, white)
            if node == 168:
                block(x(.02), x(.97), height - .68, height + .03, .014, .52, "dfd6c0")
                for u in (.04, .32, .65, .95):
                    post(x(u), height, height + .68, .26, "5b5957", .088)
                if offset < 0:
                    shelf(left, right, -1, .95, height + .81, "726b60", False, -.14)
                    panel(left, right, height + .62, height + .75, .96, "77726b")
                else:
                    panel(left, right, height + .61, height + .69, .26, "9f6c55")
                    for j in range(17):
                        post(x((j + .5) / 17), height, height + .65, .26, "998a76")
                window(x(.14), x(.78), .16, 2.8, back + .11, 5, "535451")
                plants(x(.23), .11, 1.73)
                return
            block(x(.08), x(.47), 3.49, 4.13, .02, .65, white)
            for k in range(11):
                post(x(.09 + .037 * k), 4.12, 4.56, .68, "5c5051", .051)
            panel(x(.08), x(.47), 4.51, 4.58, .68, dark)
            condenser(x(.69), 3.79, .27)
            window(x(.22), x(.61), .12, 2.67, back + .08, 3, "474e4e", steel, True)
            for u in (.03, .91):
                block(x(u), x(u + .06), .07, 1.91, .01, .47, white)
            for k in range(19):
                post(x(.12 + .041 * k), .12, 1.47, .36, charcoal, .040)
            panel(x(.09), x(.91), 1.4, 1.49, .38, charcoal)
            panel(x(.09), x(.91), .08, .46, .39, charcoal)
            plants(x(.71), .08, 1.5)
            return
        storeys(3.51, ((.075, .48), (.52, .91)), bars=True)
        if node == 102:
            for a, b in ((left + .25, x(.15)), (x(.866), right - .25)):
                shutter(a, b, 2.78, steel, "65655f", back + .16)
            window(x(.16), x(.35), .79, 2.62, back + .16, 3, "4a4644", "b4aea0")
            folding_grille(x(.16), x(.35), .79, 2.61, back + .25)
            window(x(.36), x(.48), .13, 2.68, back + .17, 2, "70665a", "c3bcb0", True)
            window(x(.52), x(.85), .13, 2.69, back + .19, 3, "3b3430", "bbb7ac")
            for a, b in ((.52, .61), (.76, .85)):
                folding_grille(x(a), x(b), .48, 2.71, back + .27)
                panel(x(a), x(b), .12, .53, back + .31, "48605f")
            panel(x(.52), x(.85), 2.66, 2.95, back + .31, "285261")
            for u in (.15, .35, .49, .858):
                post(x(u), .31, 2.57, back + .34, "ac3830", .094)
            panel(x(.19), x(.32), 2.29, 2.54, back + .33, "aa422e")
            panel(x(.635), x(.738), 2.69, 2.82, back + .34, "a54d46")
            block(-.18, .18, .06, 3.51, back, .21, white)
            block(left, right, 3.04, 3.71, .03, .24, white)
            shelf(left, right, .04, .24, 3.04, "aea89e")
            for k in range(24):
                y = .12 + k * .122
                panel(-.18, .18, y, y + .012, .24, "827e76")
            for k in range(5):
                y = 3.1 + k * .125
                panel(left, right, y, y + .015, .253, "797670")
            return
        for u in (.06, .29, .55, .82):
            if u != .55:
                window(x(u), x(u + .15), .81, 2.28, back + .04, 3, "4b4640", "897761", True)
        window(x(.55), x(.79), .12, 2.39, back + .09, 2, "473b30", "8b775f")
        for u in (.54, .796):
            post(x(u), .62, 2.22, back + .17, "a93626", .11)
        post(x(.51), 2.57, 3.49, .05, charcoal, .028)
        disc(x(.51), 2.7, .13, .17, "a53624")
        panel(x(.55), x(.73), 2.38, 2.59, back + .18, "a43629")
        panel(left, right, 3.45, 4.68, .06, "b6ada0")
        panel(left, right, 4.27, 4.39, .09, "764b37")
        shade(left, right, 3.39, 3.31, .98, "716860")
        panel(x(.59), x(.85), 2.47, 2.92, -.13, "975536")
        panel(x(.61), x(.84), 2.52, 2.79, -.085, "bc854b")
        block(x(.31), x(.74), .07, .79, back + .32, -.19, "733e32")
        block(x(.29), x(.76), .75, .86, back + .28, -.13, "d8c9b6")
        for i in range(8):
            u = x(.31 + i * .053)
            block(u, u + .20, .86, 1.02 + (i % 3) * .04, -.51, -.23, "7d8059" if i % 2 else "9a6242")
        for u in (.19, .74, .82, .91):
            plants(x(u), .04, 1.26 if u > .77 else .86)
        for i in range(14):
            y = 3.54 + i * .119
            panel(left, right, y, y + .016, .11, "837267")
        return

    if node in {64, 144, 87, 196, 249}:
        if node == 64 and heading == 167:
            back = -min(2.32, bay["depth"] * .5)
            opening("d2c1c8", 3.48, pier=.19)
            window(left + .26, right - .26, .32, 3.13, back + .046, 4, "6d6462", "77696b")
            for u in (.10, .48, .72):
                panel(x(u), x(u + .12), .57, 2.5, back + .12, "ac6477")
            shade(left, right, 3.45, 3.34, 1.51, "d79ea7")
            block(left, right, 3.49, height - .11, 0, 1.51, "cf8ba3", False)
            panel(left, right, height - .12, height, 1.54, "8a4c5f")
            panel(left, right, 3.52, 3.58, 1.53, "f7cdd1")
            if bay["index"] == 1:
                for u in (.18, .84):
                    post(x(u), .09, 3.47, 1.08, "a86278", .23)
                panel(x(.1), x(.93), 2.88, 3.29, 1.1, "a6506b")
            return
        if node == 64:
            back = -min(3.62, bay["depth"] * .59)
            opening("cac7c4", 3.66, pier=.39)
            window(x(.03), x(.77), .42, 3.39, back + .14, 5, "4c565b", steel)
            block(x(.63), x(.69), .04, 3.7, back, .14, "d7d7d5")
            for j in range(4):
                block(x(.14), x(.62), .07, .17 + j * .11, -3, -.42 - j * .51, concrete)
            storeys(3.66, ((.09, .84),))
            return
        if node == 249:
            opening("647f54", 2.81, pier=.20, inner="8b9f78")
            window(x(.21), x(.51), .81, 1.95, back + .06, 3, charcoal, "9ea198", True)
            panel(x(.63), x(.86), .1, 2.43, back + .071, "9e4734")
            block(left, right, .06, .71, back, .10, "a1957d")
            shade(left - .22, right + .24, 3.21, 2.92, 1.14, "304c72")
            bay["metal_roof"] = True
            bay["roof_color"] = "344e79"
            return
        if node == 196:
            opening("b8ad94", 2.71, pier=.18)
            shade(left, right, 3.36, 2.71, 1.05, "a75042")
            bay["metal_roof"] = True
            bay["roof_color"] = "a25d4b"
            if bay["index"] == 0:
                shutter(left + .19, right - .20, 2.35, "658393", "435866", back + .03)
            else:
                window(left + .21, right - .21, .14, 2.41, back + .02, 4, "3a3631", "9d8d74")
                panel(x(.15), x(.76), 2.47, 3.40, 1.085, "8fada9")
            return
        if node == 87:
            back = -min(3.71, bay["depth"] * .76)
        opening("b3a176", 3.46, pier=.103 if node == 87 else .23)
        storeys(3.5, ((.16, .80),), bars=True)
        block(left, right, 2.94, 3.52, 0, .52, "a9966a" if node == 87 else "598e76")
        for i in range(6):
            u = x((i + .5) / 6)
            shelf(u - .053, u + .053, 0, 1.49, 3.63, "77716c", tilt=-.11)
        shelf(left, right, 0, 1.48, 3.6, "a49680", False, -.12)
        if width > 2.1:
            for u in (.15, .84):
                a = x(u)
                goods(a - .44, a + .43, .45, back * .51, 4, 4, ("9b7756", "a08c7b", "61675a", "949886"))
        if node == 87:
            n = round(width * 3.6)
            for j in range(n):
                post(x((j + .5) / n), 2.96, 3.49, .54, "786f55", .028)
            for z in (.36, .86, 1.35):
                panel(left, right, 3.43, 3.55, z, "494641")
            if offset > 0:
                panel(left + .085, left + .78, 2.89, 3.05, .58, "ac372c")
                for j in range(5):
                    u = x(.13 + j * .098)
                    h = .39 + .13 * (j % 3)
                    z = -.1 - ((j % 2) * .42)
                    tone = ("c0bfb0", "8c7161", "745040")[j % 3]
                    for k in range(8):
                        a, b = math.tau * k / 8, math.tau * (k + 1) / 8
                        def pot(angle, radius, y):
                            return u + radius * math.cos(angle), y, z + radius * math.sin(angle)
                        polygon([pot(a, .14, .08), pot(a, .25, h), pot(b, .25, h), pot(b, .14, .08)], tone)
                        polygon([pot(a, .25, h), pot(a, .20, h + .03), pot(b, .20, h + .03), pot(b, .25, h)], "d2c4ad")
                        polygon([(u, h, z), pot(a, .20, h + .03), pot(b, .20, h + .03)], "564942")
            elif width > 2.1:
                for k in range(5):
                    u = x(.13 + k * .18)
                    block(u - .19, u + .18, .09, .45 + k * .041, -.54, .13, "afb29e" if k % 2 else "649485")
            else:
                window(x(.19), x(.85), .11, 2.23, back + .07, 2, "3d3d39", dark)
        else:
            block(x(.39), x(.78), .14, 1.21, back, back * .32, "8a7965")
            panel(x(.39), x(.78), .17, 1.16, back * .32 + .07, "70a37b")
            panel(left, right, 3.3, 3.57, .77, "5b8e55")
            post(x(.75), .1, 3.17, .065, white, .18)
        return

    if node in {2, 30, 243}:
        color = "a5a299" if node != 159 else ("9b8e75", "937c63", "af7b55")[bay["index"] % 3]
        opening(color, 3.35, pier=.26)
        storeys(3.36, ((.08, .9),), bars=True, balcony=node == 159)
        if node == 2:
            if offset < 0:
                window(x(.14), x(.81), .61, 2.63, back + .075, 3, "34302c", dark)
                for i in range(3):
                    u = x(.26 + .21 * i)
                    block(u - .22, u + .22, .41, .51, back * .74, -.29, "a69785")
                    panel(u - .22, u + .22, .5, .97, back * .72, "b4a797")
                    post(u, .09, .39, -.33, steel)
                plants(x(.1), 0, 1.45)
                plants(x(.82), -.16)
                for u in (.24, .73):
                    post(x(u), 2.46, 3.49, .25, dark, .026)
                    block(x(u) - .17, x(u) + .17, 2.35, 2.51, .02, .41, "734939")
                    disc(x(u), 2.51, .43, .21, "586a3c")
            else:
                shade(left, right, 3.42, 2.91, 1.27, "41886f", "e3edd8")
                block(x(.05), x(.68), .09, 1.07, -.56, .11, "a93a30")
                window(x(.07), x(.67), 1.06, 1.94, .046, 4, "54463a", white)
                panel(x(.03), x(.76), 1.94, 2.28, .19, "a92d22")
        elif node == 30:
            shutter(left + .25, right - .21, 2.89, "a4a096", "746f69", -.13)
            block(left, right, 3.0, 4.16, .01, .34, "38343c")
            for u in (.09, .875):
                post(x(u), .21, 2.82, .044, "332d37", .38)
        elif node == 243:
            shade(left, right, 3.63, 2.69, 1.12, "4675a7", white)
            block(x(.07), x(.71), .12, .91, -.62, .024, "755542")
            shelf(x(.11), x(.87), -.55, .28, .88, steel)
        return
    raise ValueError(f"No elevation for {bay['elevation']}")
