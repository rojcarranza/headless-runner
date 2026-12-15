# Keeping work running while you use another account

Infinitary starts work whenever the new user is signed in, including while another user is at the screen (Infinitary's `docs/helper.md`, "In the background").
runner-up and the nightly run in that same signed-in session.

- Use **Switch User** to reach your own account.
  Never **Log Out** of the new user: that stops its work until the next restart signs it back in.
- `./verify.sh`, run over SSH while you are in another account, reports that another user is at the screen and that runner-up and the simulator service still answer for the new user.
  Its GitHub sign-in line asks from the new user's signed-in session, where runner-up runs: gh keeps its sign-in in the login keychain, which macOS does not open to an SSH session.
- Unproven: iOS simulator UI tests may stall while another user has the screen.
  If the check above shows that, the nightly needs the new user at the screen.
