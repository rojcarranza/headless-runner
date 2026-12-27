/-!
R1: Setting up never turns password sign-in over SSH off unless another computer's key can get in.

Covers the way from `setup.sh` through the account and machine stages to the settings headless
applies: `setup.sh`, `stages/account.sh`, `stages/machine.sh`, `lib/config.sh`, `lib/way-in.sh`,
`lib/common.sh` and `machine/machine.nix`. A public key is a number here; two keys are the same key
when their numbers are equal.
-/

namespace WayIn

/-- One line where a public key is expected. `unusable` is text sshd lets nobody in with. -/
inductive Line where
  | key (number : Nat)
  | unusable
deriving DecidableEq

/-- What headless applies: `keyOnlySsh`, which it reads as true when it is left out, and `sshKeys`. -/
structure Settings where
  keyOnly : Option Bool
  keys : List Line

def Settings.passwordOff (s : Settings) : Bool := s.keyOnly != some false

/-- Where the Mac took its `machine/` folder from last, if it ever did: from the copy of the scripts
that runs now, or from another one or one nobody can name. `changed` says whether this copy's folder
differs from it, and `done` whether the machine stage is done. -/
inductive Last where
  | none
  | here (changed done : Bool)
  | elsewhere (changed done : Bool)

/-- The machine stage has to run again. -/
def Last.undone : Last → Last
  | .none => .none
  | .here changed _ => .here changed false
  | .elsewhere changed _ => .elsewhere changed false

structure Mac where
  /-- This Mac's own key, once it has one. -/
  own : Option Nat
  /-- The checkout's `machines/<name>.json`. -/
  file : Option Settings
  /-- The settings the machine stage applied last. -/
  saved : Option Settings
  /-- The files in `keys/`, each as its lines. -/
  keyFiles : List (List Line)
  accountDone : Bool
  machine : Last
  /-- Whether SSH takes a password, and the keys it lets in. -/
  passwordOn : Bool
  authorized : List Line

/-- Whether one of the keys is a usable key of another computer. -/
def otherIn (own : Nat) (keys : List Line) : Bool :=
  keys.any fun
    | .key number => number != own
    | .unusable => false

/-- How a run is started. The stage started by itself, without `setup.sh`, is `machine` too. -/
inductive Way where
  | all
  | account
  | machine

/-- The account stage makes the Mac's own key when it has none (`fresh`), and stops when `keys/`
holds no line but the own key. A line that is no usable key still gets past it. -/
def accountStage (fresh : Nat) (mac : Mac) : Option Mac :=
  let own := mac.own.getD fresh
  if mac.keyFiles.flatten.any (· != .key own) then some { mac with own := some own, accountDone := true }
  else none

/-- The settings the machine stage takes: the checkout's file, else the saved ones, else new ones
with the Mac's own key and the first line of each file in `keys/`. -/
def chosen (own : Nat) (mac : Mac) : Settings :=
  match mac.file, mac.saved with
  | some file, _ => file
  | none, some saved => saved
  | none, none => { keyOnly := some true, keys := .key own :: mac.keyFiles.filterMap List.head? }

/-- The machine stage applies settings only when they keep password sign-in on or let another
computer in. Without a key of the Mac's own, headless cannot reach it and applies nothing. -/
def machineStage (mac : Mac) : Option Mac :=
  match mac.own with
  | none => none
  | some own =>
    let settings := chosen own mac
    if settings.passwordOff && !otherIn own settings.keys then none
    else some { mac with
      saved := some settings
      machine := .here false true
      passwordOn := !settings.passwordOff
      authorized := settings.keys }

/-- One run of the scripts, and whether it got to its end. A run that stops leaves what the stages
before the stop did. -/
def setup (way : Way) (fresh : Nat) (mac : Mac) : Mac × Bool :=
  let onMachine (mac : Mac) : Mac × Bool :=
    match machineStage mac with
    | some after => (after, true)
    | none => ({ mac with machine := mac.machine.undone }, false)
  match way with
  | .account =>
    match accountStage fresh mac with
    | some after => (after, true)
    | none => ({ mac with accountDone := false }, false)
  | .machine => onMachine mac
  | .all =>
    match mac.machine with
    | .elsewhere true _ => (mac, false)
    | last =>
      match (if mac.accountDone then some mac else accountStage fresh mac) with
      | none => (mac, false)
      | some ready =>
        match last with
        | .here false true | .elsewhere false true => (ready, true)
        | _ => onMachine ready

/-- Whether a key of another computer gets into this Mac. -/
def Mac.otherGetsIn (mac : Mac) : Prop :=
  ∃ own number, mac.own = some own ∧ .key number ∈ mac.authorized ∧ number ≠ own

theorem otherIn_sound {own : Nat} {keys : List Line} (h : otherIn own keys = true) :
    ∃ number, .key number ∈ keys ∧ number ≠ own := by
  unfold otherIn at h
  obtain ⟨line, inKeys, isOther⟩ := List.any_eq_true.mp h
  cases line with
  | key number => exact ⟨number, inKeys, by simpa using isOther⟩
  | unusable => simp at isOther

theorem machineStage_safe {mac after : Mac} (ran : machineStage mac = some after)
    (off : after.passwordOn = false) : after.otherGetsIn := by
  unfold machineStage at ran
  split at ran
  · simp at ran
  · rename_i own hasOwn
    dsimp only at ran
    split at ran
    · simp at ran
    · rename_i allowed
      cases ran
      have isOff : (chosen own mac).passwordOff = true := by simpa using off
      have other : otherIn own (chosen own mac).keys = true := by simpa [isOff] using allowed
      obtain ⟨number, inKeys, isOther⟩ := otherIn_sound other
      exact ⟨own, number, hasOwn, inKeys, isOther⟩

theorem accountStage_leaves_ssh {fresh : Nat} {mac after : Mac}
    (ran : accountStage fresh mac = some after) : after.passwordOn = mac.passwordOn := by
  unfold accountStage at ran
  dsimp only at ran
  split at ran
  · cases ran; rfl
  · simp at ran

/-- The rule does not hold because nothing ever happens: a fresh Mac with another computer's key in
`keys/` ends with password sign-in off. -/
example :
    let mac : Mac := {
      own := none, file := none, saved := none, keyFiles := [[.key 1]], accountDone := false,
      machine := .none, passwordOn := true, authorized := [] }
    (setup .all 0 mac).1.passwordOn = false ∧ (setup .all 0 mac).2 = true := by decide

end WayIn

open WayIn in
/-- From any state of the Mac and by any way in: if password sign-in was on before the run and is
off after it, another computer's key gets in. -/
theorem R1 (way : Way) (fresh : Nat) (before : Mac)
    (wasOn : before.passwordOn = true) (isOff : (setup way fresh before).1.passwordOn = false) :
    (setup way fresh before).1.otherGetsIn := by
  have onMachine : ∀ mac : Mac, mac.passwordOn = true →
      ∀ result : Mac × Bool,
        result = (match machineStage mac with
          | some after => (after, true)
          | none => ({ mac with machine := mac.machine.undone }, false)) →
        result.1.passwordOn = false → result.1.otherGetsIn := by
    intro mac on result eq off
    split at eq
    · rename_i after ran
      subst eq
      exact machineStage_safe ran off
    · subst eq
      simp [on] at off
  cases way with
  | machine => exact onMachine before wasOn _ rfl isOff
  | account =>
    exfalso
    simp only [setup] at isOff
    split at isOff
    · rename_i after ran
      simp [accountStage_leaves_ssh ran, wasOn] at isOff
    · simp [wasOn] at isOff
  | all =>
    revert isOff
    simp only [setup]
    split
    · intro off; simp [wasOn] at off
    · split
      · intro off; simp [wasOn] at off
      · rename_i ready ran
        have readyOn : ready.passwordOn = true := by
          split at ran
          · cases ran; exact wasOn
          · rw [accountStage_leaves_ssh ran]; exact wasOn
        split
        · intro off; simp [readyOn] at off
        · intro off; simp [readyOn] at off
        · intro off; exact onMachine ready readyOn _ rfl off
