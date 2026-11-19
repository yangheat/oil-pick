"""Stop 훅: 변경된 영역의 린트와 단위 테스트를 실행한다.

실패하면 종료 코드 2와 함께 출력을 stderr로 내보내 Claude가 이어서 고치게 한다.
아직 만들어지지 않은 영역이나 설치되지 않은 도구는 건너뛴다.
"""
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MAX_OUTPUT = 4000


def changed_paths() -> list[str]:
    try:
        out = subprocess.run(
            ["git", "status", "--porcelain"],
            cwd=ROOT, capture_output=True, text=True, timeout=30,
        ).stdout
    except Exception:
        return []
    return [line[3:].strip().strip('"') for line in out.splitlines() if len(line) > 3]


def run(label: str, cmd: list[str], cwd: Path) -> str | None:
    try:
        proc = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=540)
    except subprocess.TimeoutExpired:
        return f"[{label}] 시간 초과"
    except FileNotFoundError:
        return None
    # pytest 종료 코드 5 = 수집된 테스트 없음
    if proc.returncode == 0 or (label == "pytest" and proc.returncode == 5):
        return None
    output = proc.stdout + proc.stderr
    if "No module named" in output and label in output:
        return None  # 도구 미설치: 건너뜀
    tail = output[-MAX_OUTPUT:]
    return f"[{label}] 실패 (exit {proc.returncode})\n{tail}"


def backend_python(backend: Path) -> str:
    """backend/.venv가 있으면 그 인터프리터를 쓴다."""
    for candidate in (backend / ".venv" / "Scripts" / "python.exe",
                      backend / ".venv" / "bin" / "python"):
        if candidate.exists():
            return str(candidate)
    return sys.executable


def main() -> int:
    paths = changed_paths()
    failures: list[str] = []

    backend = ROOT / "backend"
    py = backend_python(backend)
    if (backend / "pyproject.toml").exists() and any(p.startswith("backend/") for p in paths):
        for label, cmd in (
            ("ruff", [py, "-m", "ruff", "check", "."]),
            ("pytest", [py, "-m", "pytest", "-q", "-x",
                        "-m", "not live and not integration"]),
        ):
            result = run(label, cmd, backend)
            if result:
                failures.append(result)

    app = ROOT / "app"
    flutter = shutil.which("flutter")
    if flutter and (app / "pubspec.yaml").exists() and any(p.startswith("app/") for p in paths):
        commands = [("flutter analyze", [flutter, "analyze"])]
        if (app / "test").exists():
            commands.append(("flutter test", [flutter, "test"]))
        for label, cmd in commands:
            result = run(label, cmd, app)
            if result:
                failures.append(result)

    if failures:
        print("자동 검사 실패. 아래를 고친 뒤 끝내세요.\n\n" + "\n\n".join(failures), file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
