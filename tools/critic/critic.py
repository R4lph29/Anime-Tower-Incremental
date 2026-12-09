"""Critique d'une capture d'écran par ChatGPT (via Codex en ligne de commande).

Le critique ne voit que la capture : il est lancé dans un dossier vide, en
lecture seule, sans la configuration Codex de l'utilisateur (donc sans accès à
Roblox Studio ni au dépôt).

Usage :
    python tools/critic/critic.py --capture work/critic/<essai>/capture_v1.png \
        --exigence "ce que le joueur doit voir et ressentir"

Écrit critique_vN.md à côté de la capture et ajoute une ligne à notes.md.
"""

from __future__ import annotations

import argparse
import glob
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
NOTE_KEYS = ("beaute", "lisibilite", "comprehension", "fidelite", "moyenne")


def find_codex() -> str:
    env = os.environ.get("CODEX_EXE")
    if env and Path(env).is_file():
        return env
    on_path = shutil.which("codex")
    if on_path:
        return on_path
    local = os.environ.get("LOCALAPPDATA", "")
    found = glob.glob(os.path.join(local, "OpenAI", "Codex", "bin", "*", "codex.exe"))
    if found:
        return max(found, key=os.path.getmtime)
    sys.exit("Codex introuvable : installe l'appli Codex ou définis CODEX_EXE.")


def parse_notes(text: str) -> dict[str, float] | None:
    lines = [line for line in text.splitlines() if line.strip().startswith("NOTES")]
    if not lines:
        return None
    pairs = dict(re.findall(r"(\w+)\s*=\s*([0-9]+(?:[.,][0-9]+)?)", lines[-1]))
    try:
        return {key: float(pairs[key].replace(",", ".")) for key in NOTE_KEYS}
    except KeyError:
        return None


def append_notes(notes_file: Path, capture: Path, notes: dict[str, float] | None) -> None:
    if not notes_file.exists():
        notes_file.write_text(
            "| Capture | Beauté | Lisibilité | Compréhension | Fidélité | Moyenne |\n"
            "|---|---|---|---|---|---|\n",
            encoding="utf-8",
        )
    if notes:
        cells = " | ".join(f"{notes[key]:g}" for key in NOTE_KEYS)
    else:
        cells = "? | ? | ? | ? | ?"
    with notes_file.open("a", encoding="utf-8") as handle:
        handle.write(f"| {capture.name} | {cells} |\n")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--capture", required=True, type=Path)
    parser.add_argument("--exigence", required=True)
    parser.add_argument("--model", default=None, help="modèle ChatGPT (défaut : celui de Codex)")
    parser.add_argument("--timeout", type=int, default=300)
    args = parser.parse_args()

    capture = args.capture.resolve()
    if not capture.is_file():
        sys.exit(f"Capture introuvable : {capture}")

    prompt = (HERE / "critic-prompt.md").read_text(encoding="utf-8")
    prompt = prompt.replace("{EXIGENCE}", args.exigence.strip())
    out_file = capture.with_name(capture.stem.replace("capture", "critique") + ".md")
    if out_file == capture:
        out_file = capture.with_suffix(".critique.md")

    with tempfile.TemporaryDirectory(prefix="critic_") as tmp:
        image = Path(tmp) / ("capture" + capture.suffix)
        shutil.copyfile(capture, image)
        answer = Path(tmp) / "answer.md"
        command = [
            find_codex(), "exec",
            "--ignore-user-config", "--ephemeral", "--skip-git-repo-check",
            "--sandbox", "read-only", "--color", "never",
            "--cd", tmp, "--image", str(image),
            "--output-last-message", str(answer),
        ]
        if args.model:
            command += ["--model", args.model]
        command.append("-")  # le prompt arrive par l'entrée standard
        result = subprocess.run(
            command, input=prompt.encode("utf-8"), capture_output=True, timeout=args.timeout
        )
        if result.returncode != 0 or not answer.is_file():
            sys.stderr.write(result.stderr.decode("utf-8", "replace")[-2000:])
            sys.exit(f"Le critique a échoué (code {result.returncode}).")
        text = answer.read_text(encoding="utf-8").strip()

    out_file.write_text(text + "\n", encoding="utf-8")
    notes = parse_notes(text)
    append_notes(capture.with_name("notes.md"), capture, notes)

    sys.stdout.reconfigure(encoding="utf-8")
    print(text)
    print(f"\n-> {out_file}")
    if notes is None:
        print("ATTENTION : ligne NOTES absente ou illisible, tableau rempli avec des « ? ».")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
