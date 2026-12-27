import Rules.R4
open LastCopy

/-! One case a line: the Mac before the first run, then the runs in order. `R4.sh` says what each
word stands for. -/

def copies : List (String × Nat) := [("A", 1), ("B", 2), ("C", 3)]

/-- The contents of a config folder that holds files of two versions. -/
def mixed : Nat := 0

def start (word : String) : Option Mac :=
  [("new", ⟨none, none, none, none⟩), ("marked-A1", ⟨some (some 1), none, some 1, some 1⟩),
    ("unnamed-1", ⟨some none, none, some 1, some 1⟩), ("stopped-1", ⟨none, none, some 1, some 1⟩)].lookup word

/-- One run, such as `A2:all:finished`: the copy and its version, the way and where it stops. -/
def step (mac : Mac) (word : String) : Option (Mac × String) := do
  let [from_, way, stop] := word.splitOn ":" | none
  let copy ← copies.lookup (from_.take 1).toString
  let folder ← (from_.drop 1).toString.toNat?
  let way ← [("all", Way.all), ("machine", .machine), ("skills", .other), ("stage", .stage)].lookup way
  let left := if mac.folder == some folder then folder else mixed
  let stop ← [("early", Stop.early), ("halfway", .halfway left), ("taken", .taken), ("finished", .finished)].lookup stop
  let (after, ended) := setup { way, copy, folder, stop } mac
  let holds := match after.folder with
    | none => "nothing"
    | some 0 => "mixed"
    | some version => toString version
  return (after, s!"{if ended then "finished" else "stopped"} with {holds}")

def run (line : String) : Option String := do
  let first :: runs := line.trimAscii.toString.splitOn " " | none
  let mut mac ← start first
  let mut answers := []
  for word in runs do
    let (after, answer) ← step mac word
    mac := after
    answers := answers ++ [answer]
  return ", ".intercalate answers

def main : IO Unit := do
  let input ← IO.getStdin
  repeat
    let line ← input.getLine
    if line.isEmpty then break
    IO.println ((run line).getD "unreadable case")
