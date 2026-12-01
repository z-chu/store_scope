# Draws the README illustrations as plain SVG, in English and Chinese.
#
#   python3 docs/images/draw.py docs/images
#
# Edit the strings in L or the layout functions, then rerun.
import sys, os
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
SANS = "-apple-system, 'PingFang SC', 'Hiragino Sans GB', 'Microsoft YaHei', 'Noto Sans CJK SC', 'Segoe UI', Roboto, sans-serif"
MONO = "SFMono-Regular, Menlo, Consolas, 'Liberation Mono', monospace"
BLUE, TEAL, ORANGE, GREEN, RED, GREY = "#2F6FEB", "#0F9D8A", "#E8833A", "#22A06B", "#E5484D", "#98A2B3"
INK, SUB, LINE, BG = "#1F2937", "#5B6472", "#E3E8EF", "#FFFFFF"

def svg(w, h, body):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">
<defs>
  <marker id="arr" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{SUB}"/></marker>
  <marker id="arrB" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{BLUE}"/></marker>
  <filter id="sh" x="-10%" y="-10%" width="120%" height="130%"><feDropShadow dx="0" dy="2" stdDeviation="3" flood-color="#1F2937" flood-opacity="0.10"/></filter>
</defs>
<rect x="0.5" y="0.5" width="{w-1}" height="{h-1}" rx="18" fill="#F7F9FC" stroke="{LINE}"/>
{body}
</svg>
'''

def t(x, y, s, size=14, fill=INK, weight=400, anchor="start", mono=False, extra=""):
    fam = MONO if mono else SANS
    s = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    return f'<text x="{x}" y="{y}" font-family="{fam}" font-size="{size}" font-weight="{weight}" fill="{fill}" text-anchor="{anchor}" {extra}>{s}</text>'

def phone(x, y, w, h, content="", opacity=1, highlight=None, tabs=None):
    o = f' opacity="{opacity}"' if opacity != 1 else ""
    out = [f'<g{o}>',
           f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="20" fill="#11182B" filter="url(#sh)"/>',
           f'<rect x="{x+7}" y="{y+16}" width="{w-14}" height="{h-28}" rx="10" fill="{BG}"/>',
           f'<rect x="{x+w/2-16}" y="{y+6}" width="32" height="5" rx="2.5" fill="#3A4256"/>']
    out.append(content)
    if tabs:
        ty = y + h - 12 - 28
        out.append(f'<rect x="{x+7}" y="{ty}" width="{w-14}" height="28" fill="#F1F4F8"/>')
        n = len(tabs)
        for i, lab in enumerate(tabs):
            cx = x + 7 + (w - 14) * (i + .5) / n
            col = BLUE if i == highlight else GREY
            out.append(f'<circle cx="{cx}" cy="{ty+10}" r="4" fill="{col}"/>')
            out.append(t(cx, ty+24, lab, 9, col, 600, "middle"))
    out.append('</g>')
    return "\n".join(out)

def rows(x, y, w, n=4, gap=22, color="#E6ECF5", accent=None):
    out = []
    for i in range(n):
        yy = y + i * gap
        out.append(f'<rect x="{x}" y="{yy}" width="14" height="14" rx="4" fill="{accent or color}"/>')
        out.append(f'<rect x="{x+20}" y="{yy+2}" width="{w-20}" height="5" rx="2.5" fill="{color}"/>')
        out.append(f'<rect x="{x+20}" y="{yy+10}" width="{(w-20)*0.6}" height="4" rx="2" fill="{color}"/>')
    return "\n".join(out)

def pill(x, y, s, fg, bg, size=11, mono=False, pad=8, w=None):
    if w is None:
        if mono:
            tw = len(s) * size * 0.62
        else:
            tw = sum(size if ord(c) > 0x2E7F else size * 0.56 for c in s)
        w = tw + pad * 2
    return (f'<rect x="{x}" y="{y}" width="{w}" height="{size+10}" rx="{(size+10)/2}" fill="{bg}"/>' +
            t(x + w/2, y + size + 3, s, size, fg, 600, "middle", mono)), w

def arrow(x1, y1, x2, y2, color=SUB, dash=False, label=None, lx=None, ly=None, marker="arr", width=1.8, mono=True):
    d = ' stroke-dasharray="6 5"' if dash else ""
    s = f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="{width}"{d} marker-end="url(#{marker})"/>'
    if label:
        s += t(lx if lx is not None else (x1+x2)/2, ly if ly is not None else (y1+y2)/2 - 8, label, 12, color, 600, "middle", mono)
    return s

# ---------------------------------------------------------------- strings
L = {
 "zh": dict(
   page="页面", vm_tag="store_scope 负责创建和释放", api="API / 数据库",
   f1="普通状态", f2="请求状态", f3="派生值",
   bind="space.bind", share="space.share", notify="值变了，页面重建",
   s1="① 打开页面", s2="② 使用中", s3="③ 离开页面",
   c1="创建，调用 init()", c2="页面读写它的状态", c3="自动调用 dispose()",
   life_cap="ViewModel 跟着页面出现和消失，State 里不用写 dispose()",
   ini="还没开始", load="加载中", ok="成功", fail="失败",
   okv="数据在 value 里", failv="错误在 error 里",
   e_run="开始请求", e_ok="成功", e_err="出错", e_retry="重试", e_again="刷新，再请求一次",
   onscreen="Tab 1 在屏上", switched="切到 Tab 2 之后",
   listening="监听中：数据变了就重建", paused="已暂停：不监听，不计算",
   still="Tab 1 仍在 IndexedStack 里", tab1="商品", tab2="订单",
   back="切回 Tab 1 时，用最新数据重建一次",
 ),
 "en": dict(
   page="Page", vm_tag="created and disposed by store_scope", api="API / database",
   f1="plain state", f2="request state", f3="derived value",
   bind="space.bind", share="space.share", notify="value changed, page rebuilds",
   s1="① Page opens", s2="② In use", s3="③ Page closes",
   c1="created, init() runs", c2="the page reads and writes it", c3="dispose() runs for you",
   life_cap="The view model comes and goes with its page; no dispose() in your State",
   ini="not started", load="loading", ok="success", fail="failure",
   okv="data is in value", failv="error is in error",
   e_run="request", e_ok="succeeds", e_err="throws", e_retry="retry", e_again="refresh, request again",
   onscreen="Tab 1 on screen", switched="After switching to Tab 2",
   listening="listening: rebuilds on change", paused="paused: no listening, no computing",
   still="Tab 1 is still in the IndexedStack", tab1="Shop", tab2="Orders",
   back="Back on Tab 1, it rebuilds once with the latest data",
 ),
}

def architecture(s):
    b = []
    b.append(phone(30, 40, 150, 260, rows(50, 76, 110, 5, 26)))
    b.append(t(105, 30, s["page"], 15, INK, 700, "middle"))
    b.append(t(105, 252, "vm.x.build(…)", 10, BLUE, 600, "middle", True))
    x, y, w, h = 310, 40, 300, 260
    b.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="16" fill="{BG}" stroke="{BLUE}" stroke-width="2" filter="url(#sh)"/>')
    b.append(t(x+20, y+34, "ViewModel", 20, BLUE, 700, mono=True))
    b.append(t(x+20, y+56, s["vm_tag"], 12, SUB))
    fields = [("ValueNotifier", s["f1"], "Flutter", GREY), ("UiStateNotifier", s["f2"], "ui_state", ORANGE), ("ComputedNotifier", s["f3"], "listenable_kit", TEAL)]
    for i, (name, desc, pkg, col) in enumerate(fields):
        fy = y + 78 + i * 58
        b.append(f'<rect x="{x+16}" y="{fy}" width="{w-32}" height="46" rx="10" fill="#F7F9FC" stroke="{LINE}"/>')
        b.append(f'<rect x="{x+16}" y="{fy}" width="5" height="46" rx="2.5" fill="{col}"/>')
        b.append(t(x+32, fy+20, name, 13, INK, 600, mono=True))
        b.append(t(x+32, fy+37, desc, 11, SUB))
        p, pw = pill(0, 0, pkg, "#FFFFFF", col, 10, True)
        b.append(f'<g transform="translate({x+w-28-pw},{fy+13})">{p}</g>')
    b.append(f'<rect x="720" y="125" width="120" height="90" rx="14" fill="{BG}" stroke="{LINE}" filter="url(#sh)"/>')
    b.append('<path d="M757 170 a14 14 0 0 1 4-27 a20 20 0 0 1 38 4 a12 12 0 0 1 2 23 z" fill="#E6ECF5" stroke="#B8C4D6"/>')
    b.append(t(780, 200, s["api"], 11, SUB, 600, "middle"))
    b.append(arrow(190, 110, 300, 110, BLUE, label=s["bind"], ly=100, marker="arrB"))
    b.append(arrow(300, 230, 190, 230, SUB, dash=True))
    b.append(t(245, 252, s["notify"], 11, SUB, 400, "middle"))
    b.append(arrow(618, 170, 712, 170, SUB, label=s["share"], ly=160))
    return svg(870, 330, "\n".join(b))

def lifecycle(s):
    b = []
    cols = [(40, s["s1"], s["c1"], BLUE, 1, False), (300, s["s2"], s["c2"], BLUE, 1, False), (560, s["s3"], s["c3"], GREY, .45, True)]
    for i, (x, title, cap, col, op, gone) in enumerate(cols):
        b.append(t(x+95, 34, title, 15, INK, 700, "middle"))
        content = rows(x+52, 82, 86, 4, 24, accent=None)
        b.append(phone(x+40, 46, 110, 170, content, op))
        vy = 232
        dash = ' stroke-dasharray="5 4"' if gone else ""
        b.append(f'<rect x="{x+10}" y="{vy}" width="170" height="54" rx="12" fill="{BG if not gone else "#F2F4F7"}" stroke="{col}" stroke-width="2"{dash}/>')
        b.append(t(x+95, vy+22, "CounterVm", 13, col if not gone else SUB, 700, "middle", True))
        b.append(t(x+95, vy+41, cap, 11, SUB, 400, "middle"))
        if i < 2:
            b.append(arrow(x+200, 140, x+250, 140, SUB))
    b.append(t(395, 322, s["life_cap"], 13, SUB, 400, "middle"))
    return svg(790, 340, "\n".join(b))

def states(s):
    b = []
    def box(x, y, name, label, col, icon):
        b.append(f'<rect x="{x}" y="{y}" width="160" height="76" rx="14" fill="{BG}" stroke="{col}" stroke-width="2" filter="url(#sh)"/>')
        b.append(icon(x+30, y+38))
        b.append(t(x+56, y+33, name, 13, INK, 700, mono=True))
        b.append(t(x+56, y+53, label, 12, SUB))
    ic_init = lambda cx, cy: f'<circle cx="{cx}" cy="{cy}" r="12" fill="none" stroke="{GREY}" stroke-width="2.5" stroke-dasharray="4 3"/>'
    ic_load = lambda cx, cy: (f'<circle cx="{cx}" cy="{cy}" r="12" fill="none" stroke="#F6D9C2" stroke-width="3"/>'
                              f'<path d="M{cx} {cy-12} a12 12 0 0 1 12 12" fill="none" stroke="{ORANGE}" stroke-width="3" stroke-linecap="round"/>')
    ic_ok = lambda cx, cy: (f'<circle cx="{cx}" cy="{cy}" r="13" fill="{GREEN}"/>'
                            f'<path d="M{cx-6} {cy} l4 5 l8 -10" stroke="#fff" stroke-width="2.6" fill="none" stroke-linecap="round" stroke-linejoin="round"/>')
    ic_fail = lambda cx, cy: (f'<circle cx="{cx}" cy="{cy}" r="13" fill="{RED}"/>'
                              f'<path d="M{cx-5} {cy-5} l10 10 m0 -10 l-10 10" stroke="#fff" stroke-width="2.6" stroke-linecap="round"/>')
    box(30, 132, "UiInitial", s["ini"], GREY, ic_init)
    box(270, 132, "UiLoading", s["load"], ORANGE, ic_load)
    box(530, 40, "UiSuccess", s["ok"], GREEN, ic_ok)
    box(530, 224, "UiFailure", s["fail"], RED, ic_fail)
    b.append(t(700, 140, s["okv"], 11, GREEN, 600, "end"))
    b.append(t(700, 322, s["failv"], 11, RED, 600, "end"))
    b.append(arrow(194, 170, 262, 170, SUB, label=s["e_run"], ly=160, mono=False))
    b.append(arrow(434, 158, 522, 88, SUB))
    b.append(t(468, 110, s["e_ok"], 11, SUB, 600, "middle"))
    b.append(arrow(434, 182, 522, 252, SUB))
    b.append(t(468, 236, s["e_err"], 11, SUB, 600, "middle"))
    # retry: failure -> loading (curve under)
    b.append(f'<path d="M530 280 C 420 330, 350 300, 350 216" fill="none" stroke="{RED}" stroke-width="1.8" stroke-dasharray="6 5" marker-end="url(#arr)"/>')
    b.append(t(420, 318, s["e_retry"], 12, RED, 600, "middle"))
    # again: success -> loading (curve over)
    b.append(f'<path d="M530 60 C 420 10, 350 40, 350 124" fill="none" stroke="{SUB}" stroke-width="1.8" stroke-dasharray="6 5" marker-end="url(#arr)"/>')
    b.append(t(400, 26, s["e_again"], 11, SUB, 600, "middle"))
    return svg(730, 350, "\n".join(b))

def tabs(s):
    b = []
    b.append(t(170, 34, s["onscreen"], 15, INK, 700, "middle"))
    b.append(phone(110, 50, 120, 210, rows(124, 82, 92, 5, 24, accent="#CFE0FF"), tabs=[s["tab1"], s["tab2"]], highlight=0))
    p, pw = pill(0, 0, s["listening"], "#FFFFFF", GREEN, 11)
    b.append(f'<g transform="translate({170-pw/2},272)">{p}</g>')
    b.append(arrow(300, 155, 380, 155, SUB))
    b.append(t(590, 34, s["switched"], 15, INK, 700, "middle"))
    # tab 1 layer, pushed back and faded
    b.append(f'<g opacity="0.55"><rect x="470" y="62" width="150" height="196" rx="14" fill="#E9EDF3" stroke="#C7CFDB" stroke-dasharray="6 4"/>{rows(484, 98, 100, 5, 24, color="#D5DCE6", accent="#C9D6EE")}</g>')
    b.append(t(484, 84, s["tab1"], 11, SUB, 700))
    b.append(f'<g><circle cx="530" cy="225" r="16" fill="{GREY}"/><rect x="523.5" y="217" width="4.5" height="16" rx="1.5" fill="#fff"/><rect x="532" y="217" width="4.5" height="16" rx="1.5" fill="#fff"/></g>')
    # tab 2 on top
    b.append(phone(580, 50, 120, 210, rows(594, 82, 92, 3, 30, accent="#FDE3CF"), tabs=[s["tab1"], s["tab2"]], highlight=1))
    p, pw = pill(0, 0, s["paused"], "#FFFFFF", GREY, 11)
    b.append(f'<g transform="translate({545-pw/2},272)">{p}</g>')
    b.append(t(545, 316, s["still"], 11, SUB, 400, "middle"))
    b.append(t(410, 346, s["back"], 13, SUB, 400, "middle"))
    return svg(820, 366, "\n".join(b))

for lang, s in L.items():
    for name, fn in [("architecture", architecture), ("lifecycle", lifecycle), ("ui-state", states), ("tabs", tabs)]:
        open(os.path.join(OUT, f"{name}.{lang}.svg"), "w").write(fn(s))
print("ok")
