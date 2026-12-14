/goal [scripts/riordina.sh moves every recognized file into its mapped destination directory even when HOME is fresh and those directories do not exist yet, without changing the extension -> destination mapping.]

DONE WHEN
□ Running scripts/riordina.sh from a directory of sample files with a brand-new empty HOME moves every recognized file to its mapped destination.
□ The destination directories are created on demand (including nested Downloads/Ark).
□ Unrecognized extensions are left untouched.
□ scripts/test_riordina.sh passes and reproduces the original failure against the old script.

INVARIANTS
- The extension -> destination mapping stays exactly as is (Pictures, Downloads/Ark, Documents, Videos, Music, appimage-rpm-build, java).
- No change to unrelated scripts or to riordina.php.
- No new dependency.

ESCALATE WHEN
- Fixing the bug would require changing the mapping or a destination path.
- A file cannot be moved for a reason other than a missing destination directory.

CONTEXT
- File: scripts/riordina.sh.
- Observed in a fresh HOME: `mv: cannot move '.../a.png' to '.../Pictures/a.png': No such file or directory` for every recognized file; exit code still 0.
- Cause (verified): the script never creates the destination directories; in a fresh HOME none of Pictures, Downloads/Ark, Documents, Videos, Music, appimage-rpm-build, java exist.
- Negative fact: quoting and the case statement are correct; the mapping is not the problem.

OUTPUT
- Fixed scripts/riordina.sh.
- Regression test scripts/test_riordina.sh.
- Final answer: cause, fix, how it was verified.

BUDGET
- Max 3 iterations. If not green, report the best state and the remaining gap.
