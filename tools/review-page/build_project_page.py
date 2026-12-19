#!/usr/bin/env python3
"""프로젝트 전체를 함께 읽는 리뷰의 페이지를 만든다 — 지도 한 장 + 단위마다 한 장. 표준 라이브러리만 쓴다(python 3.9 이상).

python3 build_project_page.py <대상 저장소> <페이지 폴더>

입력 (<페이지 폴더>/data/):
  project.json  target{label} · head(커밋, 없으면 HEAD) · summary(선택) · units(읽는 차례대로)
                단위 = {id, title, kind: read|skip, reason(skip이면 필수), files: [경로 또는 패턴]}
                패턴: 정확한 경로 · * (/를 넘지 않음) · ** (/를 넘음, **/ 는 폴더 0개 이상)
  <id>.json     read 단위의 덩어리 {"chunks": [{file, lines: [시작, 끝], title, what, why, review, talk, fold}]}
                설명 칸의 이름·필수 여부는 build_review_page.py의 덩어리와 같다. 없으면 그 단위는 "아직 읽지 않음".
                단위 id에 index·project는 쓰지 않는다(지도 index.html · data/project.json과 겹친다).
출력 (<페이지 폴더>/): index.html(지도), <id>.html(단위 페이지), style.css(review_page.css를 복사)
  project.json에 있는 단위 가운데 이번에 페이지를 만들지 않은 단위의 옛 <id>.html은 지운다(성공한 실행에서만).
  project.json에 없는 이름의 파일은 건드리지 않는다.
  페이지 폴더가 대상 저장소의 작업 트리 안이면 입력 오류다(실경로로 견준다).
검사:
  1 head의 추적 파일(git ls-tree -r)이 모두 정확히 한 단위에 속한다(P2)
  2 페이지를 만드는 단위의 글 파일마다 모든 줄이 덩어리에 정확히 한 번 실린다(P3)
     바이너리(NUL 있음)·빈 파일·서브모듈·심링크는 줄을 요구하지 않고 목록에 보인다
  3 만든 HTML에 표가 없다
종료 코드: 0 통과 · 1 검사 실패(까닭 — stdout) · 2 입력 오류·사용법(까닭 — stderr)
모든 검사를 통과한 뒤에만 쓴다. 페이지에 싣는 코드는 head의 내용이다(작업 트리가 아니다).
대상 저장소는 git 읽기 명령으로만 읽는다.
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_review_page as bp  # noqa: E402 — 이스케이프·덩어리 칸 검사·코드 그리기·쓰기를 그대로 쓴다

ID_RE = re.compile(r"^[a-z0-9_-]+$")
RESERVED_IDS = ("index", "project")


class InputError(Exception):
    """종료 2 — stderr."""


class CheckFail(Exception):
    """종료 1 — stdout."""


def show(p):
    # stdout 목록 한 줄에 한 경로 — 줄바꿈 같은 보이지 않는 글자가 든 경로는 따옴표 꼴로
    return p if p.isprintable() else repr(p)


# ---------------------------------------------------------------- 입력

def load_project(out):
    path = os.path.join(out, "data", "project.json")
    try:
        with open(path, encoding="utf-8") as fh:
            pj = json.load(fh)
    except FileNotFoundError:
        raise InputError("%s 가 없다" % path)
    except (ValueError, UnicodeDecodeError) as e:
        raise InputError("%s: JSON이 아니다 — %s" % (path, e))
    if not isinstance(pj, dict):
        raise InputError("project.json: 객체가 아니다")
    try:
        target = bp.need(pj, "target", dict, "project.json")
        bp.need_text(target, "label", "project.json target")
        if "summary" in pj and not isinstance(pj["summary"], str):
            raise bp.Fail("project.json: 'summary'는 글")
        head = pj.get("head", "HEAD")
        if not isinstance(head, str) or not head.strip():
            raise bp.Fail("project.json: 'head'는 커밋을 가리키는 글")
        units = bp.need(pj, "units", list, "project.json")
        if not units:
            raise bp.Fail("project.json: 'units'가 비었다")
        seen = set()
        for i, u in enumerate(units):
            w = "project.json units[%d]" % i
            uid = bp.need(u, "id", str, w)
            if not ID_RE.match(uid):
                raise bp.Fail("%s: id '%s'는 [a-z0-9_-]+ 꼴이 아니다" % (w, uid))
            if uid in RESERVED_IDS:
                raise bp.Fail("%s: id '%s'는 쓰지 않는다 — 지도 index.html · data/project.json과 겹친다" % (w, uid))
            if uid in seen:
                raise bp.Fail("%s: id '%s'가 두 번 나온다" % (w, uid))
            seen.add(uid)
            bp.need_text(u, "title", w)
            if u.get("kind") not in ("read", "skip"):
                raise bp.Fail("%s (%s): 'kind'는 \"read\" 또는 \"skip\"" % (w, uid))
            if u["kind"] == "skip":
                bp.need_text(u, "reason", "%s (%s) — 읽지 않는 단위" % (w, uid))
            elif "reason" in u and not isinstance(u["reason"], str):
                raise bp.Fail("%s (%s): 'reason'은 글" % (w, uid))
            bp.str_list(u, "files", "%s (%s)" % (w, uid))
    except bp.Fail as e:
        raise InputError(str(e))
    return pj, target, head, units


def git_in(repo, *args, ok_codes=(0,)):
    try:
        return bp.git_raw(repo, *args, ok_codes=ok_codes)
    except bp.Fail as e:
        raise InputError(str(e))


def tracked_files(repo, head):
    """[(경로, 모드)] — head의 추적 파일 전부(ls-tree -r 차례)."""
    rc, out = git_in(repo, "rev-parse", "--verify", "--quiet", head + "^{commit}", ok_codes=(0, 1))
    if rc != 0:
        raise InputError("project.json head: 커밋 '%s'를 찾지 못했다" % head)
    full = out.decode("ascii").strip()
    out = git_in(repo, "ls-tree", "-r", "-z", "--full-tree", full)[1]
    res = []
    for tok in out.split(b"\0"):
        if not tok:
            continue
        meta, _, p = tok.partition(b"\t")
        try:
            res.append((bp.decode(p, "경로"), meta.split()[0].decode("ascii")))
        except bp.Fail as e:
            raise InputError(str(e))
    return full, res


def pattern_re(pat):
    out = []
    i = 0
    while i < len(pat):
        if pat.startswith("**/", i):
            out.append("(?:.*/)?")
            i += 3
        elif pat.startswith("**", i):
            out.append(".*")
            i += 2
        elif pat[i] == "*":
            out.append("[^/]*")
            i += 1
        else:
            out.append(re.escape(pat[i]))
            i += 1
    return re.compile("".join(out) + r"\Z", re.S)


def assign(units, paths):
    """{경로: [단위 id]} — 패턴이 아무 파일에도 맞지 않으면 입력 오류."""
    owners = dict((p, []) for p in paths)
    for u in units:
        for pat in u["files"]:
            rx = pattern_re(pat)
            hit = [p for p in paths if rx.match(p)]
            if not hit:
                raise InputError("단위 %s: 패턴 '%s'에 맞는 파일이 없다" % (u["id"], pat))
            for p in hit:
                if u["id"] not in owners[p]:
                    owners[p].append(u["id"])
    return owners


def check_assignment(owners):
    lost = [p for p, us in owners.items() if not us]
    dup = [(p, us) for p, us in owners.items() if len(us) > 1]
    msg = []
    if lost:
        msg.append("배정 안 된 파일 %d개:" % len(lost))
        msg.extend("  " + show(p) for p in lost)
    if dup:
        msg.append("두 단위에 속한 파일 %d개:" % len(dup))
        msg.extend("  %s (%s)" % (show(p), ", ".join(us)) for p, us in dup)
    if msg:
        raise CheckFail("\n".join(msg))


# ---------------------------------------------------------------- 단위 페이지

def file_lines(repo, head, path, mode):
    """(갈래, 줄 Row 목록) — 갈래: text · binary · empty · submodule · symlink."""
    if mode == "160000":
        return "submodule", []
    if mode == "120000":
        return "symlink", []
    b = bp.blob_bytes(repo, head, path)
    if bp.is_binary(b):
        return "binary", []
    text = bp.decode(b, path)  # NUL 없이 UTF-8이 아니면 실패 — 바이너리로 돌리지 않는다
    if text == "":
        return "empty", []
    parts = text.split("\n")
    nl_end = parts[-1] == ""
    if nl_end:
        parts.pop()
    rows = [bp.Row(" ", None, i + 1, t) for i, t in enumerate(parts)]
    if not nl_end:
        rows[-1].nl = False
    return "text", rows


def spans(nums):
    nums = sorted(nums)
    out = []
    for n in nums:
        if out and n == out[-1][1] + 1:
            out[-1][1] = n
        else:
            out.append([n, n])
    return ", ".join(("%d" % a) if a == b else ("%d-%d" % (a, b)) for a, b in out)


NOTE = {"binary": "바이너리", "empty": "빈 파일", "submodule": "서브모듈", "symlink": "심링크"}


def build_unit(repo, head, u, files, data):
    """files = [(경로, 모드)]. 실패 까닭 목록과 페이지 재료를 돌려준다."""
    uid = u["id"]
    errs = []
    info = {}
    for p, mode in files:
        info[p] = file_lines(repo, head, p, mode)
    chunks = data.get("chunks") if isinstance(data, dict) else None
    if not isinstance(chunks, list):
        return ["%s.json: 'chunks' 목록이 없다" % uid], None
    seen = dict((p, {}) for p in info)  # 경로 → {줄: 몇 번}
    built = []
    for ci, c in enumerate(chunks):
        cw = "%s.json chunks[%d]" % (uid, ci)
        try:
            path = bp.need(c, "file", str, cw)
            if path not in info:
                raise bp.Fail("%s: %s 는 이 단위에 속한 파일이 아니다" % (cw, show(path)))
            kind, rows = info[path]
            lines = bp.need(c, "lines", list, cw)
            if len(lines) != 2 or not all(isinstance(x, int) and not isinstance(x, bool) for x in lines):
                raise bp.Fail("%s: lines는 [시작, 끝] 정수 두 개" % cw)
            a, b = lines
            if not (1 <= a <= b <= len(rows)):
                what = ("%s라 줄이 없다" % NOTE[kind]) if kind != "text" else "1-%d" % len(rows)
                raise bp.Fail("%s: %s 줄 범위 %d-%d 가 파일(%s) 밖이다" % (cw, show(path), a, b, what))
            bp.need_text(c, "title", cw)
            fold = c.get("fold", False)
            if not isinstance(fold, bool):
                raise bp.Fail("%s: fold는 true/false" % cw)
            what = bp.str_list(c, "what", cw)
            why = bp.str_list(c, "why", cw, required=not fold)
            review = bp.str_list(c, "review", cw, required=False)
            talk = bp.str_list(c, "talk", cw, required=False)
            if fold and review:
                raise bp.Fail("%s: 접은 덩어리에는 리뷰 의견을 달지 않는다" % cw)
        except bp.Fail as e:
            errs.append(str(e))
            continue
        for n in range(a, b + 1):
            seen[path][n] = seen[path].get(n, 0) + 1
        built.append((ci, c, fold, path, a, b, rows[a - 1:b], what, why, review, talk))
    for p, _ in files:
        kind, rows = info[p]
        if kind != "text":
            continue
        miss = [n for n in range(1, len(rows) + 1) if n not in seen[p]]
        over = [n for n, k in seen[p].items() if k > 1]
        if miss:
            errs.append("%s: %s 덩어리에 안 실린 줄 %d개: %s" % (uid, show(p), len(miss), spans(miss)))
        if over:
            errs.append("%s: %s 두 번 이상 실린 줄 %d개: %s" % (uid, show(p), len(over), spans(over)))
    return errs, (info, built)


def render_chunk(k, c, fold, path, a, b, sel, what, why, review, talk):
    head = '<span class="kno">%d</span> %s <span class="badge same">%d줄</span> <span class="loc">%s</span>' % (
        k, bp.fmt(c["title"]), b - a + 1, bp.esc("%s:%d-%d" % (path, a, b)))
    inner = [bp.render_code(sel), '<dl class="exp">', "<dt>무엇을 하나</dt><dd>%s</dd>" % bp.bullets(what)]
    if why or not fold:
        inner.append("<dt>왜 이렇게</dt><dd>%s</dd>" % bp.bullets(why))
    if not fold:
        inner.append('<dt>리뷰 의견</dt><dd>%s</dd>' % bp.bullets(review, empty="없음", cls="review"))
        inner.append('<dt>대화 기록</dt><dd>%s</dd>' % bp.bullets(talk, empty="아직 없음", cls="talk"))
    inner.append("</dl>")
    if fold:
        return '<details class="chunk fold" id="k%d"><summary>%s</summary>%s</details>' % (k, head, "".join(inner))
    return '<section class="chunk" id="k%d"><h4>%s</h4>%s</section>' % (k, head, "".join(inner))


def unit_page(target, full, u, files, made):
    info, built = made
    nav = '<nav class="pn"><a href="index.html">지도</a></nav>'
    b = [nav, '<p class="kicker">%s · 단위 <code>%s</code> · <code>%s</code></p>'
         % (bp.esc(target["label"]), bp.esc(u["id"]), bp.esc(full))]
    b.append("<h1>%s</h1>" % bp.esc(u["title"]))
    if u.get("reason"):
        b.append('<p class="muted">%s</p>' % bp.fmt(u["reason"]))
    n_lines = sum(len(info[p][1]) for p, _ in files)
    b.append('<p class="cov ok">빠짐없음 검사: 파일 %d개 · %d줄이 모두 덩어리에 한 번씩 실림 — 통과</p>' % (len(files), n_lines))
    lis = []
    for p, _ in files:
        kind, rows = info[p]
        lis.append("<li><code>%s</code> <span class=\"muted\">%s</span></li>"
                   % (bp.esc(p), ("%d줄" % len(rows)) if kind == "text" else NOTE[kind]))
    b.append('<h2>이 단위의 파일</h2><ul>%s</ul>' % "".join(lis))
    b.append('<h2>읽는 차례</h2>')
    opens = []
    for k, (ci, c, fold, path, a, s, sel, what, why, review, talk) in enumerate(built, 1):
        b.append(render_chunk(k, c, fold, path, a, s, sel, what, why, review, talk))
        opens.extend('<li><a href="#k%d">%s</a> — %s</li>' % (k, bp.esc("%s:%d-%d" % (path, a, s)), bp.fmt(r))
                     for r in review)
    b.append('<h2>남은 의견 모음</h2>%s' % (("<ul>%s</ul>" % "".join(opens)) if opens else '<p class="none">없음</p>'))
    b.append(nav)
    return bp.page("%s — %s" % (target["label"], u["title"]), "".join(b))


def index_page(pj, target, full, units, unit_files, pages):
    b = ['<p class="kicker">프로젝트 전체 리뷰 — 지도</p>', "<h1>%s</h1>" % bp.esc(target["label"])]
    b.append('<p class="muted">읽는 커밋 <code>%s</code> (%s)</p>' % (bp.esc(full), bp.esc(pj.get("head", "HEAD"))))
    if pj.get("summary"):
        b.append("<p>%s</p>" % bp.fmt(pj["summary"]))
    b.append('<h2>단위 — 읽는 차례</h2><ol class="commits">')
    for u in units:
        files = unit_files[u["id"]]
        name = "%s.html" % u["id"]
        title = bp.esc(u["title"])
        if name in pages:
            title = '<a href="%s">%s</a>' % (name, title)
        state = "읽을 단위" if u["kind"] == "read" else "읽지 않음"
        if u["kind"] == "read" and name not in pages:
            state += " · 아직 읽지 않음(페이지 없음)"
        row = ['<li><code>%s</code> %s<br><span class="muted">%s · 파일 %d개</span>'
               % (bp.esc(u["id"]), title, state, len(files))]
        if u.get("reason"):
            row.append('<br><span class="muted">까닭: %s</span>' % bp.fmt(u["reason"]))
        row.append('<details><summary>파일 목록</summary><ul>%s</ul></details></li>'
                   % "".join("<li><code>%s</code></li>" % bp.esc(p) for p, _ in files))
        b.append("".join(row))
    b.append("</ol>")
    return bp.page("%s — 프로젝트 리뷰 지도" % target["label"], "".join(b))


# ---------------------------------------------------------------- 실행

def inside(path, top):
    """path가 top이거나 그 아래인가 — 글자 비교는 대소문자를 가리지 않는 파일 시스템에서 새므로, path의 실경로와
    그 상위를 차례로 올라가며 samefile로 견준다(아직 없는 폴더는 건너뛴다)."""
    p = os.path.realpath(path)
    while True:
        if os.path.exists(p) and os.path.samefile(p, top):
            return True
        up = os.path.dirname(p)
        if up == p:
            return False
        p = up


def run(repo_arg, out):
    pj, target, head, units = load_project(out)
    rc, top = git_in(repo_arg, "rev-parse", "--show-toplevel", ok_codes=(0, 128)) if os.path.isdir(repo_arg) else (1, b"")
    if rc != 0:
        raise InputError("%s: git 저장소가 아니다" % repo_arg)
    repo = top.decode("utf-8").rstrip("\n")
    if inside(out, repo):
        raise InputError("%s: 페이지 폴더가 대상 저장소(%s) 안이다 — 저장소 밖에 둔다" % (out, repo))
    full, tracked = tracked_files(repo, head)
    modes = dict(tracked)
    paths = [p for p, _ in tracked]
    owners = assign(units, paths)
    check_assignment(owners)

    unit_files = dict((u["id"], []) for u in units)
    for p in paths:
        unit_files[owners[p][0]].append((p, modes[p]))

    errs = []
    pages = {}
    for u in units:
        dpath = os.path.join(out, "data", "%s.json" % u["id"])
        if u["kind"] != "read" or not os.path.isfile(dpath):
            continue
        try:
            with open(dpath, encoding="utf-8") as fh:
                data = json.load(fh)
        except (ValueError, UnicodeDecodeError) as e:
            errs.append("%s.json: JSON이 아니다 — %s" % (u["id"], e))
            continue
        try:
            e, made = build_unit(repo, full, u, unit_files[u["id"]], data)
        except bp.Fail as ex:
            e, made = [str(ex)], None
        errs.extend(e)
        if not e:
            pages["%s.html" % u["id"]] = unit_page(target, full, u, unit_files[u["id"]], made)
    if errs:
        raise CheckFail("\n".join(errs))
    unit_pages = len(pages)
    pages["index.html"] = index_page(pj, target, full, units, unit_files, pages)
    for name, text in pages.items():
        if "<table" in text.lower():
            raise CheckFail("%s: 표(<table)가 들어 있다" % name)
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "review_page.css"), encoding="utf-8") as fh:
        pages["style.css"] = fh.read()
    bp.write_pages(out, pages, drop_stale=False)
    for u in units:  # 데이터를 지웠거나 skip으로 바꾼 단위의 옛 페이지가 "통과"로 남지 않게
        stale = os.path.join(out, "%s.html" % u["id"])
        if "%s.html" % u["id"] not in pages and (os.path.isfile(stale) or os.path.islink(stale)):
            os.remove(stale)

    n_read = sum(len(unit_files[u["id"]]) for u in units if u["kind"] == "read")
    print("파일 %d · 단위 %d · 읽음 %d · 읽지 않음 %d · 페이지 %d"
          % (len(paths), len(units), n_read, len(paths) - n_read, unit_pages))
    return 0


def main():
    if len(sys.argv) != 3 or sys.argv[1] == "":
        print(__doc__, file=sys.stderr)
        return 2
    try:
        return run(sys.argv[1], sys.argv[2])
    except InputError as e:
        print("입력 오류: %s" % e, file=sys.stderr)
        return 2
    except CheckFail as e:
        print(e)  # 첫 줄이 '배정 안 된 파일 N개:' 같은 까닭 그대로 시작하게 머리를 붙이지 않는다
        return 1
    except bp.Fail as e:
        print("실패: %s" % e, file=sys.stderr)
    except Exception as e:  # 예상 밖 예외도 traceback 대신 실패로
        print("실패: %s: %s" % (type(e).__name__, e), file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
