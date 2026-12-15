# macOS 호환 shim (mac-local 전용)

훅·테스트가 쓰는 GNU 전용 명령을 macOS(BSD userland, bash 3.2)에서 같은 의미로 돌리기 위한 래퍼. **훅 실행 때만** PATH 앞에 둔다 — 전역 PATH 에 넣지 않는다(BSD 문법을 기대하는 다른 프로그램 보호).

| shim | 메우는 것 |
|---|---|
| flock | util-linux flock(상속 fd 잠금, -x/-s/-u/-n/-w) — python fcntl |
| realpath | -m / -e |
| stat | -c %i/%s → BSD -f |
| timeout | coreutils timeout(종료 124) — perl |
| wc | 앞 공백 제거 |
| mv | -T |
| touch | -d @epoch / "N days ago" / 날짜 문자열, -h |
| date | -d + +FMT |
| sed | 접미 없는 -i, \t \r |
| find | -printf(%p %P %f %y %m %s %T@), -regextype posix-extended → -E |

지원하지 않는 형태는 조용히 넘기지 않고 오류로 끝난다.

설치: `mkdir -p ~/.claude/harness-compat/bin && cp -p compat/macos/bin/* ~/.claude/harness-compat/bin/`
훅 등록: settings.json 의 각 command 를 `PATH="$HOME/.claude/harness-compat/bin:$PATH" bash ~/.claude/hooks/<hook>.sh` 로.
테스트: `TMPDIR=$(python3 -c 'import os;print(os.path.realpath(os.environ["TMPDIR"]))') PATH=$HOME/.claude/harness-compat/bin:$PATH bash hooks/tests/run.sh`
