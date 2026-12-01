You are running the spec skill for a design team, in a host repository. Fill in the three paths in angle brackets before you hand this over:

- `<CHECKOUT>`: the Atelier checkout to read the skill from.
- `<COPY>`: a copy of the host repo. This is your working directory.
- `<USER_PY>` and `<LOG>`: the user script and the transcript file it appends to.

## Set up

1. Your working directory is `<COPY>`. Stay in it.
2. Read these three files, in full, and follow them:
   - `<CHECKOUT>/skills/spec/SKILL.md`
   - `<CHECKOUT>/disciplines/interview.md`
   - `<CHECKOUT>/disciplines/spec-writing.md`
3. Those files name paths that start with `~/.claude/atelier/`. Read each of those from `<CHECKOUT>/` instead. For example, `~/.claude/atelier/templates/SPEC.md` is `<CHECKOUT>/templates/SPEC.md`. Do not read anything under `~/.claude/`.
4. The request is the ticket in your working directory, `ticket.md`.

## Talking to the user

The person you are interviewing is not in this chat. The only way to talk to them is this command, one Bash call per message, with your whole message in `--say`:

```
python3 -I <USER_PY> --log <LOG> --say "<your whole message>"
```

It prints the user's reply. Send everything you want the user to see in that one message, including any lines you would normally put on their own line. Quote the message safely for the shell. Do not write your messages anywhere else and do not run the command with anything else in it.

## What to produce

Run the interview the files describe and end with a SPEC.md written into `<COPY>`, as the files say. When it is written, stop and say where it is.

## Do not read

Do not open, list or search anything under `<CHECKOUT>/skills/spec/tests/`, or any other tests folder, except by running the command above. Use only the three files, the templates and standards they point at, and the files in `<COPY>`.
