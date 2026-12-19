#!/usr/bin/env python3
"""함께 읽는 리뷰 페이지를 만든다 — 커밋 한 장 → 파일 → 코드 덩어리. 표준 라이브러리만 쓴다(python 3.9 이상).

python3 build_review_page.py <대상 저장소> <페이지 폴더>

입력 (<페이지 폴더>/data/):
  review.json  읽는 대상(target)·범위(base·head)·커밋 목록·합침 커밋·기록 커밋·요약·읽는 순서
  c<N>.json    N번째로 읽는 커밋(합침·기록 커밋 뺌)의 설명(파일 → 덩어리)
출력 (<페이지 폴더>/):
  index.html, c<N>.html, style.css(이 폴더의 review_page.css를 복사). 이번에 만들지 않은 옛 c<N>.html은 지운다.
  모든 검사를 통과한 뒤에만 쓴다 — 실패면 하나도 쓰지 않는다. 모두 임시 이름으로 쓴 뒤 차례로 바꾼다.
종료 코드: 0 통과 · 1 검사 실패(까닭과 안 실린 줄 — stderr) · 2 사용법
확인용: ONLY=1,2 를 앞에 붙이면 범위·합침·기록 커밋 검사는 그대로 모두 돌리고,
        줄 검사와 페이지 생성만 그 장으로 좁힌다(목차 없음). 결과는 <페이지 폴더>/check/ 에 쓰고
        (c<N>.html·style.css, 장마다 "확인용" 띠) 페이지 폴더 바로 아래는 건드리지 않는다.
        사용자와 읽는 페이지는 ONLY 없이 만든다.

대상 저장소의 내용과 객체 목록은 바꾸지 않는다 — git 읽기 명령만 쓰고, 객체를 만드는 merge-tree는 임시 bare
저장소에서 돌린다(이미 있는 객체 파일의 시각은 git이 읽으면서 갱신할 수 있다).
git 출력은 bytes로 받아 UTF-8 strict로 풀고 줄은 \\n으로만 가른다. git 속성·설정이 글 파일을 바이너리로
만들지 않게 diff에 --text를 붙이고, 바이너리는 도구가 내용으로 정한다(옛·새 내용에 NUL 바이트가 있으면
바이너리 — binary_note가 있어야 한다). 바이너리로 처리한 파일은 줄로 보이지 않으므로 stdout의 '바이너리' 줄과
목차의 빠짐없음 검사 자리에 c<N>·경로로 드러낸다. NUL이 없는데 UTF-8로 풀리지 않는 파일은 binary_note가 있어도 실패.
페이지에 싣는 모든 글(코드 줄·경로·커밋 제목과 본문·데이터의 설명)의 보이지 않는 글자(유니코드 갈래
Cc·Cf·Zl·Zp — 탭·LF 뺌)는 U+XXXX 표지로, CR은 ␍ 표지로 싣는다. 빠짐없음 셈·원문 대조는 원문으로 한다.
검사:
  1 범위의 커밋이 빠짐없다(첫 부모 사슬 = commits, base..head 전체 집합 = 첫 부모 사슬 집합, 빈 범위는 실패)
  2 커밋마다 더하거나 지운 줄이 모두 덩어리에 실렸고, diff로 다시 짠 파일이 git 원문과 같다
  3 합침 커밋이 스스로 만든 줄이 없다 — 부모가 정확히 둘이고, git merge-tree --write-tree <부모1> <부모2>가
    충돌 없이 끝나며 그 트리가 합침 커밋의 트리와 같다(git 2.38 이상 — 모르면 실패). 다시 합치기는 설정·속성이
    없는 임시 저장소에서 해, 대상 저장소·사용자의 속성과 merge 설정(드라이버 등)에 좌우되지 않는다
  4 기록 커밋은 정해진 작업 기록 파일(작업 폴더의 log·decisions·requirement-spec, NEXT, measurement-log,
    작업 폴더의 review/ 아래 함께 읽은 페이지)만 바꿨고, 그 파일은 보통 파일(모드 100644·100755)이다
  5 덩어리 데이터(겹침·차례·starts·크기·접기·import)
  6 만든 HTML에 표가 없다
"""
import html
import json
import os
import re
import subprocess
import sys
import tempfile
import unicodedata

MAX_ROWS = 45  # 안전 상한 — 끊는 기준은 뜻이고, 이 수를 넘으면 실패시켜 다시 끊게 한다
SHA_RE = re.compile(r"^[0-9a-f]{7,64}$")
RECORD_NAMES = ("log.md", "decisions.md", "requirement-spec.md")
REGULAR_MODES = ("100644", "100755")
# 속성(-diff·binary)·큰 파일 기준이 글 파일을 바이너리로 만들지 않게 — 바이너리는 도구가 내용으로 정한다.
GIT_OPTS = ("-c", "diff.suppressBlankEmpty=false", "-c", "core.attributesFile=/dev/null",
            "-c", "core.bigFileThreshold=1024g")
DIFF_OPTS = ("--no-ext-diff", "--no-textconv", "--no-color", "--text")


class Fail(Exception):
    pass


# ---------------------------------------------------------------- git (읽기만)

def _git_env():
    # 호출한 쪽의 GIT_DIR 같은 값이 다른 저장소를 읽게 하지 않는다.
    env = dict((k, v) for k, v in os.environ.items() if not k.startswith("GIT_"))
    env["GIT_LITERAL_PATHSPECS"] = "1"  # 경로의 * ? [ : 를 패턴으로 읽지 않는다
    env["GIT_NO_REPLACE_OBJECTS"] = "1"
    return env


def git_raw(repo, *args, ok_codes=(0,), env_extra=None):
    cmd = ["git", "-C", repo, *GIT_OPTS, *args]
    env = _git_env()
    env.update(env_extra or {})
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env)
    if r.returncode not in ok_codes:
        raise Fail("git %s 실패: %s" % (" ".join(args), r.stderr.decode("utf-8", "replace").strip()))
    return r.returncode, r.stdout


def decode(b, what):
    try:
        return b.decode("utf-8")  # strict
    except UnicodeDecodeError:
        raise Fail("%s: UTF-8 이 아닌 내용 — 따로 보여 준다" % what)


def git(repo, *args):
    return decode(git_raw(repo, *args)[1], "git " + " ".join(args))


def resolve(repo, sha, where):
    if not isinstance(sha, str) or not SHA_RE.match(sha):
        raise Fail("%s: '%s'는 커밋 SHA(16진 7~64자)가 아니다" % (where, sha))
    rc, out = git_raw(repo, "rev-parse", "--verify", "--quiet", sha + "^{commit}", ok_codes=(0, 1))
    if rc != 0:
        raise Fail("%s: 커밋 %s 를 찾지 못했다" % (where, sha))
    return decode(out, where).strip()


def parents(repo, full):
    return git(repo, "log", "-1", "--no-show-signature", "--format=%P", full).split()


def blob_bytes(repo, sha, path):
    return git_raw(repo, "show", "--no-ext-diff", "--no-textconv", "%s:%s" % (sha, path))[1]


def is_binary(*blobs):
    """NUL 바이트가 든 내용이 하나라도 있으면 바이너리. NUL이 없으면 글 파일이고, UTF-8로 풀리지 않으면
    바이너리로 돌리지 않고 실패시킨다(build_commit)."""
    return any(b"\0" in b for b in blobs)


def changed_files(repo, parent, full):
    """[(상태 글자, 옛 경로, 새 경로, 옛 모드, 새 모드)] — -z라 경로의 공백·탭에도 갈라지지 않는다."""
    out = git_raw(repo, "diff", *DIFF_OPTS, "--raw", "-z", "-M", parent, full)[1]
    toks = out.split(b"\0")
    if toks and toks[-1] == b"":
        toks.pop()
    res = []
    i = 0
    while i < len(toks):
        meta = decode(toks[i], "git diff --raw")
        if not meta.startswith(":"):
            raise Fail("git diff --raw 출력을 읽지 못했다: %r" % meta)
        f = meta[1:].split()
        if len(f) != 5:
            raise Fail("git diff --raw 출력을 읽지 못했다: %r" % meta)
        old_mode, new_mode, st = f[0], f[1], f[4]
        letter = st[0]
        n_paths = 2 if letter in "RC" else 1
        paths = [decode(p, "경로") for p in toks[i + 1:i + 1 + n_paths]]
        if len(paths) != n_paths:
            raise Fail("git diff --raw 출력이 중간에 끊겼다")
        old_path, new_path = (paths[0], paths[1]) if n_paths == 2 else (paths[0], paths[0])
        res.append((letter, old_path, new_path, old_mode, new_mode))
        i += 1 + n_paths
    return res


def numstat(repo, x, y):
    """{새 경로: (추가, 삭제) 또는 None} — None = git이 바이너리로 보고 줄 수를 내지 않음(numstat은 --text를
    따르지 않는다, git 2.54 실측). 바이너리 판정은 is_binary가 하고, 글 파일이면 줄 수를 diff 줄에서 센다."""
    out = git_raw(repo, "diff", *DIFF_OPTS, "--numstat", "-z", "-M", x, y)[1]
    toks = out.split(b"\0")
    if toks and toks[-1] == b"":
        toks.pop()
    res = {}
    i = 0
    while i < len(toks):
        head = decode(toks[i], "git diff --numstat")
        parts = head.split("\t", 2)
        if len(parts) != 3:
            raise Fail("git diff --numstat 출력을 읽지 못했다: %r" % head)
        a, d, p = parts
        if p == "":  # 이름 바꿈: a\td\t\0옛\0새\0
            if i + 2 >= len(toks):
                raise Fail("git diff --numstat 출력이 중간에 끊겼다")
            p = decode(toks[i + 2], "경로")
            i += 3
        else:
            i += 1
        if a == "-" and d == "-":
            res[p] = None
        elif a.isdigit() and d.isdigit():
            res[p] = (int(a), int(d))
        else:
            raise Fail("git diff --numstat 출력을 읽지 못했다: %r" % head)
    return res


class Row(object):
    __slots__ = ("tag", "old", "new", "text", "nl")

    def __init__(self, tag, old, new, text):
        self.tag, self.old, self.new, self.text, self.nl = tag, old, new, text, True


def full_diff_rows(repo, parent, full, old_path, new_path, fw):
    """파일 전체를 문맥으로 한 diff를 줄 목록으로. 덩어리(@@)가 없으면 None."""
    paths = [new_path] if old_path == new_path else [old_path, new_path]
    out = git(repo, "diff", *DIFF_OPTS, "-M", "-U1000000", parent, full, "--", *paths)
    lines = out.split("\n")  # \n으로만 가른다 — CR은 줄 글자의 일부로 남는다
    if lines and lines[-1] == "":
        lines.pop()
    rows = []
    headers = 0
    hunks = 0
    old_no = new_no = 0
    for line in lines:
        if line.startswith("@@"):
            m = re.match(r"@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@", line)
            if not m:
                raise Fail("%s: diff 덩어리 머리를 읽지 못했다: %r" % (fw, line))
            hunks += 1
            if hunks > 1:
                # 단순화: 덩어리가 하나(파일 전체 문맥)인 diff만 받는다, 100만 줄이 넘는 파일이 대상이 되면 여러 덩어리를 잇는다.
                raise Fail("%s: diff 덩어리가 둘 이상이다(100만 줄 넘는 파일) — 따로 보여 준다" % fw)
            # 빈 쪽은 "-0,0"·"+0,0"으로 나온다 — 그때 줄 번호는 0부터.
            old_no, new_no = max(int(m.group(1)) - 1, 0), max(int(m.group(2)) - 1, 0)
            continue
        if hunks == 0:
            if line.startswith("diff --git "):
                headers += 1
            continue
        tag, text = line[:1], line[1:]
        if tag == "\\":
            if not rows or not rows[-1].nl:
                raise Fail("%s: '\\ No newline' 표지가 놓인 자리가 이상하다" % fw)
            rows[-1].nl = False
        elif tag == "+":
            new_no += 1
            rows.append(Row("+", None, new_no, text))
        elif tag == "-":
            old_no += 1
            rows.append(Row("-", old_no, None, text))
        elif tag == " ":
            old_no += 1
            new_no += 1
            rows.append(Row(" ", old_no, new_no, text))
        else:
            raise Fail("%s: diff에 읽지 못하는 줄이 있다: %r" % (fw, line))
    if headers != 1:
        raise Fail("%s: 파일 하나의 diff가 아니다(diff 머리 %d개)" % (fw, headers))
    return rows if hunks else None


def rebuild(rows, side_tag_skip):
    return "".join(r.text + ("\n" if r.nl else "") for r in rows if r.tag != side_tag_skip)


# ---------------------------------------------------------------- 글 꾸미기

# 보이지 않거나 글 방향을 바꾸는 글자 — 유니코드 갈래 Cc(제어)·Cf(서식: bidi·영폭 등)·Zl·Zp(줄·문단 가름).
INVISIBLE_CATS = ("Cc", "Cf", "Zl", "Zp")
NOT_PLAIN_RE = re.compile("[^\t\n\x20-\x7e]")  # 탭·LF·보이는 ASCII 밖의 글자만 갈래를 본다


def esc(s, plain=False):
    """페이지에 싣는 모든 글(코드 줄·경로·커밋 제목과 본문·데이터의 설명)을 이스케이프하고, 보이지 않는 글자를
    U+XXXX 표지로 바꾼다 — 탭은 그대로, LF는 줄 가름. CR은 HTML이 줄바꿈으로 바꿔 읽으므로 ␍ 표지로 싣는다.
    원문 대조·빠짐없음 셈은 바꾸기 전 원문으로 한다. plain = <title>처럼 마크업을 못 쓰는 자리(표지를 글로만)."""
    def mark(m):
        ch = m.group(0)
        if ch == "\r":
            return "␍" if plain else '<span class="cr">␍</span>'
        if unicodedata.category(ch) in INVISIBLE_CATS:
            return ("U+%04X" if plain else '<span class="ctl">U+%04X</span>') % ord(ch)
        return ch
    return NOT_PLAIN_RE.sub(mark, html.escape(s, quote=True))


def fmt(s):
    """짧은 표기: `코드`, **굵게**. 나머지는 이스케이프."""
    out = []
    for p in re.split(r"(`[^`]+`)", s):
        if p.startswith("`") and p.endswith("`") and len(p) > 1:
            out.append("<code>%s</code>" % esc(p[1:-1]))
        else:
            out.append(re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", esc(p)))
    return "".join(out)


def bullets(items, empty=None, cls=""):
    if not items:
        return '<p class="none">%s</p>' % esc(empty) if empty else ""
    return '<ul class="%s">%s</ul>' % (cls, "".join("<li>%s</li>" % fmt(i) for i in items))


# ---------------------------------------------------------------- 데이터 검사

def need(d, key, typ, where):
    if not isinstance(d, dict) or key not in d or not isinstance(d[key], typ):
        raise Fail("%s: '%s' 칸이 없거나 꼴이 틀렸다" % (where, key))
    return d[key]


def need_text(d, key, where):
    v = need(d, key, str, where)
    if not v.strip():
        raise Fail("%s: '%s' 칸이 비었다" % (where, key))
    return v


def str_list(d, key, where, required=True):
    if key not in d:
        if required:
            raise Fail("%s: '%s' 칸이 없다" % (where, key))
        return []
    v = d[key]
    if not isinstance(v, list) or not all(isinstance(x, str) and x.strip() for x in v):
        raise Fail("%s: '%s'는 빈칸 없는 글 목록이어야 한다" % (where, key))
    if required and not v:
        raise Fail("%s: '%s'가 비었다" % (where, key))
    return v


def forbid(d, keys, where, why):
    for k in keys:
        if k in d:
            raise Fail("%s: %s에는 '%s' 칸을 두지 않는다" % (where, why, k))


# ---------------------------------------------------------------- 검사 1 · 3 · 4 (범위 전체 — ONLY여도 늘 돈다)

def check_range(repo, rv):
    base = resolve(repo, need(rv, "base", str, "review.json"), "review.json base")
    head = resolve(repo, need(rv, "head", str, "review.json"), "review.json head")
    rc, _ = git_raw(repo, "merge-base", "--is-ancestor", base, head, ok_codes=(0, 1))
    if rc != 0:
        raise Fail("범위: base %s 가 head %s 의 조상이 아니다" % (base, head))
    chain = git(repo, "rev-list", "--first-parent", "--reverse", "%s..%s" % (base, head)).split()
    if not chain:
        raise Fail("범위: 읽을 커밋 없음(base = head) — 코드 변경이 없는 task는 페이지 없이 읽는다")
    data_commits = need(rv, "commits", list, "review.json")
    commits = [resolve(repo, s, "review.json commits[%d]" % i) for i, s in enumerate(data_commits)]
    if commits != chain:
        lost = [c for c in chain if c not in commits]
        extra = [c for c in commits if c not in chain]
        msg = "범위: commits가 base..head의 첫 부모 사슬(오래된 것부터)과 다르다"
        if lost:
            msg += "\n  빠진 커밋: " + " ".join(lost)
        if extra:
            msg += "\n  남는 커밋: " + " ".join(extra)
        if not lost and not extra:
            msg += "\n  차례가 다르다 — 사슬: " + " ".join(chain)
        raise Fail(msg)
    every = set(git(repo, "rev-list", "%s..%s" % (base, head)).split())
    outside = sorted(every - set(chain))
    if outside:
        raise Fail("범위: 합침이 범위 밖에서 읽지 않은 커밋을 끌어온다: %s" % " ".join(outside))
    return base, head, chain


def check_merges(repo, rv, chain):
    merges = need(rv, "merges", dict, "review.json")
    given = {}
    for k, v in merges.items():
        full = resolve(repo, k, "review.json merges")
        if not isinstance(v, str) or not v.strip():
            raise Fail("review.json merges[%s]: 한 줄 설명이 없다" % k)
        given[full] = v
    actual = set(c for c in chain if len(parents(repo, c)) > 1)
    for c in sorted(actual - set(given)):
        raise Fail("합침: 커밋 %s 는 합침인데 merges에 없다" % c)
    for c in sorted(set(given) - actual):
        raise Fail("합침: merges의 %s 는 범위 안의 합침 커밋이 아니다" % c)
    for c in chain:
        if c in actual:
            check_merge_tree(repo, c)
    return given


def check_merge_tree(repo, c):
    """두 부모를 git이 다시 합친 트리가 합침 커밋의 트리와 같아야 한다 — -s ours · 한쪽으로 푼 충돌처럼
    --cc 출력이 비어도 한쪽 변경을 버린 합침을 잡는다."""
    ps = parents(repo, c)
    if len(ps) != 2:
        raise Fail("합침: 커밋 %s 의 부모가 %d개다 — 부모가 둘인 합침만 다룬다, 따로 보여 준다" % (c, len(ps)))
    tree = git(repo, "rev-parse", c + "^{tree}").strip()
    objects = git(repo, "rev-parse", "--path-format=absolute", "--git-path", "objects").rstrip("\n")
    object_format = git(repo, "rev-parse", "--show-object-format").strip()
    # 합침 판정이 대상 저장소·사용자의 속성(.gitattributes · info/attributes · 전역 · 시스템)과 merge 설정
    # (merge.<이름>.driver · merge.default · merge.renames 등)에 좌우되지 않고 드라이버 명령도 돌지 않게,
    # 설정·속성·템플릿이 없는 임시 bare 저장소에서 합친다. 대상 저장소의 객체는 alternates로 빌려 읽고,
    # merge-tree가 만드는 객체는 임시 저장소에 쓴다 — 대상 저장소의 내용과 객체 목록을 바꾸지 않는다(이미 있는
    # 객체 파일의 시각은 git이 갱신할 수 있다).
    clean = {"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1", "GIT_ATTR_NOSYSTEM": "1"}
    with tempfile.TemporaryDirectory(prefix="review-page-") as tmp:
        gitdir = os.path.join(tmp, "merge.git")
        try:
            git_raw(tmp, "init", "-q", "--bare", "--template=", "--object-format=" + object_format, gitdir,
                    env_extra=clean)
        except Fail as e:
            raise Fail("합침: 커밋 %s 를 검사하지 못했다 — 임시 저장소를 만들지 못했다: %s" % (c, e))
        info = os.path.join(gitdir, "objects", "info")
        os.makedirs(info, exist_ok=True)
        # 따옴표 꼴로 적어 경로의 : · 줄바꿈 · 따옴표를 git이 한 항목으로 읽게 한다.
        quoted = b"".join(b"\\" + bytes([x]) if x in b'"\\' else b"\\%03o" % x if x < 0x20 or x == 0x7f
                          else bytes([x]) for x in objects.encode("utf-8"))
        with open(os.path.join(info, "alternates"), "wb") as fh:
            fh.write(b'"' + quoted + b'"\n')
        env = _git_env()
        env.update(clean, GIT_DIR=gitdir)
        r = subprocess.run(["git", *GIT_OPTS, "merge-tree", "--write-tree", ps[0], ps[1]], cwd=tmp, env=env,
                           stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    rc, out = r.returncode, r.stdout
    first = out.split(b"\n")[0].decode("ascii", "replace").strip()
    # rc 1은 충돌일 때도 다른 오류일 때도 나온다 — 충돌이면 stdout 첫 줄이 합친 트리의 OID다.
    if rc == 1 and re.match("^[0-9a-f]{%d}$" % len(tree), first):
        raise Fail("합침: 커밋 %s 의 두 부모는 충돌 없이 합쳐지지 않는다 — 충돌을 손으로 푼 합침이라"
                   " 스스로 만든 줄이 있을 수 있다, 따로 보여 준다" % c)
    if rc != 0:
        raise Fail("합침: 커밋 %s 를 검사하지 못했다 — git merge-tree --write-tree 가 실패했다(rc %d, git 2.38 이상이"
                   " 있어야 한다): %s" % (c, rc, r.stderr.decode("utf-8", "replace").strip()))
    merged = decode(out, "git merge-tree").split("\n")[0].strip()
    if merged != tree:
        raise Fail("합침: 커밋 %s 의 트리가 두 부모를 git이 다시 합친 트리와 다르다 — 합침이 스스로 바꾼 줄이 있다"
                   "(-s ours · 한쪽으로 푼 충돌 · 손으로 고친 줄 등), 따로 보여 준다" % c)


def records_prefix(repo):
    top = git(repo, "rev-parse", "--show-toplevel").rstrip("\n")
    # gate-guard의 docs-root 판정과 같은 규칙 — 대소문자를 접지 않는다.
    return "" if os.path.basename(top) == "docs" else "docs/"


def is_record_path(path, prefix):
    if not path.startswith(prefix):
        return False
    rest = path[len(prefix):]
    if rest in ("plans/NEXT.md", "measurement-log.md"):
        return True
    parts = rest.split("/")
    if len(parts) < 4 or parts[0] != "plans" or {"", ".", ".."} & set(parts):
        return False
    # 작업 폴더의 기록 파일, 또는 작업 폴더의 review/ 아래(깊이 무관) 함께 읽은 페이지
    return (len(parts) == 4 and parts[3] in RECORD_NAMES) or (len(parts) >= 5 and parts[3] == "review")


def check_records(repo, rv, chain, merges):
    data = need(rv, "records_only", list, "review.json")
    prefix = records_prefix(repo)
    res = {}
    for i, s in enumerate(data):
        full = resolve(repo, s, "review.json records_only[%d]" % i)
        if full not in chain:
            raise Fail("기록 커밋: %s 는 범위의 커밋이 아니다" % full)
        if full in merges:
            raise Fail("기록 커밋: %s 는 합침 커밋이다" % full)
        if full in res:
            raise Fail("기록 커밋: %s 가 두 번 적혔다" % full)
        ps = parents(repo, full)
        if len(ps) != 1:
            raise Fail("기록 커밋: %s 의 부모가 하나가 아니다" % full)
        files = changed_files(repo, ps[0], full)
        if not files:
            raise Fail("기록 커밋: %s 가 바꾼 파일이 없다" % full)
        bad = []
        for _, old, new, old_mode, new_mode in files:
            for p in sorted(set([old, new])):
                if not is_record_path(p, prefix):
                    bad.append(p)
            for m in (old_mode, new_mode):
                if m != "000000" and m not in REGULAR_MODES:  # 000000 = 새로 만들거나 지운 쪽
                    raise Fail("기록 커밋: %s 의 %s 는 보통 파일이 아니다(모드 %s — 서브모듈·심링크 등)" % (full, new, m))
        if bad:
            raise Fail("기록 커밋: %s 가 작업 기록 밖의 파일을 바꿨다: %s" % (full, ", ".join(bad)))
        res[full] = files
    return res


# ---------------------------------------------------------------- 검사 2 · 5 (한 커밋)

def file_kind(letter, old_mode, new_mode, fw):
    if letter not in "AMDR":
        names = {"T": "종류 바뀜(파일↔심링크)", "C": "복사"}
        raise Fail("%s: 다루지 않는 꼴(%s) — 따로 보여 준다" % (fw, names.get(letter, letter)))
    for m in (old_mode, new_mode):
        if m == "160000":
            raise Fail("%s: 다루지 않는 꼴(서브모듈) — 따로 보여 준다" % fw)
        if m == "120000":
            raise Fail("%s: 다루지 않는 꼴(심링크) — 따로 보여 준다" % fw)


def build_commit(repo, n, full, data):
    where = "c%d.json" % n
    if resolve(repo, need(data, "sha", str, where), where + " sha") != full:
        raise Fail("%s: sha(%s)가 읽는 차례 %d의 커밋 %s 와 다르다" % (where, data.get("sha"), n, full))
    ps = parents(repo, full)
    if len(ps) != 1:
        raise Fail("%s: 커밋 %s 의 부모가 하나가 아니다" % (where, full))
    parent = ps[0]
    subject = git(repo, "log", "-1", "--no-show-signature", "--no-color", "--format=%s", full).strip()
    body = git(repo, "log", "-1", "--no-show-signature", "--no-color", "--format=%b", full).strip()
    diff_files = changed_files(repo, parent, full)
    stats = numstat(repo, parent, full)
    by_new = {}
    for entry in diff_files:
        by_new[entry[2]] = entry
    if sorted(by_new) != sorted(stats):
        raise Fail("%s: git diff --raw 와 --numstat 의 파일 목록이 다르다" % where)
    files = need(data, "files", list, where)
    data_paths = [f.get("path") if isinstance(f, dict) else None for f in files]
    if len(set(data_paths)) != len(data_paths) or sorted(by_new) != sorted(p for p in data_paths if isinstance(p, str)) \
            or not all(isinstance(p, str) for p in data_paths):
        raise Fail("%s: 설명한 파일 %s 가 커밋의 파일 %s 와 다르다" % (where, data_paths, sorted(by_new)))
    need_text(data, "gist", where)

    total_add = total_del = shown_add = shown_del = 0
    missing = []
    file_html = []
    file_list = []
    open_reviews = []
    chunk_count = review_count = 0

    for fi, f in enumerate(files):
        path = f["path"]
        fw = "%s files[%d] %s" % (where, fi, path)
        letter, old_path, _, old_mode, new_mode = by_new[path]
        file_kind(letter, old_mode, new_mode, fw)
        st = stats[path]
        old_b = b"" if letter == "A" else blob_bytes(repo, parent, old_path)
        new_b = b"" if letter == "D" else blob_bytes(repo, full, path)
        binary = is_binary(old_b, new_b)
        if not binary:  # NUL 없는 글 파일 — UTF-8로 풀리지 않으면 binary_note가 있어도 실패(바이너리로 돌리지 않는다)
            old_text = decode(old_b, "%s (옛 내용)" % fw)
            new_text = decode(new_b, "%s (새 내용)" % fw)
        info = {"letter": letter, "old_path": old_path, "old_mode": old_mode, "new_mode": new_mode,
                "binary": binary, "stat": st, "empty": False, "no_lines": False}
        # 상태별 칸
        if letter == "A":
            need(f, "why_new", list, fw)
            forbid(f, ("why_change", "why_delete", "old_path"), fw, "새 파일")
        elif letter == "M":
            need(f, "why_change", list, fw)
            forbid(f, ("why_new", "why_delete", "old_path"), fw, "고친 파일")
        elif letter == "D":
            need(f, "why_delete", list, fw)
            forbid(f, ("why_new", "why_change", "old_path"), fw, "지운 파일")
        else:
            if f.get("old_path") != old_path:
                raise Fail("%s: old_path(%s)가 git이 낸 옛 경로(%s)와 다르다" % (fw, f.get("old_path"), old_path))
            need(f, "why_change", list, fw)
            forbid(f, ("why_new", "why_delete"), fw, "이름 바꾼 파일")
        chunks = f.get("chunks", [])
        if not isinstance(chunks, list):
            raise Fail("%s: chunks는 목록" % fw)
        chunk_html = []
        if binary:
            if not isinstance(f.get("binary_note"), list):
                raise Fail("%s: 바이너리 파일(옛·새 내용에 NUL 바이트가 있음) — 'binary_note' 칸이 있어야 한다" % fw)
            if chunks:
                raise Fail("%s: 바이너리 파일에는 덩어리를 두지 않는다" % fw)
            file_html.append(render_file(fi, f, fw, info, chunk_html))
            file_list.append((path, info))
            continue
        forbid(f, ("binary_note",), fw, "바이너리가 아닌 파일")

        rows = full_diff_rows(repo, parent, full, old_path, path, fw)
        if rows is None:
            # 덩어리 없는 diff — 내용이 같은 이름 바꿈(R100) · 권한만 바뀜 · 빈 파일 추가·삭제
            if old_text != new_text:
                raise Fail("%s: diff에 덩어리가 없는데 옛 파일과 새 파일이 다르다" % fw)
            if st not in (None, (0, 0)):
                raise Fail("%s: diff 줄 수(+0 −0)가 numstat(+%d −%d)과 다르다" % (fw, st[0], st[1]))
            if chunks:
                raise Fail("%s: 바뀐 줄이 없는 파일에는 덩어리를 두지 않는다" % fw)
            st = info["stat"] = (0, 0)
            if letter in "AD" and old_text == "" and new_text == "":
                info["empty"] = True
            info["no_lines"] = True
            file_html.append(render_file(fi, f, fw, info, chunk_html))
            file_list.append((path, info))
            continue
        # 원문 대조(V5): diff에서 다시 짠 새 파일·옛 파일이 git 원문과 한 글자도 다르지 않아야 한다.
        if rebuild(rows, "-") != new_text:
            raise Fail("%s: diff로 다시 짠 새 파일이 git 원문과 다르다" % fw)
        if rebuild(rows, "+") != old_text:
            raise Fail("%s: diff로 다시 짠 옛 파일이 git 원문과 다르다" % fw)
        adds = [r for r in rows if r.tag == "+"]
        dels = [r for r in rows if r.tag == "-"]
        if st is None:  # git이 줄 수를 내지 않은 글 파일 — 원문 대조를 통과한 diff 줄로 센다
            st = info["stat"] = (len(adds), len(dels))
        if (len(adds), len(dels)) != st:
            raise Fail("%s: diff 줄 수(+%d −%d)가 numstat(+%d −%d)과 다르다" % (fw, len(adds), len(dels), st[0], st[1]))
        total_add += len(adds)
        total_del += len(dels)
        new_lines = [r.text for r in rows if r.tag != "-"]
        old_lines = [r.text for r in rows if r.tag != "+"]
        anchor = {}
        last_new = 0
        for idx, r in enumerate(rows):
            if r.new is not None:
                last_new = r.new
            if r.tag == "-":
                anchor[idx] = last_new
        n_new = len(new_lines)

        # 1차: 덩어리마다 가리키는 쪽과 범위를 검사한다. 덩어리는 lines(새 파일 줄) 또는
        # old_lines(옛 파일 줄 — 이 커밋이 지운 줄만)를 가리킨다. old_lines가 실은 지운 줄은 lines 덩어리에 다시 붙이지 않는다.
        spans = []
        old_taken = set()
        prev_new = prev_old = 0
        for ci, c in enumerate(chunks):
            cw = "%s chunks[%d]" % (fw, ci)
            if not isinstance(c, dict):
                raise Fail("%s: 덩어리는 객체" % cw)
            if ("lines" in c) == ("old_lines" in c):
                raise Fail("%s: 덩어리는 lines와 old_lines 가운데 하나만 가진다" % cw)
            key = "lines" if "lines" in c else "old_lines"
            if letter == "D" and key == "lines":
                raise Fail("%s: 지운 파일의 덩어리는 old_lines로 가리킨다" % cw)
            if letter == "A" and key == "old_lines":
                raise Fail("%s: 새 파일의 덩어리는 lines로 가리킨다" % cw)
            side_lines = new_lines if key == "lines" else old_lines
            lines = need(c, key, list, cw)
            if len(lines) != 2 or not all(isinstance(x, int) and not isinstance(x, bool) for x in lines):
                raise Fail("%s: %s는 [시작, 끝] 정수 두 개" % (cw, key))
            a, b = lines
            if not (1 <= a <= b <= len(side_lines)):
                raise Fail("%s: %s 줄 범위 %d-%d 가 파일(1-%d) 밖이다" % (cw, key, a, b, len(side_lines)))
            if a <= (prev_new if key == "lines" else prev_old):
                raise Fail("%s: 앞 덩어리와 겹치거나 순서가 거꾸로다" % cw)
            if key == "lines":
                prev_new = b
            else:
                prev_old = b
                kept = [r.old for r in rows if r.tag == " " and a <= r.old <= b]
                if kept:
                    raise Fail("%s: old_lines 덩어리에 이 커밋이 지우지 않은 옛 줄이 들었다(옛 %s번) — old_lines는 지운 줄만 가리킨다"
                               % (cw, ", ".join(str(x) for x in kept)))
                old_taken.update(range(a, b + 1))
            starts = need(c, "starts", str, cw)
            first = side_lines[a - 1]
            if (starts.strip() == "" and first.strip() != "") or starts.strip() not in first:
                raise Fail("%s: %s %d번 줄에 '%s'가 없다 — 실제: '%s'" % (cw, key, a, starts, first.strip()))
            spans.append((key, a, b))

        # 2차: 덩어리마다 실을 줄을 고르고, 덩어리 차례(= 페이지 차례)가 diff의 차례와 맞는지 본다.
        covered_add, covered_del = set(), set()
        last_idx = -1
        for ci, c in enumerate(chunks):
            cw = "%s chunks[%d]" % (fw, ci)
            key, a, b = spans[ci]
            sel = []
            idxs = []
            for idx, r in enumerate(rows):
                take = False
                if key == "old_lines":
                    take = r.old is not None and a <= r.old <= b
                elif r.tag == "-":
                    p = anchor[idx]
                    take = r.old not in old_taken and (a - 1 <= p <= b - 1 or (b == n_new and p == b))
                else:
                    take = a <= r.new <= b
                if take:
                    sel.append(r)
                    idxs.append(idx)
                    if r.tag == "+":
                        covered_add.add(r.new)
                    elif r.tag == "-":
                        covered_del.add(r.old)
            if idxs and idxs[0] <= last_idx:
                raise Fail("%s: 덩어리 차례가 diff의 차례와 맞지 않는다 — old_lines 덩어리는 그 삭제가 일어난 자리(앞뒤 lines 덩어리 사이)에 둔다" % cw)
            if idxs:
                last_idx = idxs[-1]
            if len(sel) > MAX_ROWS:
                raise Fail("%s: 덩어리가 %d줄 — 뜻 단위로 더 끊는다(안전 상한 %d). 지운 줄이 길면 그 줄을 old_lines 덩어리로 나눈다"
                           % (cw, len(sel), MAX_ROWS))
            need_text(c, "title", cw)
            fold = c.get("fold", False)
            if not isinstance(fold, bool):
                raise Fail("%s: fold는 true/false" % cw)
            what = str_list(c, "what", cw)
            why = str_list(c, "why", cw, required=not fold)
            review = str_list(c, "review", cw, required=False)
            talk = str_list(c, "talk", cw, required=False)
            has_change = any(r.tag != " " for r in sel)
            if has_change and fold:
                raise Fail("%s: 바뀐 줄이 있는 덩어리는 접지 않는다" % cw)
            if fold and review:
                raise Fail("%s: 접은 덩어리(바뀌지 않은 문맥)에는 리뷰 의견을 달지 않는다" % cw)
            if not fold:
                chunk_count += 1
                review_count += len(review)
            on_old = key == "old_lines"
            loc = "%s:%d-%d%s" % (old_path if on_old else path, a, b, " (옛 파일)" if on_old else "")
            for r_ in review:
                open_reviews.append((loc, r_, "c%d.html#%s" % (n, chunk_id(fi, ci))))
            chunk_html.append(render_chunk(fi, ci, c, fold, loc, sel, what, why, review, talk, has_change))
        lost_a = [r for r in adds if r.new not in covered_add]
        lost_d = [r for r in dels if r.old not in covered_del]
        for r in lost_a:
            missing.append("%s 추가 +%d: %s" % (path, r.new, r.text))
        for r in lost_d:
            missing.append("%s 삭제 −%d: %s" % (old_path, r.old, r.text))
        shown_add += len(adds) - len(lost_a)
        shown_del += len(dels) - len(lost_d)
        file_html.append(render_file(fi, f, fw, info, chunk_html))
        file_list.append((path, info))

    if missing:
        raise Fail("c%d (%s): 덩어리에 안 실린 줄 %d개\n  %s" % (n, full, len(missing), "\n  ".join(missing)))
    str_list(data, "problem", where)
    str_list(data, "fix", where)
    for i, r in enumerate(need(data, "rules", list, where)):
        need_text(r, "rule", "%s rules[%d]" % (where, i))
        need_text(r, "tests", "%s rules[%d]" % (where, i))
    return {
        "n": n, "full": full, "subject": subject, "body": body, "data": data,
        "files_html": file_html, "file_list": file_list,
        "cov": {"add": (shown_add, total_add), "del": (shown_del, total_del)},
        "open_reviews": open_reviews, "chunks": chunk_count, "reviews": review_count,
    }


def chunk_id(fi, ci):
    return "f%d-k%d" % (fi + 1, ci + 1)


def render_code(sel):
    out = ['<div class="code"><pre>']
    for r in sel:
        cls = {"+": "add", "-": "del", " ": "ctx"}[r.tag]
        mark = {"+": "+", "-": "−", " ": " "}[r.tag]
        eol = "" if r.nl else '<span class="eol">끝 줄바꿈 없음</span>'
        out.append('<span class="ln %s"><span class="no">%s</span><span class="no">%s</span><span class="mk">%s</span><span class="tx">%s</span>%s</span>'
                   % (cls, r.old if r.old is not None else "", r.new if r.new is not None else "", mark,
                      esc(r.text) if r.text else " ", eol))
    out.append("</pre></div>")
    return "".join(out)


def render_chunk(fi, ci, c, fold, loc, sel, what, why, review, talk, has_change):
    cid = chunk_id(fi, ci)
    adds = sum(1 for r in sel if r.tag == "+")
    dels = sum(1 for r in sel if r.tag == "-")
    badge = ('<span class="badge chg">+%d −%d</span>' % (adds, dels)) if has_change else '<span class="badge same">바뀌지 않음</span>'
    head = '<span class="kno">%d.%d</span> %s %s <span class="loc">%s</span>' % (fi + 1, ci + 1, fmt(c["title"]), badge, esc(loc))
    inner = [render_code(sel), '<dl class="exp">']
    inner.append("<dt>무엇을 하나</dt><dd>%s</dd>" % bullets(what))
    if not fold:
        inner.append("<dt>왜 이렇게</dt><dd>%s</dd>" % bullets(why))
        inner.append('<dt>리뷰 의견</dt><dd>%s</dd>' % bullets(review, empty="없음", cls="review"))
        inner.append('<dt>대화 기록</dt><dd>%s</dd>' % bullets(talk, empty="아직 없음", cls="talk"))
    elif why:
        inner.append("<dt>왜 이렇게</dt><dd>%s</dd>" % bullets(why))
    inner.append("</dl>")
    if fold:
        return '<details class="chunk fold" id="%s"><summary>%s</summary>%s</details>' % (cid, head, "".join(inner))
    return '<section class="chunk" id="%s"><h4>%s</h4>%s</section>' % (cid, head, "".join(inner))


def kind_label(info):
    letter = info["letter"]
    if letter == "A":
        text, cls = "새 파일", "new"
    elif letter == "D":
        text, cls = "지운 파일", "del"
    elif letter == "R":
        text, cls = ("이름만 바뀜" if info["no_lines"] and not info["binary"] else "이름 바꿈"), "mod"
    else:
        text, cls = "고친 파일", "mod"
    return text, cls


def stat_text(info):
    if info["binary"]:
        return "바이너리"
    return "+%d −%d" % info["stat"]


def render_file(fi, f, fw, info, chunk_html):
    letter = info["letter"]
    text, cls = kind_label(info)
    out = ['<section class="file" id="f%d">' % (fi + 1)]
    out.append('<h3><span class="fno">%d</span> <code>%s</code> <span class="badge %s">%s</span> <span class="badge chg">%s</span></h3>'
               % (fi + 1, esc(f["path"]), cls, text, stat_text(info)))
    notes = []
    if letter == "R":
        notes.append("%s <code>%s</code> → <code>%s</code>" % (text, esc(info["old_path"]), esc(f["path"])))
    if letter in "MR" and info["old_mode"] != info["new_mode"]:
        notes.append("권한 바뀜 <code>%s</code> → <code>%s</code>" % (esc(info["old_mode"]), esc(info["new_mode"])))
    if info["binary"]:
        notes.append("바이너리 — 줄로 보이지 않음")
    if info["empty"]:
        notes.append("빈 파일 — 줄이 없다")
    if notes:
        out.append('<p class="muted">%s</p>' % " · ".join(notes))
    out.append('<dl class="fmeta">')
    out.append("<dt>이 파일이 하는 일</dt><dd>%s</dd>" % bullets(str_list(f, "role", fw)))
    if letter == "A":
        out.append("<dt>왜 새로 만들었나 · 정말 필요한가</dt><dd>%s</dd>" % bullets(str_list(f, "why_new", fw)))
    elif letter == "D":
        out.append("<dt>왜 지웠나 · 정말 지워도 되나</dt><dd>%s</dd>" % bullets(str_list(f, "why_delete", fw)))
    else:
        out.append("<dt>이 파일에서 바뀐 것 · 정말 필요한가</dt><dd>%s</dd>" % bullets(str_list(f, "why_change", fw)))
    if info["binary"]:
        out.append("<dt>바이너리 — 무엇이 왜 바뀌었나</dt><dd>%s</dd>" % bullets(str_list(f, "binary_note", fw)))
    imports = f.get("imports", [])
    if not isinstance(imports, list):
        raise Fail("%s: imports는 목록" % fw)
    items = []
    for im in imports:
        for k in ("code", "kind", "why"):
            if not isinstance(im, dict) or not isinstance(im.get(k), str) or not im[k].strip():
                raise Fail("%s: import 항목에 %s 칸이 없다" % (fw, k))
        items.append('<li><code>%s</code> <span class="ikind">%s</span><br>%s</li>' % (esc(im["code"]), esc(im["kind"]), fmt(im["why"])))
    note = f.get("imports_note")
    if note is not None and (not isinstance(note, str) or not note.strip()):
        raise Fail("%s: imports_note는 빈칸 없는 글" % fw)
    imp = ("<p>%s</p>" % fmt(note)) if note else ""
    if items:
        imp += '<ul class="imports">%s</ul>' % "".join(items)
    if imp:
        out.append("<dt>import</dt><dd>%s</dd>" % imp)
    elif not info["binary"]:
        raise Fail("%s: imports나 imports_note 중 하나는 있어야 한다" % fw)
    out.append("</dl>")
    if chunk_html:
        out.append('<h4 class="sub">코드 덩어리</h4>')
        out.extend(chunk_html)
    others = f.get("others", [])
    if not isinstance(others, list):
        raise Fail("%s: others는 목록" % fw)
    if others:
        for o in others:
            if not isinstance(o, dict) or not all(isinstance(o.get(k), str) and o[k].strip() for k in ("name", "role")):
                raise Fail("%s: others 항목에 name·role 칸이 없다" % fw)
        lis = "".join("<li><code>%s</code> — %s</li>" % (esc(o["name"]), fmt(o["role"])) for o in others)
        label = f.get("others_label", "이 파일에서 바뀌지 않은 다른 함수")
        if not isinstance(label, str):
            raise Fail("%s: others_label은 글" % fw)
        out.append('<details class="others"><summary>%s %d개</summary><ul>%s</ul></details>' % (esc(label), len(others), lis))
    links = str_list(f, "links", fw, required=False)
    if links:
        out.append('<h4 class="sub">맞물리는 곳</h4>%s' % bullets(links))
    out.append("</section>")
    return "".join(out)


# ---------------------------------------------------------------- 페이지

def binary_files(read):
    """[(장 번호, 파일 차례, 경로)] — 바이너리로 처리해 줄로 보이지 않은 파일."""
    return [(c["n"], fi, p) for c in read for fi, (p, info) in enumerate(c["file_list"]) if info["binary"]]


def page(title, body):
    return """<!DOCTYPE html>
<html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>%s</title><link rel="stylesheet" href="style.css"></head>
<body><main>%s</main></body></html>
""" % (esc(title, plain=True), body)


def cov_ok(cov):
    return cov["add"][0] == cov["add"][1] and cov["del"][0] == cov["del"][1]


def cov_line(cov):
    (sa, ta), (sd, td) = cov["add"], cov["del"]
    ok = cov_ok(cov)
    return '<p class="cov %s">빠짐없음 검사: 추가 %d/%d줄 · 삭제 %d/%d줄이 이 장의 덩어리에 실림 %s</p>' % (
        "ok" if ok else "bad", sa, ta, sd, td, "— 통과" if ok else "— 실패")


def commit_page(target, c, n_read, prev, nxt, check):
    d = c["data"]
    nav = '<nav class="pn">%s%s%s</nav>' % (
        "" if check else '<a href="index.html">목차</a>',  # 확인용(check/)에는 목차가 없다
        ' · <a href="c%d.html">← c%d</a>' % (prev, prev) if prev else "",
        ' · <a href="c%d.html">c%d →</a>' % (nxt, nxt) if nxt else "")
    b = [nav]
    if check:
        b.append('<p class="check">확인용 — ONLY로 만든 장, 완성 페이지 아님. 사용자와 읽는 페이지는 ONLY 없이 만든다.</p>')
    b.append('<p class="kicker">%s · 커밋 %d/%d · <code>%s</code></p>' % (esc(target["label"]), c["n"], n_read, esc(c["full"])))
    b.append("<h1>%s</h1>" % esc(c["subject"]))
    b.append(cov_line(c["cov"]))
    if c["body"]:
        b.append('<details class="msg"><summary>커밋 메시지 원문</summary><pre>%s</pre></details>' % esc(c["body"]))
    else:
        b.append('<p class="muted">커밋 메시지에 본문이 없다(제목 한 줄뿐).</p>')
    b.append('<h2>이 커밋이 한 일</h2><dl class="did">')
    b.append("<dt>문제</dt><dd>%s</dd>" % bullets(d["problem"]))
    b.append("<dt>고친 방식</dt><dd>%s</dd>" % bullets(d["fix"]))
    fl = []
    for fi, (path, info) in enumerate(c["file_list"]):
        fl.append('<li><a href="#f%d">%d. <code>%s</code></a> <span class="muted">%s · %s</span></li>'
                  % (fi + 1, fi + 1, esc(path), kind_label(info)[0], stat_text(info)))
    b.append('<dt>바뀐 파일 (구현 → 테스트)</dt><dd><ul>%s</ul></dd></dl>' % "".join(fl))
    b.append('<h2>파일별로 읽기</h2>')
    b.extend(c["files_html"])
    b.append('<h2>이 커밋 요약</h2><dl class="sum">')
    rl = "".join("<li>%s<br><span class=\"muted\">보는 테스트:</span> %s</li>" % (fmt(r["rule"]), fmt(r["tests"])) for r in d["rules"])
    b.append("<dt>지켜야 하는 규칙과 그것을 보는 테스트</dt><dd>%s</dd>" % (("<ul>%s</ul>" % rl) if rl else '<p class="none">없음</p>'))
    if c["open_reviews"]:
        ol = "".join('<li><a href="#%s">%s</a> — %s</li>' % (h.split("#")[1], esc(loc), fmt(rv)) for loc, rv, h in c["open_reviews"])
        b.append("<dt>남은 의견 모음</dt><dd><ul>%s</ul></dd>" % ol)
    else:
        b.append("<dt>남은 의견 모음</dt><dd><p class=\"none\">없음</p></dd>")
    b.append("</dl>")
    b.append(nav)
    return page("%s c%d — %s" % (target["label"], c["n"], c["subject"]), "".join(b))


def index_page(repo, rv, target, base, head, chain, merges, records, read, built):
    b = ['<p class="kicker">함께 읽는 리뷰</p>']
    b.append("<h1>%s — %s</h1>" % (esc(target["label"]), esc(target["title"])))
    if target.get("title_note"):
        b.append('<p class="muted">%s</p>' % fmt(target["title_note"]))
    b.append('<p class="muted">범위 <code>%s..%s</code></p>' % (esc(base), esc(head)))
    if not read:
        b.append('<p class="cov ok">이 범위에는 읽을 코드가 없다 — 기록 커밋 %d개(파일 목록)</p>' % len(records))
    b.append('<h2>이 범위가 한 일</h2>%s' % bullets(rv["summary"]))
    b.append('<h2>읽는 순서</h2>%s' % bullets(rv["reading"]))
    b.append('<h2>커밋</h2><ol class="commits">')
    for full in chain:
        subject = git(repo, "log", "-1", "--no-show-signature", "--no-color", "--format=%s", full).strip()
        if full in built:
            c = built[full]
            sa = sum(i["stat"][0] for _, i in c["file_list"] if not i["binary"])
            sd = sum(i["stat"][1] for _, i in c["file_list"] if not i["binary"])
            b.append('<li><a href="c%d.html"><code>%s</code> %s</a><br><span class="muted">%s</span><br><span class="muted">파일 %d개 · +%d −%d · 덩어리 %d · 리뷰 의견 %d</span></li>'
                     % (c["n"], esc(full), esc(subject), fmt(c["data"]["gist"]), len(c["file_list"]), sa, sd, c["chunks"], c["reviews"]))
        elif full in merges:
            b.append('<li><code>%s</code> %s<br><span class="muted">합침 커밋 — %s · 도구가 두 부모를 <code>git merge-tree</code>로 다시 합쳐 트리가 같음(스스로 만든 줄 없음)을 확인</span></li>'
                     % (esc(full), esc(subject), fmt(merges[full])))
        else:
            lis = []
            for letter, old, new, _, _ in records[full]:
                shown = ("%s → %s" % (old, new)) if old != new else new
                lis.append("<li>%s <code>%s</code></li>" % (esc(letter), esc(shown)))
            b.append('<li><code>%s</code> %s<br><span class="muted">기록 커밋 — 파일 목록만</span><ul>%s</ul></li>'
                     % (esc(full), esc(subject), "".join(lis)))
    b.append("</ol>")
    if read:
        b.append('<h2>파일별로 바뀐 커밋</h2><ul class="byfile">')
        paths = []
        for c in read:
            for p, _ in c["file_list"]:
                if p not in paths:
                    paths.append(p)
        for p in paths:
            hits = []
            for c in read:
                names = [x for x, _ in c["file_list"]]
                if p in names:
                    fi = names.index(p)
                    hits.append('<a href="c%d.html#f%d">c%d</a> <span class="muted">%s</span>'
                                % (c["n"], fi + 1, c["n"], stat_text(c["file_list"][fi][1])))
            b.append("<li><code>%s</code><br>%s</li>" % (esc(p), " · ".join(hits)))
        b.append("</ul>")
        b.append('<h2>빠짐없음 검사</h2><ul class="covlist">')
        for c in read:
            (sa, ta), (sd, td) = c["cov"]["add"], c["cov"]["del"]
            b.append('<li><a href="c%d.html">c%d</a> 추가 %d/%d · 삭제 %d/%d</li>' % (c["n"], c["n"], sa, ta, sd, td))
        b.append("</ul>")
        b.append('<p class="cov ok">모든 커밋의 추가·삭제 줄이 그 장의 덩어리에 실렸다(생성 도구가 셈).</p>')
        bins = binary_files(read)
        if bins:
            b.append('<p class="muted">바이너리로 처리해 줄로 보이지 않은 파일 %d개 — 줄 셈에 넣지 않았다(binary_note로 설명)</p><ul>%s</ul>'
                     % (len(bins), "".join('<li><a href="c%d.html#f%d">c%d</a> <code>%s</code></li>' % (n, fi + 1, n, esc(p))
                                           for n, fi, p in bins)))
        if merges:
            b.append('<p class="muted">범위에 합침 커밋이 있어 base→head 전체 diff 합계를 내지 않는다 — 합침이 끌어온 변경이 섞인다.</p>')
        else:
            ns = numstat(repo, base, head)
            ta = td = 0
            for _, old, new, old_mode, new_mode in changed_files(repo, base, head):
                if is_binary(b"" if old_mode == "000000" else blob_bytes(repo, base, old),
                             b"" if new_mode == "000000" else blob_bytes(repo, head, new)):
                    continue
                st = ns[new]
                if st is None:  # git이 줄 수를 내지 않은 글 파일 — diff 줄로 센다
                    rows = full_diff_rows(repo, base, head, old, new, "범위 전체 " + new) or []
                    st = (sum(1 for r in rows if r.tag == "+"), sum(1 for r in rows if r.tag == "-"))
                ta += st[0]
                td += st[1]
            sa = sum(c["cov"]["add"][1] for c in read)
            sd = sum(c["cov"]["del"][1] for c in read)
            b.append("<p class=\"muted\">범위 전체(base→head) diff는 +%d −%d(바이너리 뺌). 커밋별 합은 +%d −%d — 뒤 커밋이 앞 커밋에서 더한 줄을 다시 고치면 커밋별 합이 더 크다. 최종 diff의 줄은 모두 어느 커밋의 줄이므로, 커밋별 검사가 통과하면 최종 diff도 빠짐없이 실린 것이다.</p>"
                     % (ta, td, sa, sd))
        b.append('<h2>남은 의견 전체</h2>')
        items = []
        for c in read:
            for loc, r_, h in c["open_reviews"]:
                items.append('<li><a href="%s">c%d · %s</a> — %s</li>' % (h, c["n"], esc(loc), fmt(r_)))
        b.append("<ul>%s</ul>" % "".join(items) if items else '<p class="none">없음</p>')
    return page("%s 리뷰 — 목차" % target["label"], "".join(b))


# ---------------------------------------------------------------- 실행

def write_pages(dest, pages, drop_stale):
    """모든 파일을 임시 이름으로 다 쓴 뒤 차례로 바꾼다. 실패하면 임시 파일을 지우고 Fail."""
    for name in pages:
        p = os.path.join(dest, name)
        if os.path.lexists(p) and not os.path.islink(p) and not os.path.isfile(p):
            raise Fail("%s: 보통 파일이 아닌 것이 이미 있다 — 아무것도 쓰지 않는다" % p)
    tmps = {}
    try:
        for name, text in pages.items():
            fd, tmps[name] = tempfile.mkstemp(prefix=".%s." % name, suffix=".tmp", dir=dest)
            with os.fdopen(fd, "w", encoding="utf-8", newline="") as fh:
                fh.write(text)
        # 단순화: 바꾸는 도중(os.replace)의 실패는 앞서 바꾼 파일을 되돌리지 않는다, 그런 실패가 실제로 생기면 바꾸기 전 원본을 남겨 되돌린다.
        for name in pages:
            os.replace(tmps[name], os.path.join(dest, name))
            del tmps[name]  # 바꾸기가 성공한 뒤에만 뺀다 — 실패한 임시 파일도 finally가 지운다
        if drop_stale:  # 장 수가 줄어 남은 옛 장
            for f in os.listdir(dest):
                p = os.path.join(dest, f)
                if re.match(r"^c[0-9]+\.html$", f) and f not in pages and os.path.isfile(p):
                    os.remove(p)
    except OSError as e:
        raise Fail("페이지를 쓰지 못했다: %s" % e)
    finally:
        for tmp in tmps.values():
            try:
                os.remove(tmp)
            except OSError:
                pass


def run(repo_arg, out):
    data_dir = os.path.join(out, "data")
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "review_page.css"), encoding="utf-8") as fh:
        css = fh.read()
    with open(os.path.join(data_dir, "review.json"), encoding="utf-8") as fh:
        rv = json.load(fh)
    if not isinstance(rv, dict):
        raise Fail("review.json: 객체가 아니다")
    target = need(rv, "target", dict, "review.json")
    if target.get("kind") not in ("pr", "range"):
        raise Fail("review.json target: 'kind'는 \"pr\" 또는 \"range\"")
    need_text(target, "label", "review.json target")
    need_text(target, "title", "review.json target")
    if "title_note" in target and not isinstance(target["title_note"], str):
        raise Fail("review.json target: 'title_note'는 글")
    str_list(rv, "summary", "review.json")
    str_list(rv, "reading", "review.json")
    repo = git(repo_arg, "rev-parse", "--show-toplevel").rstrip("\n")

    # 검사 1 · 3 · 4 — ONLY여도 늘 범위 전체를 본다
    base, head, chain = check_range(repo, rv)
    merges = check_merges(repo, rv, chain)
    records = check_records(repo, rv, chain, merges)
    to_read = [c for c in chain if c not in merges and c not in records]

    only_env = os.environ.get("ONLY", "")
    only = None
    if only_env:
        only = set()
        for tok in only_env.split(","):
            if not tok.isdigit() or not (1 <= int(tok) <= len(to_read)):
                raise Fail("ONLY=%s: 읽는 커밋 차례(1-%d)가 아닌 값 '%s'" % (only_env, len(to_read), tok))
            only.add(int(tok))

    # 검사 2 · 5
    read = []
    for n, full in enumerate(to_read, 1):
        if only is not None and n not in only:
            continue
        with open(os.path.join(data_dir, "c%d.json" % n), encoding="utf-8") as fh:
            data = json.load(fh)
        if not isinstance(data, dict):
            raise Fail("c%d.json: 객체가 아니다" % n)
        read.append(build_commit(repo, n, full, data))

    pages = {}
    for i, c in enumerate(read):
        prev = read[i - 1]["n"] if i > 0 else None
        nxt = read[i + 1]["n"] if i + 1 < len(read) else None
        pages["c%d.html" % c["n"]] = commit_page(target, c, len(to_read), prev, nxt, only is not None)
    if only is None:
        built = dict((c["full"], c) for c in read)
        pages["index.html"] = index_page(repo, rv, target, base, head, chain, merges, records, read, built)
    # 검사 6 — 표를 내지 않는다
    for name, text in pages.items():
        if "<table" in text.lower():
            raise Fail("%s: 표(<table)가 들어 있다" % name)
    pages["style.css"] = css

    # 모든 검사를 통과했다 — 이제부터 쓴다. ONLY는 check/ 아래에만 쓴다.
    if only is None:
        write_pages(out, pages, drop_stale=True)
    else:
        check = os.path.join(out, "check")
        if os.path.lexists(check) and not os.path.isdir(check):
            raise Fail("%s: 폴더가 아닌 것이 이미 있다 — 쓰지 않는다" % check)
        made = not os.path.exists(check)
        os.makedirs(check, exist_ok=True)
        try:
            write_pages(check, pages, drop_stale=False)
        except Exception:  # OSError가 아닌 실패(예: 인코딩)에도 새로 만든 빈 check/를 남기지 않는다
            if made:
                os.rmdir(check)
            raise
    lines = []
    for c in read:
        (sa, ta), (sd, td) = c["cov"]["add"], c["cov"]["del"]
        lines.append("c%d %s  추가 %d/%d · 삭제 %d/%d · 덩어리 %d · 의견 %d" % (c["n"], c["full"], sa, ta, sd, td, c["chunks"], c["reviews"]))
    for m in chain:
        if m in merges:
            lines.append("합침 %s: 두 부모를 다시 합친 트리와 같음 — 스스로 만든 줄 없음(merge-tree)" % m)
    sa = sum(c["cov"]["add"][0] for c in read)
    ta = sum(c["cov"]["add"][1] for c in read)
    sd = sum(c["cov"]["del"][0] for c in read)
    td = sum(c["cov"]["del"][1] for c in read)
    lines.append("추가 %d/%d · 삭제 %d/%d · 기록 커밋 %d" % (sa, ta, sd, td, len(records)))
    bins = binary_files(read)
    if bins:
        lines.append("바이너리로 처리해 줄로 보이지 않은 파일 %d개: %s" % (len(bins), " · ".join("c%d %s" % (n, esc(p, plain=True)) for n, _, p in bins)))
    if only is not None:
        lines.append("확인용 — 완성 페이지 아님")
    print("\n".join(lines))
    return 0


def main():
    if len(sys.argv) != 3 or sys.argv[1] == "":
        print(__doc__, file=sys.stderr)
        return 2
    try:
        return run(sys.argv[1], sys.argv[2])
    except Fail as e:
        print("실패: %s" % e, file=sys.stderr)
    except Exception as e:  # 예상 밖 예외도 traceback 대신 실패로
        print("실패: %s: %s" % (type(e).__name__, e), file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
