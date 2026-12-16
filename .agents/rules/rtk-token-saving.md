# RTK token saving

1. At the start of a conversation, if `~/.local/bin/rtk` is missing, run `bash scripts/setup_rtk.sh` (checksum-verified, ~2 s).
2. Prefix noisy shell commands with `~/.local/bin/rtk`: `git status/log/diff/show`, `ls`, `find`, `tree`, `gh`, `wget`, logs (`rtk log`), and tests/builds (`rtk test <cmd>`, `rtk err <cmd>`) — e.g. `rtk test flutter test`, `rtk err flutter build apk`.
3. Do NOT use rtk when exact full output matters (patches you will apply, secrets checks, file contents to edit) — use plain commands / view_file.
4. `rtk gain` shows accumulated savings.
