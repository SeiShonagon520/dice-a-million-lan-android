"""Extract clean numeric game catalog (chars, dice, enchants) from decompiled GML for the Co-op Bot."""

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DUMP_DIR = ROOT / "extracted" / "bot_dump"
OUT_PATH = Path(__file__).resolve().parent / "game_catalog.json"


def extract_delimited_block(src: str, start_idx: int, open_ch: str, close_ch: str) -> str:
    depth = 0
    in_str = False
    esc = False
    for i in range(start_idx, len(src)):
        ch = src[i]
        if in_str:
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
            continue
        if ch == '"':
            in_str = True
        elif ch == open_ch:
            depth += 1
        elif ch == close_ch:
            depth -= 1
            if depth == 0:
                return src[start_idx : i + 1]
    raise RuntimeError(f"Unclosed block {open_ch}...{close_ch} at {start_idx}")


def extract_array_block(src: str, var_name: str) -> str:
    marker = f"global.{var_name} = ["
    idx = src.find(marker)
    if idx < 0:
        raise RuntimeError(f"Could not find {marker}")
    return extract_delimited_block(src, idx + len(marker) - 1, "[", "]")


def extract_named_block(obj: str, key: str, open_ch: str, close_ch: str) -> str:
    m = re.search(rf"\b{key}\s*:\s*\{open_ch}", obj, re.S)
    if not m:
        return ""
    return extract_delimited_block(obj, m.end() - 1, open_ch, close_ch)


def split_top_level_objects(array_text: str) -> list[str]:
    objs = []
    depth = 0
    start = -1
    in_str = False
    esc = False
    for i, ch in enumerate(array_text):
        if in_str:
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
            continue
        if ch == '"':
            in_str = True
        elif ch == "{":
            if depth == 0:
                start = i
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0 and start >= 0:
                objs.append(array_text[start : i + 1])
                start = -1
    return objs


def find_str(block: str, key: str, default: str = "") -> str:
    m = re.search(rf'\b{key}\s*:\s*"([^"]*)"', block)
    return m.group(1) if m else default


def find_num(block: str, key: str, default: float = 0.0) -> float:
    m = re.search(rf"\b{key}\s*:\s*(-?\d+(?:\.\d+)?)", block)
    return float(m.group(1)) if m else default


def find_str_list(block: str, key: str) -> list[str]:
    m = re.search(rf"\b{key}\s*:\s*\[([^\]]*)\]", block, re.S)
    if not m:
        return []
    return re.findall(r'"([^"]+)"', m.group(1))


def parse_chars(src: str) -> list[dict]:
    arr = extract_array_block(src, "charlist")
    out = []
    for obj in split_top_level_objects(arr):
        ide = find_str(obj, "ide")
        if not ide:
            continue
        stats_blk = extract_named_block(obj, "stats", "{", "}")
        kit_blk = extract_named_block(obj, "kit", "{", "}")
        dice_arr = extract_named_block(kit_blk, "dice", "[", "]") if kit_blk else ""
        kit_dice = []
        for die_obj in split_top_level_objects(dice_arr):
            elem = find_str(die_obj, "elem")
            q = int(find_num(die_obj, "q", 0))
            if elem and q > 0:
                kit_dice.append({"ide": elem, "q": q})
        out.append(
            {
                "ide": ide,
                "rolls": int(find_num(stats_blk, "rolls", 5)),
                "handsize": int(find_num(stats_blk, "handsize", 5)),
                "diceperturn": int(find_num(stats_blk, "diceperturn", 8)),
                "charm": find_num(stats_blk, "charm", 1.0),
                "kit_dice": kit_dice,
            }
        )
    return out


# Verified real multiplier / permanent-scaling dice in native obj_deckctrl scoring
KNOWN_REAL_MULT_DICE = {
    "glass",         # full-table x2
    "diamond",       # full-table x5
    "gold",          # same-face dice x5
    "d4translucid",  # area multiplier
    "d20translucid", # area multiplier + high base 1-20
    "ivory",         # permanent +0.2 face multiplier on host
}


def parse_dice(src: str) -> list[dict]:
    arr = extract_array_block(src, "dicelist")
    out = []
    for idx, obj in enumerate(split_top_level_objects(arr)):
        ide = find_str(obj, "ide")
        if not ide:
            continue
        rarity = int(find_num(obj, "rarity", 0))
        prio = int(find_num(obj, "prio", 0))
        func = find_str(obj, "func", "none")
        faces_desc = find_str(obj, "faces_desc", "")
        tags = find_str_list(obj, "tag")
        kws = find_str_list(obj, "kw")

        faces_blk = extract_named_block(obj, "faces", "[", "]")
        face_vals: list[float] = []
        if faces_blk:
            for fm in re.finditer(r"value\s*:\s*(-?\d+(?:\.\d+)?)", faces_blk):
                face_vals.append(float(fm.group(1)))

        # Handle large-range dice (d100, d666) whose faces are generated dynamically
        if (not face_vals or max(face_vals) == 0.0) and faces_desc:
            rm = re.match(r"^(\d+)-(\d+)$", faces_desc.strip())
            if rm:
                lo, hi = int(rm.group(1)), int(rm.group(2))
                avg_face = round((lo + hi) / 2.0, 3)
                max_face = float(hi)
                int_faces = []
                has_odd = True
                has_even = True
            else:
                avg_face = round(sum(face_vals) / len(face_vals), 3) if face_vals else 0.0
                max_face = max(face_vals) if face_vals else 0.0
                int_faces = [int(v) for v in face_vals if v == int(v) and v > 0]
                has_odd = any(v % 2 == 1 for v in int_faces)
                has_even = any(v % 2 == 0 for v in int_faces)
        else:
            avg_face = round(sum(face_vals) / len(face_vals), 3) if face_vals else 0.0
            max_face = max(face_vals) if face_vals else 0.0
            int_faces = [int(v) for v in face_vals if v == int(v) and v > 0]
            has_odd = any(v % 2 == 1 for v in int_faces)
            has_even = any(v % 2 == 0 for v in int_faces)

        all_odd = (has_odd and not has_even) or ("faces_odd" in tags and "faces_even" not in tags)
        all_even = (has_even and not has_odd) or ("faces_even" in tags and "faces_odd" not in tags)

        is_mult = (
            ide in KNOWN_REAL_MULT_DICE
            or any(t in ("mult", "multi", "xmult") for t in tags)
            or "x" in faces_desc.lower()
        )
        out.append(
            {
                "ide": ide,
                "number_ide": idx,
                "rarity": rarity,
                "prio": prio,
                "func": func,
                "faces_desc": faces_desc,
                "faces": int_faces[:24],
                "face_count": len(face_vals),
                "avg_face": avg_face,
                "max_face": max_face,
                "has_odd": has_odd,
                "has_even": has_even,
                "all_odd": all_odd,
                "all_even": all_even,
                "tags": tags,
                "kw": kws,
                "is_mult": is_mult,
            }
        )
    return out


def parse_enchants(src: str) -> list[dict]:
    arr = extract_array_block(src, "enchantlist")
    out = []
    for idx, obj in enumerate(split_top_level_objects(arr)):
        ide = find_str(obj, "ide")
        if not ide:
            continue
        out.append({"ide": ide, "type": "none" if ide == "none" else "enchant", "number_ide": idx})
    return out


def main() -> None:
    char_src = (DUMP_DIR / "gml_Object_obj_charlist_Create_0.gml").read_text(encoding="utf-8")
    dice_src = (DUMP_DIR / "gml_Object_obj_dicelist_Create_0.gml").read_text(encoding="utf-8")

    chars = parse_chars(char_src)
    dice = parse_dice(dice_src)
    enchants = parse_enchants(dice_src)

    catalog = {
        "version": "1.1.0.8",
        "chars": chars,
        "dice": dice,
        "enchants": enchants,
    }
    OUT_PATH.write_text(json.dumps(catalog, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Wrote {OUT_PATH}: {len(chars)} chars, {len(dice)} dice, {len(enchants)} enchants")
    for c in chars:
        tot = sum(d["q"] for d in c["kit_dice"])
        print(f"  char {c['ide']:8s}: r={c['rolls']} h={c['handsize']} d={c['diceperturn']} c={c['charm']} kit_total={tot:2d} {c['kit_dice']}")


if __name__ == "__main__":
    main()
