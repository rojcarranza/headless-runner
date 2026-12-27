/-!
R7: The account password stays in memory for one run: it is never written to a file or put on a
command line.

Covers `setup.sh` and the stages it hands the password: `stages/account.sh`, `stages/machine.sh`,
`stages/xcode.sh` and `stages/restart.sh`, with `lib/common.sh` and `lib/config.sh`. A run is the
commands it starts and the files it writes, each worked out from the password. The rule is that the
command lines and the files come out the same whatever the password is, so nothing of it is in them.
-/

namespace Password

/-- One command: its command line, which every user of the Mac can read, and what only the command
itself gets, by environment or on standard input. -/
structure Command where
  program : String
  args : List String
  environment : List String := []
  input : String := ""

structure File where
  name : String
  text : String

structure Run where
  commands : List Command := []
  files : List File := []
  finished : Bool := true

/-- What the Mac has when the run starts, where it decides which commands get the password. -/
structure Mac where
  remoteLogin : Bool
  homebrew : Bool
  /-- `keys/` holds another computer's key. -/
  otherKey : Bool

inductive Stage where
  | account | machine | xcode | restart
  /-- A stage that needs no password. -/
  | other (name : String)

def Stage.name : Stage → String
  | .account => "account" | .machine => "machine" | .xcode => "xcode" | .restart => "restart"
  | .other name => name

/-- `sudo -S` reads the password from standard input. -/
def sudo (password : String) (args : List String) : Command :=
  { program := "sudo", args := ["-S", "-p", ""] ++ args, input := password ++ "\n" }

/-- One of headless's steps, which finds the password in its environment. -/
def headless (password : String) (step : String) (args : List String := []) : Command :=
  { program := step, args := "config" :: args, environment := [password] }

/-- What headless reads to reach the Mac: it names the variable and never holds its value. -/
def headlessEnv : File :=
  { name := "headless.env", text := "PASSWORD_REF=cmd:printf '%s' \"$HR_PASSWORD\"" }

def accountStage (mac : Mac) (password : String) : Run :=
  { commands := sudo password ["-v"] ::
      if mac.remoteLogin then [] else [sudo password ["systemsetup", "-setremotelogin", "on"]]
    files := if mac.otherKey then [{ name := ".zprofile", text := "export DEV_HOME" }] else []
    finished := mac.otherKey }

def machineStage (mac : Mac) (password : String) : Run :=
  if mac.otherKey then
    { commands := (if mac.homebrew then [] else [sudo password ["-v"]]) ++
        [headless password "connect", headless password "admin", headless password "apply",
          headless password "tailscale", headless password "tailscale" ["--wait"]]
      files := [{ name := "settings.json", text := "keyOnlySsh" }, headlessEnv,
        { name := "machine-from", text := "the checkout" }] }
  else { finished := false }

def xcodeStage (password : String) : Run :=
  { commands := [sudo password ["xcode-select", "-s", "/Applications/Xcode.app/Contents/Developer"],
      sudo password ["xcodebuild", "-license", "accept"],
      sudo password ["xcodebuild", "-runFirstLaunch"]] }

def restartStage (password : String) : Run :=
  { commands := [sudo password ["/bin/sh", "-c", "/sbin/shutdown -r now"]]
    files := [{ name := "com.headless-runner.verify.plist", text := "verify.sh --after-restart" }] }

def Stage.run (mac : Mac) (password : String) : Stage → Run
  | .account => accountStage mac password
  | .machine => machineStage mac password
  | .xcode => xcodeStage password
  | .restart => restartStage password
  | .other _ => {}

/-- `setup.sh` starts a stage as a command of its own, with the password in its environment only
when the stage needs it. -/
def start (password : String) (stage : Stage) : Command :=
  { program := "bash", args := [stage.name]
    environment := match stage with | .other _ => [] | _ => [password] }

/-- The stages one after the other, up to the first that stops. -/
def setup (mac : Mac) (password : String) : List Stage → Run
  | [] => {}
  | stage :: later =>
    let one := stage.run mac password
    let rest := if one.finished then setup mac password later else { finished := false }
    { commands := start password stage :: one.commands ++ rest.commands
      files := one.files ++ rest.files
      finished := rest.finished }

def Run.commandLines (run : Run) : List (String × List String) :=
  run.commands.map fun command => (command.program, command.args)

/-- What is left for others to read: every command line and every file. -/
def Run.readable (run : Run) : List (String × List String) × List File :=
  (run.commandLines, run.files)

theorem stage_same (mac : Mac) (stage : Stage) (one two : String) :
    (stage.run mac one).commandLines = (stage.run mac two).commandLines ∧
      (stage.run mac one).files = (stage.run mac two).files ∧
      (stage.run mac one).finished = (stage.run mac two).finished := by
  obtain ⟨remoteLogin, homebrew, otherKey⟩ := mac
  cases stage <;> cases remoteLogin <;> cases homebrew <;> cases otherKey <;> exact ⟨rfl, rfl, rfl⟩

theorem setup_same (mac : Mac) (one two : String) (stages : List Stage) :
    (setup mac one stages).commandLines = (setup mac two stages).commandLines ∧
      (setup mac one stages).files = (setup mac two stages).files := by
  induction stages with
  | nil => exact ⟨rfl, rfl⟩
  | cons stage later same =>
    obtain ⟨lines, files, finished⟩ := stage_same mac stage one two
    obtain ⟨laterLines, laterFiles⟩ := same
    unfold Run.commandLines at lines laterLines
    simp only [setup, Run.commandLines, List.map_cons, List.map_append, lines, files, finished]
    cases (stage.run mac two).finished
    · exact ⟨rfl, rfl⟩
    · simp only [ite_true, laterLines, laterFiles]
      exact ⟨rfl, trivial⟩

/-- The password does reach the commands that need it, so the rule is not kept by losing it. -/
example : (setup ⟨true, false, true⟩ "secret" [.machine]).commands.any
    (fun command => command.environment.contains "secret") = true := by decide

end Password

open Password in
/-- For any two passwords, any stages and any state of the Mac, a run shows the same command lines
and writes the same files. -/
theorem R7 (mac : Mac) (stages : List Stage) (one two : String) :
    (setup mac one stages).readable = (setup mac two stages).readable := by
  obtain ⟨lines, files⟩ := setup_same mac one two stages
  simp only [Run.readable, lines, files]
