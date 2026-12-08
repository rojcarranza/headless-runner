# shellcheck shell=bash
# infisical.sh - PraiseLineup's nightly reads the app's ids from Infisical with
# a login of its own: a machine identity (Universal Auth) that can only read,
# kept as two KEY=value lines in the nightly folder, mode 600 (PraiseLineup's
# docs/SECRETS.md, "The nightly's own Infisical login"). The projects stage
# asks for it and verify.sh checks it. Sourced after common.sh.

# The nightly job is given no PL_NIGHTLY_HOME, so its folder is always this one.
NIGHTLY_LOGIN="${HR_NIGHTLY_LOGIN:-$HOME/Library/Application Support/PraiseLineup/nightly/infisical-identity}"
# The names `infisical login --method=universal-auth` reads the two values under.
LOGIN_ID=INFISICAL_UNIVERSAL_AUTH_CLIENT_ID
LOGIN_SECRET=INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET
# PraiseLineup's Infisical project is on the EU cloud; infisical's default is the US one.
INFISICAL_EU=https://eu.infisical.com

# trimmed TEXT: TEXT without leading or trailing blanks, as PraiseLineup strips
# each line of the file it reads.
trimmed() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  printf '%s' "${s%"${s##*[![:space:]]}"}"
}

# login_value FILE KEY: KEY's value in FILE, the last KEY= line winning, as
# PraiseLineup reads it. Shell builtins only: a value never reaches a command line.
login_value() {
  local line value=""
  while IFS= read -r line || [ -n "$line" ]; do
    line="$(trimmed "$line")"
    case "$line" in "$2="*) value="${line#*=}" ;; esac
  done < "$1"
  printf '%s' "$value"
}

# infisical_said OUTPUT: why infisical refused, in its own words. A refused
# machine login puts the reason inside one long line as [message="..."], and
# other refusals in a "Message: ..." line, both ahead of a closing hint that
# names no cause; an error that reached no server (no network) is its error: line.
infisical_said() {
  local line said="" error=""
  while IFS= read -r line; do
    case "$line" in
      *'[message="'*) said="${line#*\[message=\"}"; said="${said%%\"*}" ;;
      "Message: "*) said="${line#Message: }" ;;
      error:*) [ -n "$error" ] || error="$line" ;;
    esac
  done <<< "$1"
  [ -n "$said" ] || said="$error"
  [ -n "$said" ] || said="$(grep -v '^[[:space:]]*$' <<< "$1" | tail -n 1)"
  printf '%s' "${said:-infisical gave no reason}"
}

# infisical_accepts ID SECRET: Infisical trades the login for an access token,
# as the nightly's archive stage does on every run, and the token is dropped.
# The values reach infisical only in its environment, never its command line.
# INFISICAL_SAID then holds Infisical's reason for a refusal.
infisical_accepts() {
  local out rc=0
  # The names are written out: bash takes NAME=value before a command as an
  # assignment only when NAME is literal, and env NAME=value would show it to ps.
  out="$(INFISICAL_DOMAIN="$INFISICAL_EU" INFISICAL_UNIVERSAL_AUTH_CLIENT_ID="$1" INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET="$2" \
    infisical login --method=universal-auth --plain --silent < /dev/null 2>&1)" || rc=$?
  INFISICAL_SAID=""
  [ "$rc" = 0 ] && [ -n "$out" ] && return 0
  INFISICAL_SAID="$(infisical_said "$out")"
  return 1
}

# ask_hidden PROMPT VAR: one line of standard input, the terminal, into VAR, not
# shown as typed; nothing typed leaves VAR empty.
ask_hidden() {
  printf '%s: ' "$1" >&2
  IFS= read -rs "$2" || true
  printf '\n' >&2
}

# ensure_nightly_login: NIGHTLY_LOGIN holds the nightly's own login, mode 600,
# and Infisical accepts it. A Mac without it is asked for the login's two
# values on the terminal, and the file is written only once Infisical accepts
# them. A file Infisical refuses is left as it is, for the person to replace.
ensure_nightly_login() {
  local id="" secret="" tmp tty="${HR_TTY:-/dev/tty}"
  command -v infisical > /dev/null || die "infisical is missing; run bash setup.sh machine first"
  if [ -f "$NIGHTLY_LOGIN" ]; then
    chmod 600 "$NIGHTLY_LOGIN"
    id="$(login_value "$NIGHTLY_LOGIN" "$LOGIN_ID")"
    secret="$(login_value "$NIGHTLY_LOGIN" "$LOGIN_SECRET")"
    [ -n "$id" ] && [ -n "$secret" ] \
      || die "$NIGHTLY_LOGIN needs a $LOGIN_ID= and a $LOGIN_SECRET= line; remove it and run bash setup.sh projects again to be asked for the login"
    infisical_accepts "$id" "$secret" \
      || die "Infisical refused the PraiseLineup nightly's own login in $NIGHTLY_LOGIN ($INFISICAL_SAID). Add a new client secret to its identity in Infisical and put it in the file (PraiseLineup's docs/SECRETS.md), or remove the file and run bash setup.sh projects again to be asked for the login"
    say "Infisical accepts the PraiseLineup nightly's own login in $NIGHTLY_LOGIN"
    return 0
  fi
  say "PraiseLineup's nightly reads the app's ids from Infisical with a login of its own that can only read. Give it one for this Mac:"
  say "  1. in Infisical, open the PraiseLineup project, then Access Control, Machine Identities"
  say "  2. add an identity with the role Viewer, or open the nightly's identity if it is there"
  say "  3. under Universal Auth, press Add Client Secret and name it $HR_NAME"
  say "  4. paste the identity's client id and the new client secret here; neither is shown"
  open_page "$INFISICAL_EU"
  # Asked on the terminal, never on a pipe: with no terminal nobody can answer.
  # It is opened once for both answers, which follow one another on it.
  (: < "$tty") 2> /dev/null || die "no terminal to ask for the nightly's Infisical login on; run bash setup.sh projects in Terminal"
  { ask_hidden "Client id" id; ask_hidden "Client secret" secret; } < "$tty"
  [ -n "$id" ] && [ -n "$secret" ] || die "the client id or client secret was empty; nothing was written. Run bash setup.sh projects again"
  infisical_accepts "$id" "$secret" \
    || die "Infisical refused that client id and client secret ($INFISICAL_SAID); nothing was written. Run bash setup.sh projects again"
  mkdir -p "$(dirname "$NIGHTLY_LOGIN")"
  # mktemp makes the file mode 600 before a value is in it; the rename puts it
  # in place whole, so the nightly never reads half a login.
  tmp="$(mktemp "$(dirname "$NIGHTLY_LOGIN")/.infisical-identity.XXXXXX")"
  printf '%s=%s\n%s=%s\n' "$LOGIN_ID" "$id" "$LOGIN_SECRET" "$secret" > "$tmp"
  chmod 600 "$tmp"
  mv "$tmp" "$NIGHTLY_LOGIN"
  say "the PraiseLineup nightly's own Infisical login is in $NIGHTLY_LOGIN (mode 600), and Infisical accepts it"
}

# link_nightly_login DIR: DIR, a trial nightly's own folder, reads the same login,
# since the nightly looks for it only in its folder (PL_NIGHTLY_HOME).
link_nightly_login() {
  ln -s "$NIGHTLY_LOGIN" "$1/infisical-identity"
}
