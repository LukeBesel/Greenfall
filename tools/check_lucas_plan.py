"""Keep each requirement tied to its original line, even when a later note changes a number."""
from pathlib import Path
import re
import sys

DOCS = Path(__file__).resolve().parents[1] / "docs"
SOURCE = DOCS / "reference" / "lucas_dec11.txt"
PLAN = DOCS / "LUCAS_PLAN.md"
MARKER = "## December 11 checklist · source wording"


def checklist():
    lines = SOURCE.read_text(encoding="utf8").splitlines()
    index = 0
    for line_no, line in enumerate(lines[3:], start=4):
        if line.startswith("• "):
            index += 1
            yield f"- [ ] [GF-{index:03}](reference/{SOURCE.name}#L{line_no}) {line[2:]}"
        else:
            group = line_no < len(lines) and not lines[line_no].startswith("• ")
            if group or line in ("Overall feel and quality", "Story, WREN and the hero", "Never in the game"):
                prefix = "###"
            else:
                prefix = "####"
            yield f"\n{prefix} {line}\n"


def main():
    header, sep, body = PLAN.read_text(encoding="utf8").partition(MARKER)
    if not sep:
        sys.exit("Missing source checklist")
    canonical = "\n".join(checklist()) + "\n"
    actual = re.sub(r"(?m)^- \[[xX]\] ", "- [ ] ", body.lstrip("\n"))
    if canonical.count("- [ ] [GF-") != 189 or actual != canonical.lstrip("\n"):
        sys.exit("Check IDs, wording, sections and source links against the December 11 brief.")
    accepted = re.findall(r"(?m)^- \[[xX]\] \[(GF-\d{3})\]", body)
    log = header.partition("## Verification log")[2]
    for entry in accepted:
        if not re.search(rf"(?m)^- {entry}\b.{{16,}}$", log):
            sys.exit(f"{entry} needs a verification log entry")
    for image in ("lumi_concept.png", "world_target.jpg"):
        if not (SOURCE.parent / image).is_file() or f"(reference/{image})" not in header:
            sys.exit(f"Missing reference or link for {image}")
    print(f"189/189 requirements linked to the brief, both references present, {len(accepted)} signed off.")


if __name__ == "__main__":
    main()
