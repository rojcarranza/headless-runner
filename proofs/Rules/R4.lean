/-!
R4: Running setup without naming a stage applies a changed `machine/` folder only from the copy that
applied it last.

Covers how a run decides whether the machine stage runs, and what the stage and its stops leave
behind: `setup.sh`, `stages/machine.sh`, `lib/config.sh` and `lib/common.sh`. The Mac applies a
folder when the machine stage takes it into the Mac's own config folder, which headless then reads.
A copy of the scripts is a number, and so are the contents of a `machine/` folder.
-/

namespace LastCopy

structure Mac where
  /-- The mark of a finished machine stage, and the copy it names: none in a mark from before marks
  named one. -/
  mark : Option (Option Nat)
  /-- The copy the scripts wrote down for a stage that has to run again; none while nobody can tell. -/
  record : Option Nat
  /-- The `machine/` the Mac took last. -/
  folder : Option Nat
  /-- The copy it really came from. No script reads this; the rule is about it. -/
  last : Option Nat

/-- Where the machine stage ends. `halfway` leaves the config folder as it then is, such as with some
files of each copy; `taken` stops at one of headless's steps, after the files are all there. -/
inductive Stop where
  | early
  | halfway (left : Nat)
  | taken
  | finished

/-- How a run is started: setup without a stage, with the machine stage or another one named, or the
machine stage by itself. -/
inductive Way where
  | all
  | machine
  | other
  | stage

/-- One run, from a copy whose `machine/` holds `folder` at that moment. -/
structure Run where
  way : Way
  copy : Nat
  folder : Nat
  stop : Stop

/-- `machine_from` in `lib/config.sh`. -/
def Mac.from (mac : Mac) : Option Nat :=
  match mac.mark with
  | some named => named
  | none => mac.record

/-- `machine_taken`. -/
def Mac.taken (mac : Mac) : Bool := mac.mark.isSome || mac.record.isSome || mac.folder.isSome

/-- `machine_undone`. -/
def Mac.undone (mac : Mac) : Mac := { mac with record := mac.from, mark := none }

/-- The machine stage, with the mark `setup.sh` leaves when it finishes. -/
def machineStage (run : Run) (mac : Mac) : Mac × Bool :=
  match run.stop with
  | .early => (mac, false)
  | .halfway left => ({ mark := none, record := none, folder := some left, last := some run.copy }, false)
  | .taken =>
    ({ mark := none, record := some run.copy, folder := some run.folder, last := some run.copy }, false)
  | .finished =>
    ({ mark := match run.way with
        | .stage => none
        | _ => some (some run.copy)
       record := some run.copy, folder := some run.folder, last := some run.copy }, true)

/-- One run of the scripts, and whether it got to its end. -/
def setup (run : Run) (mac : Mac) : Mac × Bool :=
  match run.way with
  | .other => (mac, true)
  | .stage => machineStage run mac
  | .machine => machineStage run mac.undone
  | .all =>
    if mac.taken && mac.folder != some run.folder then
      if mac.from == some run.copy then machineStage run mac.undone else (mac, false)
    else if mac.mark.isSome then (mac, true)
    else machineStage run mac

/-- Every state runs of these scripts lead to, in any order, from any copy, stopped anywhere. The
first run meets a new Mac or one an earlier version set up: no record yet, and a mark that tells the
truth when it names a copy. -/
inductive Reached : Mac → Prop where
  | start (mac : Mac) (noRecord : mac.record = none)
      (honest : ∀ copy, mac.mark = some (some copy) → mac.last = some copy) : Reached mac
  | next {mac : Mac} (run : Run) (reached : Reached mac) : Reached (setup run mac).1

/-- A copy the scripts name is the one the folder came from. -/
def Mac.Honest (mac : Mac) : Prop := ∀ copy, mac.from = some copy → mac.last = some copy

theorem undone_honest {mac : Mac} (honest : mac.Honest) : mac.undone.Honest := honest

theorem machineStage_honest (run : Run) {mac : Mac} (honest : mac.Honest) :
    (machineStage run mac).1.Honest := by
  unfold machineStage
  split
  · exact honest
  · intro copy named; simp [Mac.from] at named
  · intro copy named; simpa [Mac.from] using named
  · intro copy named
    cases way : run.way <;> simpa [Mac.from, way] using named

theorem reached_honest {mac : Mac} (reached : Reached mac) : mac.Honest := by
  induction reached with
  | start mac noRecord honest =>
    intro copy named
    cases mark : mac.mark with
    | none => simp [Mac.from, mark, noRecord] at named
    | some name => exact honest copy (by simpa [Mac.from, mark] using named)
  | next run _ honest =>
    unfold setup
    split
    · exact honest
    · exact machineStage_honest run honest
    · exact machineStage_honest run (undone_honest honest)
    · split
      · split
        · exact machineStage_honest run (undone_honest honest)
        · exact honest
      · split
        · exact honest
        · exact machineStage_honest run honest

/-- The rule does not hold because nothing is ever applied: a copy whose `machine/` changed after it
set the Mac up applies the change, also when a run in between stopped at one of headless's steps. -/
example :
    let new : Mac := { mark := none, record := none, folder := none, last := none }
    let first := (setup ⟨.all, 1, 1, .finished⟩ new).1
    let stopped := (setup ⟨.all, 1, 2, .taken⟩ first).1
    (setup ⟨.all, 1, 2, .finished⟩ first).1.folder = some 2 ∧
      (setup ⟨.all, 1, 3, .finished⟩ stopped).1.folder = some 3 := by decide

end LastCopy

open LastCopy in
/-- After any runs, in any order, from any copies and stopped anywhere: when a run without a stage
named takes a `machine/` that differs from the one the Mac has, it runs from the copy that one came
from. -/
theorem R4 {mac : Mac} (reached : Reached mac) (run : Run) (unnamed : run.way = .all)
    (has : mac.folder.isSome) (changed : mac.folder ≠ some run.folder)
    (applied : (setup run mac).1.folder ≠ mac.folder) : mac.last = some run.copy := by
  have isTaken : mac.taken = true := by simp [Mac.taken, has]
  have differs : (mac.folder != some run.folder) = true := by simpa using changed
  simp only [setup, unnamed, isTaken, differs, Bool.and_self, ite_true] at applied
  split at applied
  · rename_i named
    exact reached_honest reached run.copy (by simpa using named)
  · exact absurd rfl applied
