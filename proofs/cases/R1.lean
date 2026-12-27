import Rules.R1
open WayIn

/-! One case a line: way, own key, account stage, machine stage, machines/<name>.json, saved
settings, keys/. `R1.sh` says what each word stands for. -/

def names : List (String × Line) :=
  [("own", .key 0), ("other", .key 1), ("third", .key 2), ("junk", .unusable)]

def lines (text : String) : Option (List Line) :=
  if text.isEmpty then some [] else (text.splitOn ",").mapM (names.lookup ·)

/-- `-` for no file, else keyOnlySsh and the keys: `on:own,other`, `off:own` or `unset:own`. -/
def settings (text : String) : Option (Option Settings) :=
  match text.splitOn ":" with
  | ["-"] => some none
  | [keyOnly, keys] => do
    let keys ← lines keys
    let keyOnly ← [("on", some true), ("off", some false), ("unset", none)].lookup keyOnly
    return some { keyOnly, keys }
  | _ => none

def run (line : String) : Option String := do
  let [way, own, account, machine, file, saved, keys] := line.trimAscii.toString.splitOn " " | none
  let way ← [("all", Way.all), ("account", .account), ("machine", .machine), ("stage", .machine)].lookup way
  let mac : Mac := {
    own := ← [("own", some 0), ("no-own", none)].lookup own
    accountDone := ← [("done", true), ("todo", false)].lookup account
    machine := ← [("todo", Last.none), ("here", .here false true), ("here-changed", .here true true),
      ("elsewhere", .elsewhere false true), ("elsewhere-changed", .elsewhere true true),
      ("stopped-here", .here false false), ("stopped-here-changed", .here true false),
      ("stopped-elsewhere", .elsewhere false false),
      ("stopped-elsewhere-changed", .elsewhere true false)].lookup machine
    file := ← settings file
    saved := ← settings saved
    keyFiles := ← if keys == "-" then some [] else (keys.splitOn "/").mapM lines
    passwordOn := true
    authorized := [] }
  let (after, finished) := setup way 0 mac
  let ends := if finished then "finished" else "stopped"
  let password := if after.passwordOn then "password on" else "password off"
  let name (line : Line) := ((names.find? (·.2 == line)).map (·.1)).getD "?"
  return s!"{ends}; {password}; keys {",".intercalate (after.authorized.map name)}"

def main : IO Unit := do
  let input ← IO.getStdin
  repeat
    let line ← input.getLine
    if line.isEmpty then break
    IO.println ((run line).getD "unreadable case")
