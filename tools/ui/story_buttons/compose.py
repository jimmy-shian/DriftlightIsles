"""組合原稿並交給 Godot 離線烘焙。用專案根目錄執行，無須第三方套件。"""
import json
import re
from pathlib import Path
from xml.etree import ElementTree
from journal import ICONS, INK, WASHES
import structures
import field
import motion
import plates
import compositions
import companions
import island_lab
import supplies
import wayfinder

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'build/button_art'
OUT.mkdir(exist_ok=True, parents=True)
CELL = 144
COLUMNS = 12
EXTRA_CELL = 112


def wrap(w, h, width, height, art):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {width} {height}">{art}</svg>'


def frame(art):
    shades = sorted(set(re.findall(r'url\(#w([0-9A-F]{6})\)', art)))
    washes = ""
    for shade in shades:
        light, deep = WASHES["#" + shade]
        washes += (f'<linearGradient id="w{shade}" x1="0%" y1="0%" x2="42%" y2="100%">'
                   f'<stop stop-color="#{light}"/><stop offset=".47" stop-color="#{shade}"/>'
                   f'<stop offset=".89" stop-color="#{deep}"/><stop offset="1" stop-color="#{shade}"/>'
                   '</linearGradient>')
    return (f'<defs>{washes}</defs><g stroke="{INK}" stroke-width="1.5" '
            f'stroke-linecap="round" stroke-linejoin="round" fill="none">{art}</g>')


def compose():
    icons = {}
    for group in (ICONS, motion.ICONS, structures.ICONS, field.ICONS):
        assert not icons.keys() & group.keys()
        icons.update(group)
    compositions.finish(icons)
    assert wayfinder.TABS.keys() <= icons.keys()
    icons.update(wayfinder.TABS)
    # 寬幅送魚圖排在整列開頭，與其他按鈕共用同一張圖集。
    for i in range(4):
        key = f"send_{i}"
        icons[key] = icons.pop(key)
    specs = {}
    layout = {}
    cursor = 0
    for name, art in icons.items():
        cols = 3 if name.startswith('send_') else 1
        x, y = cursor % COLUMNS, cursor // COLUMNS
        if x + cols > COLUMNS:
            cursor += COLUMNS - x
            x, y = 0, y + 1
        layout[name] = [x*CELL, y*CELL, cols*CELL, CELL]
        svg = wrap(CELL*cols*2, CELL*2, cols*100, 100, frame(art))
        ElementTree.fromstring(svg)
        specs[name] = svg
        cursor += cols
    # 新圖另放一張，原圖集、放養長圖的座標和舊圖稿的亂數序列不變。
    extra = {}
    sections = {}
    for section, group in [('設定與安全', wayfinder.SETTINGS), ('材料與建造', supplies.ICONS),
                           ('地圖與故事', wayfinder.EXPLORE), ('夥伴與生態', companions.ICONS),
                           ('島嶼試作', island_lab.ICONS)]:
        sections[section] = list(group)
        for name, art in group.items():
            assert name not in layout, name
            y, x = divmod(len(extra), COLUMNS)
            layout[name] = [x * EXTRA_CELL, y * EXTRA_CELL, EXTRA_CELL, EXTRA_CELL]
            # 為反白墨線與縮圖濾鏡預留透明邊，避免相鄰格沾色。
            svg = wrap(EXTRA_CELL*2, EXTRA_CELL*2, 108, 108, frame(f'<g transform="translate(4 4)">{art}</g>'))
            ElementTree.fromstring(svg)
            extra[name] = svg
    extra_height = ((len(extra) + COLUMNS - 1) // COLUMNS) * EXTRA_CELL
    assert max(extra_height, COLUMNS * EXTRA_CELL) <= 2048
    entries = ['# 由 tools/ui/story_buttons/compose.py 依圖稿產生。','extends RefCounted','',
               'const SECTIONS: Dictionary = ' + json.dumps(sections,ensure_ascii=False,indent='\t'),
               '', 'const REGIONS: Dictionary[String, Rect2] = {']
    for k, xywh in layout.items():
        entries.append(f'\t"{k}": Rect2({", ".join(map(str,xywh))}),')
    entries += ['}', '']
    (ROOT/'game/scripts/ui/story_regions.gd').write_text('\n'.join(entries), encoding='utf8')
    slabs = {key+('_on' if on else ''): wrap(*plates.plate(key, on)) for key in plates.SIZES for on in (False, True) if key != "panel" or not on}
    for on in (False, True):
        slabs['wing_track_on' if on else 'wing_track'] = wrap(*plates.switch(on))
    for key, glyphs, w, h, bases in [('icons',specs,COLUMNS*CELL,((cursor + COLUMNS - 1)//COLUMNS)*CELL,slabs),
                                     ('actions',extra,COLUMNS*EXTRA_CELL,extra_height,{})]:
        output = 'art.json' if key == 'icons' else 'actions.json'
        (OUT/output).write_text(json.dumps(dict(atlas=key,plates=bases,glyphs=glyphs,layout={k:layout[k] for k in glyphs},width=w,height=h)),encoding='utf8')
    print(f'圖示 {len(layout)} 枚，底板 {len(slabs)} 張')


if __name__ == '__main__':
    compose()
