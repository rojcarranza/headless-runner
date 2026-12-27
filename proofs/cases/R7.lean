import Rules.R7
open Password

/-! One case a line: stages, how the password is given, Remote Login, Homebrew, keys/, password.
`R7.sh` says what each word stands for. -/

/-- The order `setup.sh` runs its stages in. -/
def everyStage : List Stage :=
  [.account, .other "retire-no-mistakes", .machine, .other "claude-code", .other "cargo-path",
    .other "skills", .xcode, .other "runner-up", .other "github", .other "projects",
    .other "idle-sweep", .restart]

def passwords : List (String × String) :=
  [("plain", "sentinel-password-9f3"), ("spaces", "  two  spaces 9f3 "),
    ("quotes", "it's \"9f3\" $HOME \\n %s"), ("dash", "-n -e 9f3"), ("accents", "pässwörd-9f3")]

def holds (password text : String) : Bool := (text.splitOn password).length > 1

def answer (line : String) : Option String := do
  let [stages, _given, login, brew, keys, password] :=
    line.trimAscii.toString.splitOn " " | none
  let stages ← match stages with
    | "all" => some everyStage
    | "no-restart" => some everyStage.dropLast
    | name => (everyStage.find? (·.name == name)).map ([·])
  let password ← passwords.lookup password
  let mac : Mac := {
    remoteLogin := ← [("login-on", true), ("login-off", false)].lookup login
    homebrew := ← [("brew", true), ("no-brew", false)].lookup brew
    otherKey := ← [("other-key", true), ("no-key", false)].lookup keys }
  let run := setup mac password stages
  let clean (seen : Bool) := if seen then "hold the password" else "clean"
  let lines := run.commandLines.any fun (program, args) => holds password (" ".intercalate (program :: args))
  let files := run.files.any (holds password ·.text)
  let inputs := (run.commands.filter (·.input == password ++ "\n")).length
  let given := run.commands.filter (·.environment.contains password)
  let names := given.map fun command => if command.program == "bash" then command.args.headD "" else command.program ++ ".sh"
  return s!"{if run.finished then "finished" else "stopped"}; command lines {clean lines}; files {clean files}; sudo {inputs}; environment {" ".intercalate names}"

def main : IO Unit := do
  let input ← IO.getStdin
  repeat
    let line ← input.getLine
    if line.isEmpty then break
    IO.println ((answer line).getD "unreadable case")
