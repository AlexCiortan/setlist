#!/usr/bin/env bash
# setlist-delivery-lib.sh - the ONE definition of hook-layer ownership, sourced
# by every delivery script that can touch core.hooksPath.
#
# WHY THIS FILE EXISTS AS A FILE. Without the displacement guard, a retrofit
# onto a husky project would move core.hooksPath with no warning and no
# refusal, switching the existing hook layer off, secret scanning included.
# A rule with more than one reader that is written more than once drifts,
# so the rule lives HERE and both readers (stamp.sh and refresh-instance.sh)
# source it. One definition, and the behavioural corpus that proves both
# readers agree is the delivery matrix (cells 1.6/2.6) beside the suite
# refresh block: the same fixture shapes driven through both delivery paths.
#
# CONTRACT. The caller defines GITHOOKS_SRC (the directory holding the shipped
# git-hook files) before calling hooks_layer_is_ours. Sourcing this file from a
# tree where it is missing must be a HARD failure in the caller: a guard that
# silently fails to load is a guard that silently stops guarding.
#
# THE READER FAMILY. stamp, unstamp and refresh read repository output through
# the reader block of the hook library, loaded here alone (SLH_READERS_ONLY set to the $$ of this shell), so
# the library locale and git settings stay out of them. Missing is the same hard
# failure: a reader that did not load is a reader that splits names again.
__slh_lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: a plugin tree without templates/git-hooks leaves this path unresolved, and the test below falls back to the fixed refusal
# shellcheck disable=SC2034  # read by the library guard
SLH_READERS_ONLY=$$
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$__slh_lib" ] && . "$__slh_lib"; unset SLH_READERS_ONLY
# WITH NO LIBRARY THERE IS NO PRINTER, so this line is fixed text and names no value.
[ "$(type -t slh_git_z)" = function ] || { printf '%s\n' "setlist-delivery-lib.sh: [ST-PLUGIN-TREE-INCOMPLETE] the reader family did not load from the hook library of the plugin tree (templates/git-hooks/setlist-hook-lib.sh)." "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again." >&2; return 1; }

# A VALUE AN INSTANCE CARRIES, PRINTED BY ITS KIND. The stamp and the
# refresh print instance paths, recorded values, file names and settings strings in their reports and
# refusals; each goes through the printer of the hook library (slh_line) under the byte locale, in a
# subshell so the locale of the caller stays as it was. A plain value prints its own bytes:
#   path    a path in a sentence: printable ASCII as it stands, anything else as %p (quoted whole, every
#           byte outside the path set replaced with ?; a newline among them is replaced too)
#   name    a name in a list joined by blanks: %p, the same newline rule, so a plain name stands as it is
#   quoted  a name the sentence quotes: %n
#   short   a name in a list cut at 80: printable ASCII cut at 80, anything else as %n
#   text    free text: %t, every control, C1, direction and line control gone, a newline read as a blank
setlist_shown() { # setlist_shown <path|name|quoted|short|text> <value> -> the value bounded by its kind
  ( LC_ALL=C
    case "$1" in
      path) if [[ "$2" != *[!\ -~]* ]]; then printf '%s' "$2"; exit 0; fi; slh_line '%p' "${2//$'\n'/$'\r'}" ;;
      name) slh_line '%p' "${2//$'\n'/$'\r'}" ;;
      quoted) slh_line '%n' "$2" ;;
      short) if [[ "$2" != *[!\ -~]* ]]; then printf '%s' "${2:0:80}"; exit 0; fi; slh_line '%n' "$2" ;;
      *) slh_line '%t' "$2" ;;
    esac
    printf '%s' "$SLH_LINE" )
}
# setlist_named_command <name> <command> <words> -> the command with the name at each {}, where a shell reads the name
# as one plain word (letters, digits and . _ / + = @ -, no leading -); for any other name the words, which carry no
# command. A name git accepts for a branch may hold ; and $( ), and a Next line is copied into a shell.
setlist_named_command() {
  if ( LC_ALL=C; [[ -n "$1" && "$1" != -* && "$1" != *[!A-Za-z0-9._/+=@-]* ]] ); then printf '%s' "${2//\{\}/$1}"; else printf '%s' "$3"; fi
}
# setlist_json_shown <kind> <prefix> <json array of strings> -> each string on its own line after the prefix,
# bounded by the kind; the array is read by index, so a newline inside a string never splits it.
setlist_json_shown() {
  local n i=0 v
  n="$(jq -r 'length' <<< "$3" 2>/dev/null)" || n=0
  [[ "$n" =~ ^[0-9]+$ ]] || n=0
  while [ "$i" -lt "$n" ]; do
    v="$(jq -r --argjson i "$i" '.[$i] | tostring' <<< "$3" 2>/dev/null)" || v=""
    printf '%s%s\n' "$2" "$(setlist_shown "$1" "$v")"
    i=$((i + 1))
  done
}

# A CONTROL CHARACTER IS READ AS BYTES, WHATEVER THE LOCALE. What the POSIX cntrl class
# matches depends on the locale of the caller and on its C library. Under C, which is what Git Bash
# runs with no LANG set, it holds the ASCII controls only, so the two bytes of a C1 control (U+0080 to
# U+009F, c2 80 to c2 9f) pass. Under en_US.UTF-8 on macOS (bash 3.2) it holds C1 and also the
# format characters: U+202E and U+00AD and U+200B match, U+2028, U+00A0, U+FEFF and U+0100 do not.
# This matches, as bytes under LC_ALL=C saved and restored as refresh-instance.sh does at its version
# refusal: C0 (0x01 to 0x1F), DEL (0x7F), the two-byte C1 sequences, and the direction and line
# controls U+200E, U+200F, U+2028, U+2029, U+202A to U+202E and U+2066 to U+2069. A lone byte 0x80 to 0x9F that does not follow c2 is NOT matched: in
# UTF-8 it is the second or third byte of an ordinary character (c4 80 is A with a macron, e2 82 ac
# the euro sign), so matching it would refuse plain text.
# WHICH LIST IS WHOSE. ctl_bytes is the list of every caller that reads a path or a record already
# written (the remove reads it for the paths and record keys an older stamp wrote), unchanged so that
# nothing a release stamped is refused at its removal. answer_ctl_bytes, below, is for the answers of
# the stamp only: ctl_bytes plus U+061C, which makes it the list the text bound of
# templates/git-hooks/setlist-hook-lib.sh (slh_line, kind text) removes; those two lists move together.
ctl_bytes() { # ctl_bytes <value> -> 0 when it carries a C0 byte, DEL, a C1 control or a direction or line control
  local __cs="${LC_ALL+1}" __cv="${LC_ALL-}" __r=1 __c
  __c="$(printf '\001\002\003\004\005\006\007\010\011\012\013\014\015\016\017\020\021\022\023\024\025\026\027\030\031\032\033\034\035\036\037\177')"
  LC_ALL=C
  case "$1" in
    *$'\342\200'[$'\216'$'\217'$'\250'$'\251'$'\252'-$'\256']*|*$'\342\201'[$'\246'-$'\251']*|*["$__c"]*|*$'\302'[$'\200'-$'\237']*) __r=0 ;;
  esac
  if [[ -n "$__cs" ]]; then LC_ALL="$__cv"; else unset LC_ALL; fi
  return "$__r"
}
answer_ctl_bytes() { # answer_ctl_bytes <value> -> 0 when ctl_bytes matches or the value carries U+061C (bytes d8 9c)
  ctl_bytes "$1" && return 0
  local __cs="${LC_ALL+1}" __cv="${LC_ALL-}" __r=1
  LC_ALL=C
  case "$1" in *$'\330\234'*) __r=0 ;; esac
  if [[ -n "$__cs" ]]; then LC_ALL="$__cv"; else unset LC_ALL; fi
  return "$__r"
}

# DECIDED BY WHAT IS THERE, NOT BY WHAT IT IS CALLED, AND
# "THERE" MEANS WHAT EXECUTES.
#
# Reading `case ... in ""|".githooks")` would treat the NAME .githooks
# as proof the layer belongs to Setlist. `grep -q setlist-hook-lib.sh`
# repeats the same defect one level down: it treats the MENTION of the
# name of our library anywhere in a file as proof the file is ours, and an
# ordinary shellcheck-exclusion line (`grep -v setlist-hook-lib.sh`) in a
# repo that vendors its hooks defeats it: the project gitleaks-style
# pre-commit would be claimed as ours and overwritten.
#
# So the question is now POSITIONAL: a file is ours when it is byte-identical
# to a shipped hook, or when a SETLIST ARTIFACT (setlist-hook-lib.sh or
# trunk-audit.sh, the two things a stamped hook exists to run) appears where
# the shell would LOAD or EXECUTE it. A rule that knew only a source target
# and a standalone path word would read our OWN pre-push as foreign, because
# pre-push resolves the library with BOTH candidates on one
# `for cand in "A" "B"; do` line, and every upgrade of an armed instance
# would dead-end. The loading shapes, drawn from every shipped version of
# the hooks rather than from the current one:
#   - a source target:      . path/setlist-hook-lib.sh   source ...
#   - a standalone word:    "$X/trunk-audit.sh" \        (multi-line resolvers)
#   - a one-line resolver:  for cand in "..A" "..B"; do  (quoted candidates)
#   - an exec position:     bash "$AUDIT" / exec ...     (matched via resolver)
# A name appearing as DATA in the argument list of another command (grep -v, echo,
# an ls-files pipeline) still belongs to nobody, and comment lines are stripped
# before the question is asked at all.
# OWNERSHIP IS A SET OF BYTES, NOT A GRAMMAR. Every text-based reading of
# "does this file load our artifact" breaks: each widening admits argument
# data (bash lint.sh --skip trunk-audit.sh; a usage string; diff arguments;
# a project script that happens to be NAMED trunk-audit.sh), and each
# tightening refuses our own hooks (a one-line resolver; a variable load; a
# trailing comment). That is the trap of the session-gate parsers, which
# this repository froze for exactly this reason. So the question is
# no longer textual. A hook file is OURS when its content hash is in the
# set of bytes this project has ever shipped for templates/git-hooks/ (every
# historical blob, listed below), or when it is byte-identical to the current
# shipped file. Nothing else is ours: an operator-ADJUSTED copy refuses with
# the file named, a backup discipline, and SETLIST_ADOPT_HOOKSPATH=1 as the
# one-step deliberate escape, because a refusal with an escape is a decision
# point while a text guess in either direction is a displaced secret scanner
# or a dead-ended upgrade. The suite asserts this list SUPERSET-MATCHES the
# repository history whenever it runs where history is visible, so a hook
# edit that forgets the list goes red in the same commit.
#
# Regenerate with:
#   git rev-list --all -- templates/git-hooks/ | while read c; do
#     git ls-tree "$c" -- templates/git-hooks/ | awk "{print \$3}"; done | sort -u
#
# AND UNION THE RESULT WITH WHAT IS ALREADY HERE; never replace it. The
# recipe reads the reachable history of THIS repository, and three
# entries in this list are no longer reachable objects here: git cat-file -t
# says missing for each of them. Whatever pruned them from this clone did not
# prune them from an operator instance, which may still carry those exact
# bytes in .githooks/. The suite requires this list to SUPERSET the history it
# can see, so an extra entry costs nothing, while a dropped one refuses a hook
# that really is ours, which is the failure the content-hash design exists to
# avoid.
KNOWN_SETLIST_HOOK_BLOBS="
  94bf5d67c6df88da47e12e1457d9a1db85ac0cfe
  aad703d4b3f5fdb491aa85483a61ae749da95804
  dedb100d09985dfacae09f61f066127b5225cfc5
  1711a9d2d35a53d100b40907e2283030b8d22d75
  0035eb7b431a76c5e2644bb6223c5e6a6d79282a
  8728a50c4499eac99c608f717ab38977d4b8510e
  fe1ac1b4f2f7bb53cebd06b3b87d3bbc824df8c6
  45b57591926fa8eb0e6165f75c3733ddee95d252
  bae17fa546bc384dacb68baa9c3eb9727aea3703
  ef805feacaa58500240e90c2701a8debff677d5e
  ae21854e111241fc6dc56b25eabe3ceb7f6ce375
  9f57718f13b2fcd6432e4d4c1a4ddab45556c22d
  d7381c95c406364a9c2ca16491cd8d64fc8e1bb3
  adea026bcdbdc44f681b9dbee431b390a91d4d14
  966aad06468e4bf6980fd2444c8d34bb449d3a64
  b736bc9c7df0c914ce7e04b3bbeb734e6f01ba99
  961244dc603dd0786a3bb71dd5f71e147605dae3
  ac32ff31f63c6cfd3dc696d969684e9c4f49e607
  ce84dbe6b22d980494fecb97eb5faa1ac645b42a
  d70df2651079759c1256ad65f7b227f50ff4230b
  a5ebd8edc2b09d5b559c1f35a8398ce283b394eb
  8ad85ef8a51465487fe97229911ce9c387b9a834
  4447bb8f7c8e98dd74f4d5f0c24db1dcf5debc7c
  7b0dfe42797842fda6373afbed6db4643b854d0e
  162f6fba7419f27d08eb601c2b74750358f477fb
  e31cb90064b470c623d903766216e3cbcf2ea6a8
  f8c94e9f86c4b0b004686f7e77b2521d1ae0d085
  4ea5c8c09c5d228a02b18db8ae708b153438cb24
  394608a69d0b49a600f115c0d23f5949055c27a5
  a5409cff0319174787889366fda427d00d36d9d1
  18ebf073df6a44a7c37189fcda09f637eda341b1
  9fdff7a2eeae36b5f249715e2e24bcabca23d36b
  d39b5bd0f97639cb6ab9b56b83f2dbb4017bce72
  3c409fb70e638aaef4eab137e0dc6e5c8a3a1df9
  055b87ce0a1a4b869f3a83596ced5fd23d18ea3d
  13b86ff4a380a986ab85f2118d6b94dc4781cb77
  332021700a5609fe1fc77e5d4f300c1e00c0ba84
  f5efab9a871fac922b28a14212dc21e2ef852466
  3a63a09d47c5d7521df21d3c0d2b12e34741e7dd
  d10341c93b23afe8a40293ea268fd426fc63c737
  0b9008a5a9a99f56d82dedff89d7552d5e4c01f8
  12edbe6c43903dcd4e3b039318607718767bfefa
  150dfe9b8f71e292db4b376eb466c6377bdeb06b
  190a9d3238480d2610df5deb49b22176c63c57e8
  1f3ba7f43ca976c0745a01ccd490ede9883c8230
  325ee01dd49cd3774fee57dc350fb1a0790e958f
  548facdc175da19ad759f6587232a8fc43cb8b34
  559b888cefb188bc15327ec347f5d602085815d1
  6b7b698e361d09c28f3b1c01e0bce35117f62c7c
  77586ed949398cc96beac38a5f58e923c7ea6801
  83fba43ea08cbc2d17124653773a8ff3e29f20f7
  b8516f7f298b57eb1f3a501c58b8d584f5eaead3
  604e2df8e3e312ed3c29989c72afdce9ec78a7f5
  4e64547f79a4a70c5093e3e542dba26f5d7e7325
  b585923532edfffee7e7912863524d61e28d31a9
  c6435acaf6f4fa7f8c40b1e6d7d6a61ea8e16cf5
  626cef5fcb43d9206a7099749dfc2c9df1d71ca5
  9d9a51aea2c29bb757959433316ac8deb909adcb
  00c7f4b6af14b5af6805292e212e52d2857e21f0
  0326524f01f9623f18697f70786caa7a1c6ef72a
  06fd04c5d37ad3090db54f0f70b42606eab403f6
  08984561d53358607871714a18929b9899d1d2c2
  08d608fb8f98fb55dc5dd14fc4c817c3dfeb7865
  0bf5eb5046e001fa172a6518f26aebada88f3142
  0d9d144c5e35cfab30da797553c9f62d134f3569
  10651bbabacc4f869df2bf33c6bf88c5be491678
  117dd0618c2049e012f39d5562c0c0562fabe975
  134105639ec9f5ca5220eb7865c2910b07c83110
  15579621fbdb1f087dccb9829e511c96c52310b2
  155ba1aede1ad27d2cd3cb1e9e19227b11bd6446
  1578dd280f57509d9725b8e6e08622cc95f3d312
  191a4c4fc8c55ab70eca3640995a7389ff6874c8
  1f142dfa602dac08d671a4f060de2c08acd06679
  1f3bdb65e7bc5631149becc4fb3275b0baa12205
  21854101f1f3b45dbee79a63ca056f3b646a5382
  218c69bab893c2cc0ddbff50b024a6d84b01f15f
  232238199c974f0934baa2a75fb5354c9c126400
  24e971f9a02e09cecf953e058261433005b5c48f
  273d972c024696cda2bb8b9e4d09e4c7cbbd093e
  2c4ab2f0645ab31d774e45d835b50ae10770465a
  2fa342875311a7c729c29c97391d7b088500e29d
  2fecc00b5aab7389b166297d2f2bad021f0e9b44
  38cb4ab923026d28cec8a6fd255130d79b2798df
  3a0d87886446a91ca25c65b203f0dca3cbb2f997
  3ae334d46d650e475321ca45c238e4d0ccfb9ce2
  3b1b9f3cc6b28c8c489e5ef5638c4d2d1c192c2e
  3c28085106a28d0f702f38e1085ea2171e75ac2e
  3c68959d4408ada8e6b11915c2dba8571f6d0e98
  3d93c09e2ef84b402bd12b0db41d11edee33fcec
  3e8b104037d5041f9c5f2a0b6eb7251fed9180bf
  40404ed202ece2281ff503e7a97752b7c5a43361
  443f190847f3e906100ada460377abf9279e8dfa
  459a60000bb4aa524fc03e85a39e64bb4165bb66
  49707cc9e749bfb13c14156e41844b538d649d79
  50dbdc7e9e3e394a789fa1893beac6b6c6749ff3
  511bedb9c0b76a263906e87d1df30b08e597756e
  52894d17c6b98c0090361eb1a088c48b13b2250d
  58c265ee69e75527019f54ab1100bf0f005af29a
  59dde9ae182a6e9bc418a84915e8bf28e124a3e6
  5c3fb0c539909ce0957b1022ce72c08cadc20dfa
  63d48b8ef0e5b8f83ba4714f4c55e66e9971d6c0
  666703b0e9620d97576b6fd89ef5f0fe494a4516
  67150e0772a046bd4d576519f9ec63a436d18506
  686a664c39aead88732229faae7ed4b94965a6ec
  6bbc4fb628212d67d16a96c42833badd14a58a69
  6d6ff3c1879ab83ecf6f4923403efb4e6357c300
  6dfa99b6db2ebc84e90cfce2afd7a258b35ad365
  72400713d8b2d983dca18cd429584d264feedaf1
  72c493c4efc0fff1ada3e08994ba66045586bed6
  7452be7e8886ff87d11ddf5976d8a78c5fef6c6e
  74e89b10b1267a9121259efc74a8bb8cae68a49b
  78fa9bfb0c6993bfe099c79f59695a906e5088bd
  7c161edbda2ed06b3947e71d1f10580d89cc0542
  8033cecd2c5ef2d71d93c91290355a01b98baf40
  8143b3e141e2fea8fc05e670fe390ff489739afd
  841b73d955c54f7b07738cf5b609d124d6e019e4
  863b17e62981998e133aefd56c6a502b2cf22893
  8724f49175ab23a5c4564ec8805f5b368c49c812
  87e0c147ab413a6448675703d4a16b9e7fc7436a
  882f00bd4a43b26999cdb2c172a593cce029e12b
  88a0bee7cd7b87e16919b757f9459d66e1d77801
  902229d77767631fd1d0480bf13e87ae6e6bec34
  915b1a2d52011913e1d0382b545db753910b8c56
  9478cd01ac826ca76eba7cc5d70d5d757e2b90eb
  9688b068204336deb362544f1ada4ccd97295797
  9874a864da96911453f6a93bd6b68c96d7759904
  9a036eb59bafbb3419ae203a65747d5e75687f3f
  9af7847c3fab1034a8448bf02f803dc40ea715ad
  9b92bb74a1e712a3fcc84ecde53f808ce93e9d3e
  9bf822374121fa9691448fe78713edc85853e075
  9c4fe54859c172a3f9c22e0052187313681e2514
  a1fdc709d53f51bc549aebfa20c435bf89a992ae
  a27427b748837ddb1afd57310b55a37ee7fc6b03
  a2e27865122d2e95c1c234eeb18db5f906a0f341
  a685d66fa27bdc811a1a9a399b1a24bcb1fd75cc
  a7f29237e44d8ac94c5d50ecedd4b437fb6b07b4
  ae7005fcb67218805f0b3204021262338a2f5e1c
  b22af64dbce051cc9fa11e216fd42a0c3458be35
  b3e4d0098bbd1a7c05d336ca0740fbfd460d5e84
  b69e19d89648cce6e40050630fcb74b8ae5dfe73
  b9356dbdb37071944f58d32509e049cc840d2539
  bb2e630f7fe856259c4779f5149a16791a1ad4e9
  bd61d21baed1260515f98e3b00af4a2aa26fa107
  bf0955f4140fd09d4bd0611e84fd1f18a225d6c5
  c2b8593fc2548511903ba64d6f8ce0ba79aaaf84
  c633f8baa92c3f7fc8fcc3cb6f566e35e7e78696
  c6b2dbec9542bba38d4c6a150a9358588dd4ed9f
  c7093ce9e66780cb69f8c44ac229a92c7f4b7235
  c980712cb1ab00df02c36736bd68c9f191dc8436
  ce7a2f074dc8b06ee77d7e2607d3595af6f06062
  d0357a24dc6281d9150c904ff788cee0858997cb
  d0539d590e452562410b26c14c6d3cc619183b94
  d0fd22df8dfc82737eaf2ba5a290c09e4b921ba9
  d3f69a7afad4d4cd3e03e8956d25fadfd8b9ea3d
  d507ce481b3fca755da5358aa2e6f1c1287aa414
  d930c85033173606994956cf5781a622c6e59e0a
  de7d0187ab42e1ab8125b071557f777e62a37aeb
  df0dc2c3aeb08fbd155992636f523a3b2af4b4ad
  e50312637551d5617c1371b56cb5888d2aefd31c
  e50e5f813157b6b00f62c9442ac8ce12249c0716
  e5869e22fcc64af7364ab2364956554578f010a1
  e7a86d35fca1b4fddf4e2e192ef49103d2b98672
  e907efc7c876072dfc4af360c0ff55d763fcc493
  ea1dfa3d5af6cb28c8af1c597e59cdfb0c99a7e6
  eac8743342281e4edfe17be7052e713f28f405c2
  eb4cc6430f7326c33cb04ea353370843272629dd
  efa609a541ca0889abe8d5cadd995fffe6308f82
  f0952180586961a397d6d462f3a54f69444572ee
  f101f2b99cb562255d6c5d0d5a8f663298af55a4
  f25dad71966c52ca7f42f2082659ab93c330999b
  f27ff542c1e8df519551694f5d369ef592df171a
  f3efaa77bbfae2f5c36e89d127bd98520f0c40bf
  f458bc15090e880a4795ec8502077cecd84f151b
  f87c78c62f2a925a3ac52adabf740d5d061aba60
  fb240463618c7b16025c217e75b833437f6c8512
  ff4f271211b2cc4f4f104198552277f77e458916
  ff54ee3f1de169584ad16713ba79cf561c5d8d66
  38ab0ea94e84a885aebbe412e310075dccca22a7
  8e5002d0abf0e57ddc66e79566c5202af8065b89
  9f58ecd6a4f431d65a6f6b507d839ae2e8b1176e
  eb2ff8b574b0cf2cf6ab1449ce6ae9567bb7edb6
  09d6e9720b384879313e6b7b052965838c7e80eb
  5a183dec5d123ef0b053260e9b8d4fbd8481b6f5
  4033dd347ccee9168c739dd47557e2b5b583ed16
  ee4083e2746f18e126434a5c5fe5775d5fa51b30
  9cc50367296a77e761dbc5d7c0b76fb30f84c4d8
  46e1af28886d4d7a89d46521a3cd71ba19997d07
  7f6da3adf84fb206389387032be1c7d8861f929f
  25b4c2d97d1bd9af418b58a5ace6b88ed03912aa
  d7cb6dbbdfc00c93fd916c9ca31538155aecca11
  be3c9ead63aca1cb8cd8d91f782e7a2464216cd9
  3d138757464b22c758fb2c08b17d83f056575371
  445757f6da45ca0e784ba1ed038fab0a94165d21
  fb3550810f7b5770a2b5614da8e5ade351f0d5fb
  8ee352eb9e029c2521b1f7c7f98b8396981742d8
  19f1365441d4feb6b9d5079ee71d08be4dbfbab5
  bef71edc4db4d18312522b957798a644288534cf
  c5b41a643e30f076fd2654838ea5f4cccefaf5da
  7e8a6e2265854b4ac5b8d9d1115f0db733c279f1
  030acf95e2f9dff0d9352c853bc22ffa27acdc1c
  f14224d1f9069f07804a50c8c0d155bfa38ae631
  1e2e09c6014cfe3ee8bee2d63dd4c101dbafa13d
  e8dad104c475b6001ab2a2028f07085d6a93fc85
  72ad1ed72b011f5ad1632614f511075de54c7896
  24d25d49a0d248f1ff9d4b184ae1e72ae3cae4c7
  28acc3c260bd660de50dd75fe843419ddf84faa3
  be34ff02cefe5b3aa0ccad3c0a794631ad0f1df1
  303250f9bdf787e59884aadf3d0e38755f08418a
  91419f86ef761b9b370c66166a11617010c38aa6
  5b04c5ebd733610cc631f0797ecf11cb30589b31
  43c4cff9041510a7617840fdfecdb76bea3e8bb9
  40197796929112d4332da60d63d2b8b7e0613397
  0e830fb931e198b5c7e141bb7167482b308754b8
  2d1b0ff7078777852e86c986405eeb0d8740b4c4
  bd31fdca398c8c62eeb321b6ebfebc0dfbcee1d9
  9b9804a073a7ac8d5aa271367ea67bb1aefeec1c
  eec47151fb20b1107c40523e4d13fbdb0ca7409f
  8b347adadefb16d98c06b034a75147faad5152b8
  470035fc4b7b6b1c1d4d6ccfd3a83824803d89ab
  4d58b62275f01904dd00842fb6be6c9850913325
  b39bf09131f1e41f3ff33cb321250a94390d04a8
  f5a3a739f5ed81b0b950b3af7baab7d2939ca62a
  a2fded7b58851a27c6671113bf8d232738fefd71
  3a56f3d883b2a7a99fbdd9413bbcb6aac73ecc98
  204a2d1fe8c02f19229bad6429c8f1ffd2606f70
  3bdd4b357856686210926bbf9a65d70a1737bc3b
  581a044fe563314c3ba89bdc62c04fa548af3120
  712ab6ab968688233d8e3bf83e36a9b98a6e9e33
  75bf723b089b1015db49751c4a6be50af54abe8b
  964db962ed345c09ae4991ef1b0253673ad74dcd
  ea90291b3c4f266bca7bd73dd1649cf193fe0f0c
  eeff1b1bb6293e7c74d1646db89a7103d0b0e2e2
  fb6a7e604acf2467940b17c042bee441f5155eae
  28cf15b8ae2906a4d4eaa79fc7b76f7f7b2b376f
  8afad3868cd52c3e05b8fed8044aa1c282c0174a
  5a3ea400228cf9d31ad77a8450077dc5d57293e1
  c5d05694b21470fc06330c6b0daf7b0097d198f2
  ceb935e4b15a637dd732b5b3abf4db7108842ea5
  8ba3edf9e75fcabefc3c4aba6cf60bdbc46ab552
  ee9ce807924a3ad5a1a02399d2fab05ca63b310e
  56e90ec577af735a4137a5a8a649561b3689da81
  e5afaf4e1a06574a11a29139b27e349282f6bef8
  59b7bc76fffe2c82abd35e0a401d7fedc0235048
  d14c948ebd11beb5d1b813f954f4b79d6b54cdd1
  011ea8b8405f4d75817930bbcfb99397f7104894
  da9b8131a1ed032c15214180233b37f1f277971c
  7fe4d3cd999fff504a0a165ebc7a4ff53abef46e
  26b5f2a6a6ae2397d11bf6ba25612fed5c706d05
  a43c21628c527e1ae5b7c97f9016d69ba0501531
  fa061ef4a6c2c7c430e2987618726ead97fbea5e
  101ebfd2f8fd890248a6e6aee3f422717ff36758
  e00603c649170acf437d3ae08fa2c7ffa7f13199
  7006d42801503ddfca1dcd92a2b5d9dd7f4bab7b
  84e83b0c5c6c418c294236614301d6dc4d390efa
  55c640e4731f9c45dc20b313f99f0ab0a205274e
  617952ac1159c099ecade607dc591883c857cd21
  1b691bde896a44cf39a1122e722a66d870f5796d
  36fc76ed427b77587ef717d62804cfe89154072f
  8d9f5baecbe0750f1f7766ba26a95c335d1bc65a
  c9d32b51ee4a68a2b9010057f55a21b2a5a75a19
  2bddb307e7b15c3d82f3755488e194233236c8e9
  e63ffb92b14ef7da6a4b313d4e37298dc08a93fe
  92de43f9d4d6ee2a1a73e9bb5e91a4056d03b777
  e1627749a411862e184f19af2dd555f0dcd37e31
  b45ad4a724db4e718c5d9eae9d629c563747ac6d
  cf93851f5416462a9ba88548be7f064d647d2278
  d3fc6a1b1061ad1f52fc2af52a026d1570fb2be8
  f04e2dc991ad436a66a43ceb4543d1db8878b827
  336f8b60ede07bc3d1e25c151164267620232136
  c4dbdc0839d3112773a7a4061a55f754ec1a0001
  a6f00c3b9a3354049e82760ddd2d0c3b3c58b87f
  a8c3503f36308aa17e9081137088eec79d2f3404
  ea03234444b5fe6db79d50d04dfe4701945c02de
  672d6fd3d69bb70f1624c29a0bc3b6e569da274e
  3beab551951072f08978a2d704e4860aa9a7d9ee
  18464bb1793be34320f4608312de6bbb21cdd08e
  06618d3821d3e83fb2e1cb948339f264a1a6e271
  d0f82a245ccb1864290f2bed6ac44c4ccb43e5ab
  44b37310930f843de27a9cb6f6a5cfd0f3dca64a
  351a75f3e9533a4b5824ac33ef016387d0843121
  95d9a7b2ea0fd1a0f25f40a109d939ed57635406
  0936de6f0ce15aea7181e4422b53e61347e02061
  cd0b0973196d14d9acfeb11a1024d9a4e22ed5f4
  de5bab9658a4ea77c76794c228f908ef4fd5579c
  077b7051f1488d96b1a13a730f96189388dcadc3
  120265345176d174fde3f7855569900cc011b46a
  3331b9d4950b4fd239799b8d637aa6cfc065d872
  cd8ba1ef9c11febcd7ff84581e384adb2b53be6f
  22fdee02221c3c44b17a592ec6e05ae3ce68d3d2
  cef0bc0b496b446b1a7801375bf80265cb5fc797
  cdfd87ccdc6180ef8f9d1308f78530045bfa70aa
  830bfcc013959ad3096b91461c0ac2210e62d710
  ecb184d0dff9ade55191278897c55089ccf4b852
  2d609d2949db6536e44040b2ab7db60725d7785f
  5b01bd8693f8d77b3012327f2822cf795803e1e9
  c0fb4250f669c9aa3696208ef69699fef6ea08d0
  04fd190a3c9b1019563a5e4cbc0cbcd931c9e222
  59757c6db9c1c0d3eb110c8dcce91fe2e21ccc32
  33a41255ce97e5cd98e730823fa026f2bd0431f6
  6f2d3a087692879118451562b42926d7817f228f
  50cb1bf2fb84bda274df55c0280fe30fb7a78e9a
  fa0fdec043ac9e7b872ab5d8b721c8311fc98861
  3843d3996c529e256f489459a4ff952cbdc9e124
  f64a1e5c9131361b9fbdeb8696d7884cd50f1d42
  072be72cb8e6b92f0c7b2e9d68de86dd00af091d
  20b237373b74f9ced378b0b02b43e25d0d795d61
  827902a2aa80c9ba69e363837bdcf7d14ffbb99e
  e9eb1fd5f090b1e3b970bcf2a31f5082cfa9ea80
  49b48e12ba560a9c825507ac6cd1b5c171134714
  c6614db99e8684822660fe396fbcbbf8fbd59368
  4ab6da2d673b1bd73c9172c3a7425e808cebc5d8
  98488f277ec5c894e8eb943254568fedb6807742
  45778cffe31352dc0be7b7d022cba27db14e76b2
  0f3870e83338a4c7921a38b3c7411a7a96b0419f
  b3715464f9a4b72b6c3787ca6e15aa9bbf9b818e
  8f2390f91d8c8921465ee2041564caaecf11990a
  91e0afc1f7aa104bfdb8390cb8ebb77c217da0df
  0b3d5823ee1683550c9d69089c58eaa0c9e52fc5
  ad0eaac17cca83c6c6a34396b2cac0a2815e5026
  adde08aecd85ef1ef54339df2e577b322a9c56b6
  d006803412e846e831721a597432cf75f8ee526f
  92a6aa56b6b49a439a5c7060809a5da97c392786
  ee07407dd3610f03745484570bf01a0298a00da7
  20fe4d94dc01a77ea05073440b445adfcd3c9403
  28131dc8b951d2a77ae6412315c73b2871c48452
  e9a739b79547b1711e623ee379e7e996c078ce4d
  eea7f79f0b77be1d6ad3bf8622abcf1c99768ec2
  237c296ab8b396ce39033c0cbcd8b94ee3b19eb9
  07b59aaae11b6769152b59a89ae0d354c9f50d6b
  8bdf5e3a031d0f0181c9fe68d1d9322558ac9637
  ae2e68ce4830fe61e72ccca743149ba648a681e3
  6125e1c9a25e00752de4c416fcc5181c9538809d
  5bd5328a9c4a32de39f145857edb672f4eedbbdd
  0b8ac8ac5ad4f0c23e6d5d6d2401ac588efd783b
  7303a80525195150653980a71c693463407a8145
  6beb31126b712f39d578b379415af9a91d2c9a81
  a58a9530f4290cedb456aaf3bf422193ac8b6237
  0162be3836c30d20fcd9cfc67c90ffb5c676a949
  903abc5f995999185be9841f1fc1b4098a685c76
  62dbd79a3bd3053ba8cbeb3de5330b9fce6a622b
  48d5a8dfa92399220fb75f37d966c820d65df525
  89ca1ee6cc3976430f58f2f628ca4349c0132943
  bed19ced39508fa186a3c0d634531fdeae1ab3ae
  16310a74387c9003c7c26ed40d392ef3aa040809
  66c33088f90f6371f7124179e019f05524e38a2a
  043f30e7bdbd425376402e85ac3da0e1fe539ea7
  dbbf8a63734ae425accb20caf384c0b3081fec49
  6f7ccb02bc42c4dc87da05d7e6028db01cff1424
  48b59091ee97c9b8c27888f79222099351352ec1
  6de1e22985f8cc39f342251373dee29daba5e95d
  e894cc2dd4240a70dfdbfd43ec051dbcfa77c112
  a29bba136d3d266612ccb11b82f24a6ccd6bec0f
  9452f0fefaa37073bfcc0865c93d513ea0a49cc1
  989bc4aba85e93beba275444514556fc7b90974e
  6a4d44ddf3eb466f4b1e7809f3eb57909d706893
  0b300b894128fade60c64201261d170a018fad86
  4207a6c436b61a69bdcedf153eb0b91c56b7d842
  b895ce68d9ed231709e857afd1d2620f76f31a56
   bf6d53316aaa18af87cb7e350badc3beadad05bc
   6ba067280cfb9ef2cc142cee1d95e29485e166cd
   4b70ac2de9b211b1962401bef2ba76d72ef8806d
   4ecc8a99b1ccda1c15134d8466c394c6b774be3b
   28a3ce6658a977a17e28e3a015c56a6b8e7bffb0
  f08701e24d7feda07f6e6e5a9d612d6b61ecbdf6
  2bdf90a07075a025fe8d337aa55896ad3bfdd356
  b18d78be83ca9247d098ef863e6d465a43c45f9d
  7cf4a08b3ddb2e357503787a24f951703f462dd6
  31cc76e94387d3a8f36381635b46339b33ad4c2d
  fb18698672bbe60d5fbdce4835ea879f8bbbfc99
  ad115fbaa51feceeb2a1caecb3ff4467d6ddaefc
  42a72816ccede86d6f7b1c102a07f08465bba915
  d1ba940c9b61ec409f83271d47b92b8a6e9ad539
  105baafe9457067872829f4a02a267947b1a3320
  161c519eabf9946b674ea47a02dce2af619418c0
  490c696035299956031daf89e8489a462a5635f3
  5540b456c7c913f831642b7ad22d3ef70466ee7a
  deae9f4acd17299706af7492f1e2459be127ec22
  4654a6a5438b2f47912112f3f26a4fcca85d0c81
  c3edc2ce09ea9fa2d3ba07c7fd85f78653e5f8ed
  e5315ae063328898804145928dc806eeaac419bd
  fd2dbd8598a5385045820031df61bc1301cea0e7
  1a3100d15236f7cfe998a6126e33f96bbe9b0de1
  1cf1f5996ad4d618188bfedcaa0244ba109aac38
  5308bccaa590de38dd10b831f18e17193793a96c
  53621878f4cb5de8bc7100e03f959ff6886b2f80
  541cc4caf9c64d3864870421eadfbcb491c122f1
  74ad46d2d03ec6716522b08aa442d1aabc11ccd8
  75cbf850b7984c1f4800f850a626af2624c7b41a
  aa227faa2d32d05c86f87c9f2300bed2628982e0
  affc0872277999bf6d28baccdf465d185c4f5ba9
  dee33ea7c871f8ff02290578a093ebf3d5050245
  ea1c76fc00d5322f00eddf0ccf72fb0a305cbf2a
  fecb31b95082f7539390f6489a0c76734d16497c
  9b25dea8a96fec1026e2cad7d6239518ba7117ed
  b2bd88249dd9025c00355df3d9cb55799bb4eec4
  5733b7f04cac5ef3041c2d4f64ea1a842b0a05a1
  760b45eda310c7e2e16d5ece472874d16eff9dca
  b0506358110478881109c2325c4d14cec3a398ac
  35331d64a54ea3e1e96729f698d6be63a13d2ae6
"

# THE STOP NO LINE ANSWERED FOR, told apart by what stopped: a signal, a step that writes, or a tool. The caller prints
# its own name first. The shell prints it, with no tool, and each value is cut by the bound of the hook library.
setlist_stop_say() { # setlist_stop_say <status> <last command> <signal or empty>
  if [[ -n "$3" ]]; then printf 'stopped by the signal %s: what it had done by then stands, and nothing was committed.\nNext: run the same command again to finish.\n' "$(slh_bound name "$3")" >&2; return 0; fi
  case "$2" in
    cp|mv|rm|ln|mkdir|rmdir|chmod|mktemp|printf|echo) printf '[ST-WRITE-FAILED] a step that writes failed (%s, status %s), so it stopped there: what it had done by then stands, and nothing was committed.\nNext: run df -h . and ls -ld . to see the free space and the permissions, then run the same command again.\n' "$(slh_bound name "$2")" "$(slh_bound name "$1")" >&2 ;;
    *) printf '[ST-TOOL-MISSING] a command this script runs failed (%s, status %s), so it stopped there: what it had done by then stands, and nothing was committed.\nNext: run git --version, jq --version, echo x | awk 1 and echo x | grep x to see which tool fails, and df -h . for the free space, then run the same command again.\n' "$(slh_bound name "$2")" "$(slh_bound name "$1")" >&2 ;;
  esac
}
# GIT, PROBED BY OUTPUT: it names the empty blob in any directory, a repository or not. A git that fails, or that
# prints nothing at status 0, is told here once, so no later answer of it is read as a fact about the project.
setlist_git_works() { # 0 when git runs and answers
  local i; i="$(git hash-object -t blob --stdin </dev/null 2>/dev/null)" && [[ "$i" =~ ^[0-9a-f]{40,64}$ ]]
}
# THE HASH IS COMPUTED, NEVER ASKED OF GIT.
# `git hash-object` inherits the repository context of the CALLER: inside a
# --object-format=sha256 repo it returns 64-hex values that can never match a
# SHA-1 list, and a repo with clean filters (git-crypt, lfs) hashes the
# FILTERED bytes, so the same file would get opposite verdicts depending on the
# operator cwd. A git blob id is just sha1("blob <len>\0" + bytes), so it
# is computed here from the real bytes of the file with no git, no repo discovery,
# no filters and no locale: same file, same answer, from any directory.
setlist_hook_blob_is_known() { # setlist_hook_blob_is_known <file> -> 0 when the content hash is a shipped Setlist hook
  local f="$1" size b
  [[ -f "$f" && -r "$f" ]] || return 1
  size="$(wc -c < "$f" 2>/dev/null)" || return 1
  size="${size//[[:space:]]/}"
  [[ "$size" =~ ^[0-9]+$ ]] || return 1
  if command -v shasum >/dev/null 2>&1; then
    b="$({ printf 'blob %s\0' "$size"; cat "$f"; } | shasum -a 1 2>/dev/null | awk '{print $1}')"
  elif command -v sha1sum >/dev/null 2>&1; then
    b="$({ printf 'blob %s\0' "$size"; cat "$f"; } | sha1sum 2>/dev/null | awk '{print $1}')"
  else
    return 1
  fi
  [[ "$b" =~ ^[0-9a-f]{40}$ ]] || return 1
  case "$KNOWN_SETLIST_HOOK_BLOBS" in *"$b"*) return 0 ;; esac
  # A CRLF working copy of our own bytes is still our own bytes: the git
  # eol=crlf / core.autocrlf rewrites the checkout, so the raw hash misses.
  # Retry against the content with CRLF folded to LF. The fold strips a CR
  # only at END OF LINE, never a lone mid-line CR, because a lone CR is an
  # ordinary shell word character (`--cached\r` is a different, broken
  # argument) and `tr -d` would squash it, letting a behaviourally-different
  # hook whose secret scan is dead hash as ours. Line-ending-only
  # normalization cannot change what a hook does. -U: without it the grep Git
  # for Windows ships drops the CR before matching, so on Windows, where this
  # retry exists for, it would never run.
  if LC_ALL=C grep -qU $'\r' "$f" 2>/dev/null; then
    local nsize nb
    nsize="$(awk '{ sub(/\r$/, ""); print }' "$f" | wc -c)"; nsize="${nsize//[[:space:]]/}"
    if command -v shasum >/dev/null 2>&1; then
      nb="$({ printf 'blob %s\0' "$nsize"; awk '{ sub(/\r$/, ""); print }' "$f"; } | shasum -a 1 2>/dev/null | awk '{print $1}')"
    else
      nb="$({ printf 'blob %s\0' "$nsize"; awk '{ sub(/\r$/, ""); print }' "$f"; } | sha1sum 2>/dev/null | awk '{print $1}')"
    fi
    case "$KNOWN_SETLIST_HOOK_BLOBS" in *"$nb"*) return 0 ;; esac
  fi
  return 1
}

hooks_layer_is_ours() { # hooks_layer_is_ours <dir> -> 0 when nothing foreign runs there
  local d="$1" f base
  [[ -d "$d" ]] || return 0
  # A directory the guard CANNOT LIST is not a directory it may vouch for:
  # with chmod 000 on a site-owned hooks dir the glob fails, the loop never
  # runs, and a LIVE foreign layer would read as ours.
  # The unresolvable-spelling rule, one level down: cannot see means refuse.
  [[ -r "$d" && -x "$d" ]] || return 1
  for f in "$d"/*; do
    # Only what git would actually RUN can be a control that gets displaced.
    # Git looks hooks up by EXACT, dot-free names (githooks(5): pre-commit,
    # pre-push, commit-msg, ...), so a basename containing a dot is never a
    # hook: that one fact of the git contract itself excludes the .sample files a
    # fresh `git init` leaves behind (executable on most platforms), our own
    # .setlist-backup leavings from a previous refresh, and the library file
    # itself (setlist-hook-lib.sh), which is sourced by hooks and run by
    # nothing. Without the exclusion an upgraded instance carrying an older
    # library would read as foreign and every upgrade would dead-end. A
    # non-executable file is likewise not a layer: git skips it in silence.
    [[ -f "$f" && -x "$f" ]] || continue
    base="${f##*/}"
    case "$base" in *.*) continue ;; esac
    # Ours if byte-identical to the current shipped file, or if its content
    # hash is a blob this project ever shipped (any version, unmodified, of the
    # stamp). An adjusted copy is deliberately NOT ours: it refuses with the
    # file named and the SETLIST_ADOPT_HOOKSPATH=1 escape.
    [[ -f "$GITHOOKS_SRC/$base" ]] && cmp -s "$GITHOOKS_SRC/$base" "$f" && continue
    setlist_hook_blob_is_known "$f" && continue
    return 1
  done
  return 0
}

# foreign_hookspath <repo-dir> -> prints the location a foreign hook layer runs
# from, or nothing when there is nothing to displace. Two cases, because git
# runs hooks from two places and arming Setlist silences both:
#
#   - core.hooksPath SET: git runs that directory; setting it to .githooks
#     replaces it. Resolution is the rule git itself uses (relative against the top of
#     the working tree, absolute as given) and the configured VALUE is printed.
#   - core.hooksPath UNSET: git runs $GIT_DIR/hooks, which is where
#     `pre-commit install` and `lefthook install` wire themselves (both leave
#     hooksPath unset; pre-commit refuses to install when it is configured). Setting
#     hooksPath makes git ignore that directory ENTIRELY, so unset-but-occupied
#     is a displacement case: returning early on unset would skip exactly
#     the wiring of the two most common tools. The
#     default directory path is printed.
# THE VALUE IS RESOLVED THE WAY GIT RESOLVES IT. git
# expands a tilde in core.hooksPath and runs the layer there; treating the
# value as repo-relative would build <repo>/~/.githooks, find nothing, and
# silently displace the layer README promises to refuse, with report mode
# calling the setting unset. So the guard
# asks GIT for the resolved value (`--type=path` performs the native git tilde
# expansion), falls back to expanding `~` itself where an older git lacks the
# flag, and strips trailing slashes before comparing. What is PRINTED stays
# the configured spelling, because messages should name what the operator can
# see in `git config`.
# A RELATIVE value is resolved by git against the TOP OF THE WORKING TREE,
# not against whatever directory the instance argument names: reading
# <instance>/<value> for an instance in a subdirectory would find nothing and
# silently displace the real repository layer. The manual fallback expands
# `~/` but not `~user/`, which git also honours; a value this function cannot
# resolve is printed as EMPTY, and the caller treats unresolvable as FOREIGN,
# because a guard that cannot see a layer must refuse rather than assume it
# is not there.
# setlist_path_abs <path>: rc 0 for an absolute path. Under MSYS or Cygwin git answers a path in
# its own drive spelling (C:/...), a tilde expanded or an absolute value stored, and that is
# absolute too there; elsewhere C:/x is a relative path, as it always was.
setlist_path_abs() { case "$1" in /*) return 0 ;; [A-Za-z]:/*) case "${OSTYPE:-}" in msys*|cygwin*) return 0 ;; esac ;; esac; return 1; }
setlist_resolve_hookspath() { # setlist_resolve_hookspath <repo> <raw-value> -> the directory git would use, or empty for UNRESOLVABLE
  local repo="$1" hp="$2" dir top
  top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: outside a work tree the instance path itself is the only anchor and is used below
  [[ -n "$top" ]] || top="$repo"
  dir="$(git -C "$repo" config --type=path --get core.hooksPath 2>/dev/null || true)" # fail-open-ok: an older git without --type=path yields empty and the manual expansion below covers the tilde
  if [[ -z "$dir" ]]; then
    dir="$hp"
    # shellcheck disable=SC2088  # the quoted tilde is DELIBERATE: this branch matches the literal spelling git stores in config and expands it by hand, precisely because nothing here should rely on shell tilde expansion
    case "$dir" in
      "~") dir="$HOME" ;;
      "~/"*) dir="$HOME/${dir#"~/"}" ;;
      "~"*) printf ''; return 0 ;;
    esac
  fi
  setlist_path_abs "$dir" || dir="$top/$dir"
  while [[ "$dir" == *"//"* ]]; do dir="${dir//\/\///}"; done
  while [[ "$dir" == *"/./"* ]]; do dir="${dir//\/.\///}"; done
  [[ "$dir" == */. ]] && dir="${dir%/.}"
  while [[ "$dir" == */ && "$dir" != "/" ]]; do dir="${dir%/}"; done
  printf '%s' "$dir"
}

# hooks_layer_foreign_entries <dir> -> the basenames the ownership test would
# refuse on, one per line, so a refusal can NAME what it is protecting instead
# of gesturing at a directory.
# With z as the second argument each name ends in NUL rather than a newline, for a printer: a name
# carrying a newline is then one name.
hooks_layer_foreign_entries() { # hooks_layer_foreign_entries <dir> [z]
  local d="$1" f base e='\n'
  [[ "${2-}" != z ]] || e='\0'
  [[ -d "$d" ]] || return 0
  if [[ ! -r "$d" || ! -x "$d" ]]; then printf "%s$e" "(directory unreadable)"; return 0; fi
  for f in "$d"/*; do
    [[ -f "$f" && -x "$f" ]] || continue
    base="${f##*/}"
    case "$base" in *.*) continue ;; esac
    [[ -f "$GITHOOKS_SRC/$base" ]] && cmp -s "$GITHOOKS_SRC/$base" "$f" && continue
    setlist_hook_blob_is_known "$f" && continue
    printf "%s$e" "$base"
  done
  return 0
}

# setlist_foreign_names_shown <dir> -> the names hooks_layer_foreign_entries gives, read NUL-delimited and
# each bounded as a name, joined by a blank: the printed form of a list whose decisions read the raw one.
setlist_foreign_names_shown() {
  local n out=""
  while IFS= read -r -d '' n; do
    [[ "$n" == "(directory unreadable)" ]] || n="$(setlist_shown name "$n")"
    out="${out:+$out }$n"
  done < <(hooks_layer_foreign_entries "$1" z)
  printf '%s' "$out"
}

# setlist_active_hooks_dir <repo> -> the directory git actually runs hooks
# from, resolved (set value via the native git resolution; unset means the default
# $GIT_DIR/hooks). Callers that need to NAME what a refusal protects resolve
# through this instead of re-deriving: re-anchoring an instance-relative
# default at the worktree top would name it "unresolvable".
setlist_active_hooks_dir() { # setlist_active_hooks_dir <repo-dir>
  local repo="$1" hp dir
  hp="$(git -C "$repo" config --get core.hooksPath 2>/dev/null || true)" # fail-open-ok: empty falls to the default branch below
  if [[ -n "$hp" ]]; then
    setlist_resolve_hookspath "$repo" "$hp"
    return 0
  fi
  dir="$(git -C "$repo" rev-parse --git-path hooks 2>/dev/null || true)" # fail-open-ok: no repo means no hooks run anywhere
  [[ -n "$dir" ]] || return 0
  case "$dir" in /*) ;; *) dir="$repo/$dir" ;; esac
  printf '%s' "$dir"
}

# setlist_refusal_dir <repo> <printed-value> -> the directory a refusal about
# <printed-value> is protecting. The printed value serves two masters: the
# operator (who sees what git config shows) and the entries listing of the caller
# (which needs a real directory). Resolving the printed value through the
# ACTIVE layer would make a refusal about the arming TARGET list the entries
# of a directory that is ours and print "unresolvable" over files that are
# present and readable.
setlist_refusal_dir() { # setlist_refusal_dir <repo> <printed-value>
  local repo="$1" printed="$2" top
  top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: empty falls through to the generic resolution
  if [[ "$printed" == ".githooks" && -n "$top" && -d "$top/.githooks" ]]; then
    printf '%s' "$top/.githooks"
    return 0
  fi
  if setlist_path_abs "$printed"; then printf '%s' "$printed"; else setlist_resolve_hookspath "$repo" "$printed"; fi
}

# setlist_same_dir <a> <b> -> 0 when both name one directory, through a link or another spelling too
setlist_same_dir() { [[ "$1" == "$2" ]] || [[ -d "$1" && -d "$2" && "$1" -ef "$2" ]]; }

foreign_hookspath() { # foreign_hookspath <repo-dir>
  local repo="$1" hp dir top __hooks_exempt_ok=yes
  hp="$(git -C "$repo" config --get core.hooksPath 2>/dev/null || true)" # fail-open-ok: unreadable yields empty and the DEFAULT directory is then asked instead, so nothing is skipped
  if [[ -n "$hp" ]]; then
    dir="$(setlist_resolve_hookspath "$repo" "$hp")"
    # THE ALREADY-ARMED EXEMPTION. When the
    # resolved directory IS the arming target (<worktree-top>/.githooks),
    # setting core.hooksPath to .githooks changes nothing about what git
    # runs: a foreign commit-msg sitting beside our hooks there KEEPS
    # running, our-named files are replaced WITH BACKUPS and named in the
    # report, and nothing is switched off. Refusing here would tell the operator
    # to move their checks into the directory they are already in, and
    # dead-end every refresh of an armed instance that gains one extra
    # hook (git-lfs install does exactly this). Displacement requires the
    # arm to CHANGE where git looks.
    if [[ -n "$dir" ]]; then
      top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: no work tree means no arming either
      if [[ -n "$top" ]] && setlist_same_dir "$dir" "$top/.githooks"; then
        # ...but only for hooks under names the delivery does NOT touch. A
        # foreign file at pre-commit / pre-merge-commit / pre-push WOULD be
        # replaced by the copy loop, and a control that stops running because
        # we overwrote it is displaced however the config reads (a suite
        # fixture is exactly this). Extra names (commit-msg, the lfs
        # post-checkout family) keep running untouched, so they are exempt.
        # ...and only over a directory the guard can actually LIST: a
        # mode-300 .githooks makes the entries helper print its unreadable
        # placeholder, which matches no delivered name, so the exemption would
        # wave through a layer the ownership test refuses. Blindness voids the
        # exemption the same way it voids ownership.
        [[ -r "$dir" && -x "$dir" ]] || __hooks_exempt_ok=no
        # Each name read whole: a name carrying a newline is one name, never a delivered one.
        local __foreign_delivered
        __foreign_delivered="$(setlist_foreign_delivered "$dir" | grep -v '^(directory unreadable)$' || true)" # fail-open-ok: grep finds no delivered name, the exempt case; an unlistable directory is voided by the line above
        [[ -n "$__foreign_delivered" || "${__hooks_exempt_ok:-yes}" == "no" ]] || return 0
      fi
    fi
    if [[ -z "$dir" ]]; then
      # Unresolvable spelling: the guard cannot look at what git would run, so
      # it cannot claim the layer is ours. Fail CLOSED and name the spelling.
      printf '%s' "$hp"
      return 0
    fi
    # A CONFIGURED directory that is ABSENT is the same blindness one step
    # over: an unmounted volume or a bootstrap-created
    # dir means the guard cannot see what will run when it returns, and
    # vouching for it would repoint the config and destroy the
    # operator value silently. Absent-when-configured fails CLOSED, with
    # ONE exception: when the absent directory IS the
    # arming target (<top>/.githooks), it is ours to create, nothing can run
    # from a directory that does not exist, and refusing would block the exact
    # mkdir that repairs an armed instance whose .githooks was cleaned away.
    # Only the DEFAULT directory may be absent without meaning anything.
    if [[ ! -d "$dir" ]]; then
      top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: no top means the exception cannot apply and the refusal below stands
      if [[ -n "$top" ]] && setlist_same_dir "$dir" "$top/.githooks"; then
        return 0
      fi
      printf '%s' "$hp"
      return 0
    fi
    if ! hooks_layer_is_ours "$dir"; then
      printf '%s' "$hp"
      return 0
    fi
    # The active layer is ours but lives elsewhere: arming still repoints to
    # the target, so the target must be inspected too.
    top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: no top, no arming
    if [[ -n "$top" ]] && ! setlist_same_dir "$dir" "$top/.githooks"; then
      setlist_arming_target_foreign "$repo"
    fi
    return 0
  fi
  dir="$(git -C "$repo" rev-parse --git-path hooks 2>/dev/null || true)" # fail-open-ok: no git or no repo means nothing runs hooks at all, so there is nothing to displace
  [[ -n "$dir" ]] || return 0
  case "$dir" in /*) ;; *) dir="$repo/$dir" ;; esac
  if ! hooks_layer_is_ours "$dir"; then
    printf '%s' "${dir#"$repo"/}"
    return 0
  fi
  setlist_arming_target_foreign "$repo"
  return 0
}

# THE ARMING TARGET IS INSPECTED BEFORE IT IS ARMED. The
# guard asked only what RUNS TODAY (the configured layer, or the default
# directory), never what arming would SWITCH ON: a fresh clone of a project
# that ships a tracked .githooks/ has core.hooksPath unset (config never
# clones), the retrofit kept the pre-commit the project had by collision rule,
# and the run printed ARMED with a foreign hook live as the boundary and any
# dormant extra-name hook (commit-msg) silently activated. Whenever the
# active layer is NOT the target, a populated target containing ANY file that
# is not ours refuses: for delivered names because we would be presenting a
# foreign gate as our boundary, and for extra names because arming would
# switch on hooks that do not run today. This is deliberately stricter than
# the already-armed exemption one function up, where extra-name hooks are
# ALREADY running and arming changes nothing.
# setlist_boundary_dir_unsafe <repo> -> prints a reason when <top>/.githooks
# cannot safely RECEIVE the delivered boundary, or nothing when it can (round
# 11, findings 1 and 5). git resolves core.hooksPath through a symlink, so a
# .githooks that is a symlink to a shared directory would have Setlist write
# its four hook files, a backup and a chmod THROUGH the link, outside the
# repository, replacing same-named files there, while reporting ARMED. A
# dangling symlink is the same class one step over. The boundary must be a
# real directory tracked IN the repository; a symlink of any kind refuses.
setlist_boundary_dir_unsafe() { # setlist_boundary_dir_unsafe <repo>
  local repo="$1" top target
  top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: no work tree means no delivery either
  [[ -n "$top" ]] || return 0
  target="$top/.githooks"
  if [[ -L "$target" ]]; then
    printf 'the boundary directory %s is a SYMLINK (to %s); git would resolve it and Setlist would write the boundary through it. The boundary must be a real directory tracked in the repository. Remove the symlink, or point core.hooksPath at a real .githooks.' "$(setlist_shown path "${target#"$top"/}")" "$(setlist_shown path "$(readlink "$target" 2>/dev/null || echo 'a missing target')")"
  fi
  return 0
}

# setlist_hook_dest_unsafe <path> -> prints a reason when a per-hook
# destination cannot receive our file, or nothing. A
# hook name that is a DIRECTORY makes cp write INTO it (.githooks/pre-commit/
# pre-commit), the -x executability guard passes the directory, and git then
# fatals on every commit while the run reports the hook delivered.
setlist_hook_dest_unsafe() { # setlist_hook_dest_unsafe <dest-path>
  if [[ -d "$1" && ! -L "$1" ]]; then
    printf '%s exists and is a DIRECTORY, so the hook body cannot be written there; git would fail every commit. Remove it, then re-run.' "$(setlist_shown path "$1")"
  fi
  return 0
}

# THE ONE WRITE RULE.
# Every file Setlist writes into an instance outside .githooks/ goes through
# these two functions. The .githooks/ loops keep their own inline
# discipline (dangling links removed with a note, live
# links converted to regular files with a backup), because the boundary job
# is to DELIVER and a refusal there would leave the guarantee layer stale.
# The advisory copies and the stamped tree have no such duty, so for them a
# symlink of ANY kind at, or on the way to, a destination REFUSES: cp and >
# both resolve links, so writing through one lands our bytes at whatever path
# the link chooses, possibly outside the instance entirely, destroying a
# foreign file under a success message: through a symlink at
# .claude/hooks/close-gate.sh, a file outside the instance would become the
# close gate.
#
# setlist_deliver_dest_unsafe <root> <rel-dest> -> prints a reason when the
# destination cannot safely receive a write, or nothing when it can. Checks
# every path component below <root>, not only the final name: a symlinked
# .claude/ or .claude/hooks/ directory redirects the write exactly like a
# symlinked file one level down (the setlist_boundary_dir_unsafe class,
# generalised).
setlist_deliver_dest_unsafe() { # setlist_deliver_dest_unsafe <root> <rel-dest>
  local root="$1" rel="$2" p="$1" rest="$2" comp
  while [[ -n "$rest" ]]; do
    comp="${rest%%/*}"
    if [[ "$comp" == "$rest" ]]; then rest=""; else rest="${rest#*/}"; fi
    [[ -n "$comp" ]] || continue
    p="$p/$comp"
    if [[ -L "$p" ]]; then
      printf '%s is a SYMLINK (to %s); writing through it would land the file at a path this instance does not control, replacing whatever lives there. Nothing was written through it. Remove the link (the linked file is untouched), then re-run.' \
        "$(setlist_shown path "${p#"$root"/}")" "$(setlist_shown path "$(readlink "$p" 2>/dev/null || echo 'a missing target')")"
      return 0
    fi
  done
  if [[ -d "$p" ]]; then
    printf '%s exists and is a DIRECTORY, so the file cannot be written there. Remove it, then re-run.' "$(setlist_shown path "${p#"$root"/}")"
  fi
  return 0
}

# setlist_write_probe <base> <rel-dir> <name> -> "<rel-dir>/<name>|<the error>" when a file of that name
# cannot be created in <base>/<rel-dir>, or nothing when it can. The directories it had to make on the way
# and the file it made are removed again by their exact names, a directory only when empty, so a probe
# that passes or fails leaves the tree as it found it. <base> must exist; a <name> already present is
# not touched and reads as writable, since the caller does not write over it.
setlist_write_probe() { # setlist_write_probe <base> <rel-dir> <name>
  local base="$1" rest="$2" name="$3" d="$1" comp err="" i
  local -a made=()
  while [[ -n "$rest" ]]; do
    comp="${rest%%/*}"
    if [[ "$comp" == "$rest" ]]; then rest=""; else rest="${rest#*/}"; fi
    [[ -n "$comp" ]] || continue
    d="$d/$comp"
    if [[ ! -e "$d" && ! -L "$d" ]]; then
      if ! err="$(mkdir "$d" 2>&1)"; then
        err="${err##*: }"; printf '%s|%s' "${d#"$base"/}" "${err:-it cannot be created}"; d=""; break
      fi
      made+=("$d")
    fi
  done
  if [[ -n "$d" && ! -e "$d/$name" && ! -L "$d/$name" ]]; then
    if err="$( { : > "$d/$name"; } 2>&1 )" && [[ -f "$d/$name" ]]; then
      rm -f -- "$d/$name"
    else
      err="${err##*: }"; printf '%s|%s' "${d#"$base"/}/$name" "${err:-the file was not created}"
    fi
  fi
  for (( i = ${#made[@]} - 1; i >= 0; i-- )); do rmdir -- "${made[$i]}" 2>/dev/null || true; done # fail-open-ok: a directory something else filled since is left, which is what it holds
  return 0
}

# setlist_config_probe <repo> -> "<the error>" when git cannot write the config of this clone, or nothing
# when it can. One entry of a section of its own is written, read back and removed with its section.
setlist_config_probe() { # setlist_config_probe <repo>
  local err
  if ! err="$(git -C "$1" config --local setlist-write-probe.check 1 2>&1)"; then
    printf '%s' "${err:-git config exited non-zero}" | tr '\n' ' '; return 0
  fi
  if [[ "$(git -C "$1" config --local --get setlist-write-probe.check 2>/dev/null)" != 1 ]]; then
    printf 'the entry was written without error but did not read back'
  fi
  git -C "$1" config --local --remove-section setlist-write-probe 2>/dev/null || true # fail-open-ok: a section that was never written is nothing to remove
  return 0
}

# setlist_write_preflight <root> <dest>... -> one line per thing that would stop a write, "<kind>|<text>",
# each path once, and 1 when there is any; nothing printed and 0 when every destination can be written.
# <root> may not exist yet; each <dest> is a path below it. Asked of every destination before the first
# write: a component that is a link (under .githooks/ the last one is replaced by the delivery, never
# written through, so it is not asked there); a component short of the last that exists and is not a
# directory; the last component a directory. Then, only when no link stands on any path, each directory
# written into is asked once whether a file can be created in it (the directories on the way made and
# removed again), under the name of the destination itself when it does not exist yet, so a protected name is
# asked as itself. Kinds: link, file, dir, write.
setlist_write_preflight() { # setlist_write_preflight <root> <dest>...
  local root="$1" base dest rest comp p rel deep last links=0 hits="" seen=$'\n' d n err i j
  local -a pd=() pdeep=() prel=() pn=() asked=()
  shift
  base="$root"
  while [[ ! -d "$base" ]]; do
    if [[ "$base" == */* ]]; then base="${base%/*}"; [[ -n "$base" ]] || base=/; else base=.; fi
  done
  for dest in "$@"; do
    [[ -n "$dest" ]] || continue
    p="$root"; rel=""; rest="$dest"; deep="$base"; last=""
    [[ -d "$root" ]] && deep="$root"
    while [[ -n "$rest" ]]; do
      comp="${rest%%/*}"
      if [[ "$comp" == "$rest" ]]; then rest=""; last=1; else rest="${rest#*/}"; fi
      [[ -n "$comp" ]] || continue
      p="$p/$comp"; rel="${rel:+$rel/}$comp"
      if [[ -L "$p" ]]; then
        if [[ -n "$last" && "$dest" == .githooks/* ]]; then deep=""; break; fi
        if [[ "$seen" != *$'\n'"$rel"$'\n'* ]]; then
          seen="$seen$rel"$'\n'; links=1
          hits="${hits}link|$(setlist_shown path "$rel") is a SYMLINK (to $(setlist_shown path "$(readlink "$p" 2>/dev/null || echo 'a missing target')")); writing through it would land the file at a path this instance does not control, replacing whatever lives there. Nothing was written through it."$'\n'
        fi
        deep=""; break
      fi
      [[ -e "$p" ]] || break
      if [[ -z "$last" && ! -d "$p" ]]; then
        [[ "$seen" == *$'\n'"$rel"$'\n'* ]] || { seen="$seen$rel"$'\n'; hits="${hits}file|$(setlist_shown path "$rel") is a file where this run writes a directory, so nothing can be written below it."$'\n'; }
        deep=""; break
      fi
      if [[ -n "$last" && -d "$p" ]]; then
        [[ "$seen" == *$'\n'"$rel"$'\n'* ]] || { seen="$seen$rel"$'\n'; hits="${hits}dir|$(setlist_shown path "$rel") exists and is a DIRECTORY, so the file cannot be written there."$'\n'; }
        deep=""; break
      fi
      [[ -n "$last" ]] || deep="$p"
    done
    [[ -n "$deep" ]] || continue
    # One probe per directory written into, created on the way where it does not exist yet (and removed
    # again), under the name of the destination itself when that file is not there yet.
    d="$root"; [[ "$dest" != */* ]] || d="$root/${dest%/*}"
    for (( j = 0; j < ${#pd[@]}; j++ )); do [[ "${pd[$j]}" != "$d" ]] || continue 2; done
    n=".setlist-write-probe.$$"; [[ -e "$root/$dest" || -L "$root/$dest" ]] || n="${dest##*/}"
    rel="${d#"$deep"}"; rel="${rel#/}"
    pd+=("$d"); pdeep+=("$deep"); prel+=("$rel"); pn+=("$n")
  done
  if [[ "$links" -eq 0 ]]; then
    # A refusal names the directory that refused, the deepest one that exists, once. The paths are held in
    # arrays, never joined into lines, so a target path carrying a newline stays one path.
    for (( i = 0; i < ${#pd[@]}; i++ )); do
      deep="${pdeep[$i]}"
      for (( j = 0; j < ${#asked[@]}; j++ )); do [[ "${asked[$j]}" != "$deep" ]] || continue 2; done
      err="$(setlist_write_probe "$deep" "${prel[$i]}" "${pn[$i]}")"
      [[ -n "$err" ]] || continue
      asked+=("$deep")
      if [[ "$deep" == "$root" ]]; then rel="the target directory $(setlist_shown path "$root")"
      elif [[ "$deep" == "$root/"* ]]; then rel="$(setlist_shown path "${deep#"$root"/}")"
      else rel="$(setlist_shown path "$deep"), where the target directory is created"; fi
      hits="${hits}write|cannot write in $rel ($(setlist_shown text "${err#*|}"))"$'\n'
    done
  fi
  [[ -n "$hits" ]] || return 0
  printf '%s' "$hits"
  return 1
}

# setlist_git_bool <value> [novalue] -> true, false, or other: the value read as git reads a boolean. A
# setting written with no value at all (the second argument novalue) is true; an empty value, false, no and
# off are false; true, yes and on are true, in any case; a whole number (a sign and a k, m or g after it
# allowed) is false only when it is zero; anything else is no boolean to git, and reads as other.
setlist_git_bool() { # setlist_git_bool <value> [novalue]
  local v
  [[ "${2-}" != novalue ]] || { printf true; return 0; }
  v="$(printf '%s' "$1" | LC_ALL=C tr 'A-Z' 'a-z')"
  case "$v" in
    ''|false|no|off) printf false ;;
    true|yes|on) printf true ;;
    *)
      if [[ "$v" =~ ^[-+]?[0-9]+[kmg]?$ ]]; then
        v="${v%[kmg]}"; v="${v#[-+]}"
        if [[ "$v" =~ ^0+$ ]]; then printf false; else printf true; fi
      else printf other; fi ;;
  esac
  return 0
}

# setlist_config_effective_bool <repo> <setting> -> true, false, other, or unset: the ONE value of <setting>
# git uses in <repo> in this environment (the last one it reads over every scope, includes, the worktree
# file, the command line and the environment), read as a boolean. A value read earlier that does not win is
# never parsed, so its spelling cannot fail the reading. 2 when git could not list the config. <setting> is
# given in lower case, as git lists it.
setlist_config_effective_bool() { # setlist_config_effective_bool <repo> <setting>
  local repo="$1" setting="$2" i e found="" val="" nov=""
  slh_git_z "$repo" config -z --list || return 2
  for (( i = 0; i < ${#SLH_Z[@]}; i++ )); do
    e="${SLH_Z[$i]}"
    if [[ "$e" == "$setting" ]]; then found=1; val=""; nov=novalue
    elif [[ "$e" == "$setting"$'\n'* ]]; then found=1; val="${e#*$'\n'}"; nov=""; fi
  done
  if [[ -z "$found" ]]; then printf unset; return 0; fi
  setlist_git_bool "$val" "$nov"
}

# setlist_names_githooks <repo> <value> -> 0 when <value>, as core.hooksPath, is the .githooks/ of that tree. Read as
# the directory git runs hooks from, not as a spelling: relative to the top, with a leading tilde as git expands it,
# and compared as a directory, or by its normal form where .githooks does not exist. The value is brought to one
# spelling first, whether or not the directory exists: repeated slashes are one, a ./ segment and a trailing slash go.
setlist_names_githooks() {
  local r="$2" g="$1/.githooks" d=// o=/ t=/./
  [[ -n "$r" ]] || return 1
  case "$r" in \~/*) r="$HOME/${r#\~/}" ;; esac
  while [[ "$r" == *//* ]]; do r="${r//"$d"/$o}"; done
  while [[ "$g" == *//* ]]; do g="${g//"$d"/$o}"; done
  while [[ "$r" == */./* ]]; do r="${r//"$t"/$o}"; done
  while [[ "$r" == ./* ]]; do r="${r#./}"; done
  [[ "$r" != */. ]] || r="${r%/.}"
  [[ "$r" != */ || "$r" == / ]] || r="${r%/}"
  [[ "$r" != .githooks ]] || return 0
  case "$r" in /*) ;; *) r="$1/$r" ;; esac
  if [[ -d "$g" && -d "$r" ]]; then [[ "$r" -ef "$g" ]]; return; fi
  [[ "$r" == "$g" ]]
}
# setlist_runs_githooks <repo> [--local] -> 0 when the value git reads there (or the one this clone holds) is that.
setlist_runs_githooks() { slh_git_z "$1" config ${2:+"$2"} -z --get core.hooksPath && setlist_names_githooks "$1" "${SLH_Z[0]-}"; }

# setlist_config_preread <repo> <setting> <want> -> "<kind>|<text>" when writing <want> to <setting> in
# the own config of the clone would not leave git reading <want>, or nothing. Read without writing, in the
# order git reads what can come after the value of the clone itself: its own config with its includes where
# they stand, the worktree file where extensions.worktreeConfig is on, then the command line and the
# environment (GIT_CONFIG_PARAMETERS, GIT_CONFIG_COUNT). A global or system value is read before that of the
# clone and never wins. The own file of the clone holding more than one value refuses, since git will not
# set one of several. A value read after the one this run writes that is not <want> refuses, named by where
# it comes from. With no value in the own file of the clone, any such value that is not <want> refuses,
# since where git inserts the new line among the includes is not read here. Where <want> is false the
# values are read through the boolean reading of git itself (a setting with no value is true); a value git
# cannot read as a boolean counts as not false. Kinds: cfgmulti, cfgfile, cfgenv, cfgread.
setlist_config_preread() { # setlist_config_preread <repo> <setting> <want>
  local repo="$1" setting="$2" want="$3" own="" i n=0 own_i=-1 sc org val from=0 wt=""
  local -a E=()
  __pr_read() { # __pr_read <scope> <config args...>: appends scope, origin, value per entry to E; 1 when git failed
    local scope="$1" rc=0 j v; shift
    if [[ "$want" == false ]]; then
      if slh_git_z "$repo" config --type=bool "$@" --show-origin -z --get-all "$setting"; then :; else rc="$SLH_Z_RC"; fi
      if [[ "$rc" != 0 && "$rc" != 1 ]]; then
        rc=0; slh_git_z "$repo" config "$@" --show-origin -z --get-all "$setting" || rc="$SLH_Z_RC"
        for (( j = 1; j < ${#SLH_Z[@]}; j += 2 )); do
          v="$(setlist_git_bool "${SLH_Z[$j]}")"
          if [[ -n "${SLH_Z[$j]}" && "$v" == false ]]; then SLH_Z[$j]=false; else SLH_Z[$j]="${SLH_Z[$j]:-(no value)}"; fi
        done
      fi
    else
      slh_git_z "$repo" config "$@" --show-origin -z --get-all "$setting" || rc="$SLH_Z_RC"
    fi
    [[ "$rc" == 0 || "$rc" == 1 ]] || return 1
    [[ "$rc" == 1 ]] && return 0
    for (( j = 0; j + 1 < ${#SLH_Z[@]}; j += 2 )); do
      if [[ "$scope" == command ]]; then [[ "${SLH_Z[$j]}" == "command line:"* ]] || continue; fi
      E+=("$scope" "${SLH_Z[$j]}" "${SLH_Z[$((j + 1))]}")
    done
    return 0
  }
  if slh_git_z "$repo" config --local --no-includes --show-origin -z --list; then own="${SLH_Z[0]-}"; fi
  if [[ "$(setlist_config_effective_bool "$repo" extensions.worktreeconfig)" == true ]]; then wt=1; fi
  if ! __pr_read local --local --includes || { [[ -n "$wt" ]] && ! __pr_read worktree --worktree --includes; } || ! __pr_read command; then
    printf 'cfgread|git could not read %s from this clone'"'"'s config, so whether the stamped value would hold cannot be known.' "$setting"; return 1
  fi
  for (( i = 0; i + 2 < ${#E[@]}; i += 3 )); do
    if [[ "${E[$i]}" == local && "${E[$((i + 1))]}" == "$own" ]]; then n=$((n + 1)); own_i=$i; fi
  done
  if [[ "$n" -gt 1 ]]; then
    printf 'cfgmulti|%s holds %s values of %s, and git will not set one of several, so this run could not set it.' "$(setlist_shown path "${own#file:}")" "$n" "$setting"; return 1
  fi
  [[ "$own_i" -lt 0 ]] || from=$((own_i + 3))
  for (( i = from; i + 2 < ${#E[@]}; i += 3 )); do
    sc="${E[$i]}"; org="${E[$((i + 1))]}"; val="${E[$((i + 2))]}"
    [[ "$own_i" -ge 0 || "$sc" != local || "$org" != "$own" ]] || continue
    [[ "$val" != "$want" ]] || continue
    [[ "$want" != .githooks ]] || ! setlist_names_githooks "$repo" "$val" || continue
    if [[ "$sc" == command ]]; then
      printf 'cfgenv|%s = %s comes from the command line or the environment (GIT_CONFIG_PARAMETERS, or GIT_CONFIG_COUNT with its GIT_CONFIG_KEY_<n> and GIT_CONFIG_VALUE_<n>), and git reads it after the value this run writes, so the boundary would not be armed.' "$setting" "$(setlist_shown name "$val")"
    else
      printf 'cfgfile|%s = %s in %s is read after the value this run writes to the clone'"'"'s own config, so git would read it and the boundary would not be armed.' "$setting" "$(setlist_shown name "$val")" "$(setlist_shown path "${org#file:}")"
    fi
    return 1
  done
  return 0
}

# setlist_replace_probe <root> <dest>... -> one "lock|<text>" line per file there that refuses to be changed or replaced
# (a file flag, an immutable attribute). A file can refuse where its directory does not, and the rename over it then
# stopped the run after others were replaced. Asked by giving the file the times it has already, so nothing of it
# moves; only of a regular file this user owns, since nobody else may set its times.
setlist_replace_probe() {
  local root="$1" d err; shift
  for d in "$@"; do
    [[ -n "$d" && -f "$root/$d" && ! -L "$root/$d" && -O "$root/$d" ]] || continue
    err="$(touch -c -r "$root/$d" "$root/$d" 2>&1)" && continue
    err="${err##*: }"; printf 'lock|%s cannot be changed or replaced (%s).\n' "$(setlist_shown path "$d")" "$(setlist_shown text "${err:-the file refused}")"
  done
}

# setlist_preflight_refusal <who> <nothing-sentence> <again> <hits> -> the refusal on stderr: every hit,
# the sentence that nothing was written or changed, the sandbox sentence when a directory or the git
# config refused a write, and one Next line naming each kind of fix the hits need.
setlist_preflight_refusal() { # setlist_preflight_refusal <who> <nothing> <again> <hits>
  local who="$1" nothing="$2" again="$3" rest="$4" h next="" sb=""
  printf '%s: [ST-PREFLIGHT-REFUSED] refusing to %s:\n' "$who" "$([[ "$who" == stamp.sh ]] && printf stamp || printf refresh)" >&2
  # Each hit is one line printed by this library, every value in it shown on one line.
  while [[ -n "$rest" ]]; do
    h="${rest%%$'\n'*}"
    if [[ "$rest" == *$'\n'* ]]; then rest="${rest#*$'\n'}"; else rest=""; fi
    [[ -n "$h" ]] || continue
    printf '  %s\n' "${h#*|}" >&2
    case "${h%%|*}" in
      link) [[ "$next" == *"remove each link"* ]] || next="$next; remove each link named above (what it links to is untouched)" ;;
      file) [[ "$next" == *"move each file"* ]] || next="$next; move each file named above out of the way" ;;
      dir) [[ "$next" == *"each directory named above as a file"* ]] || next="$next; move each directory named above as a file out of the way" ;;
      write|config) sb=1; [[ "$next" == *"writable"* ]] || next="$next; make each place named above writable, or run this from a terminal outside the sandbox" ;;
      lock) [[ "$next" == *"unlock each"* ]] || next="$next; unlock each file named above as one that cannot be changed (chflags nouchg <file> on macOS, chattr -i <file> as root on Linux)" ;;
      cfgmulti) [[ "$next" == *"--unset-all"* ]] || next="$next; keep one value of each setting named above (git config --unset-all <key> removes them all)" ;;
      cfgfile) [[ "$next" == *"in the file it names"* ]] || next="$next; remove or change each setting named above in the file it names" ;;
      cfgenv) [[ "$next" == *"GIT_CONFIG_"* ]] || next="$next; unset GIT_CONFIG_PARAMETERS and GIT_CONFIG_COUNT (or drop the git -c option) where they set the value named above, in your shell profile too" ;;
      *) [[ "$next" == *"fix each cause"* ]] || next="$next; fix each cause named above" ;;
    esac
  done
  printf '%s: %s' "$who" "$nothing" >&2
  [[ -z "$sb" ]] || printf " Claude Code's Bash sandbox is documented to protect the .claude/ settings and hooks and .git/config; if this session runs under it, run this from a terminal, or approve the unsandboxed retry when Claude Code asks." >&2
  printf '\nNext: for the lines above, %s, then %s.\n' "${next#; }" "$again" >&2
}

# setlist_foreign_delivered <dir> -> the foreign names in <dir> that ARE a delivered hook name, each whole,
# one per line (the unreadable placeholder counts): read NUL-delimited, so a name carrying a newline is one
# name and never invents a delivered one. Prints nothing when there is none.
setlist_foreign_delivered() { # setlist_foreign_delivered <dir>
  local n
  while IFS= read -r -d '' n; do
    case "$n" in pre-commit|pre-merge-commit|pre-push|'(directory unreadable)') printf '%s\n' "$n" ;; esac
  done < <(hooks_layer_foreign_entries "$1" z)
  return 0
}

# setlist_foreign_only_delivered <dir> -> 0 when <dir> holds at least one foreign name and every one, read
# whole, is a delivered hook name; 1 otherwise.
setlist_foreign_only_delivered() { # setlist_foreign_only_delivered <dir>
  local n any=1
  while IFS= read -r -d '' n; do
    case "$n" in pre-commit|pre-merge-commit|pre-push) any=0 ;; *) return 1 ;; esac
  done < <(hooks_layer_foreign_entries "$1" z)
  return "$any"
}

# setlist_name_canon <name> -> the name with its ASCII letters in lower case, the one form two
# spellings are compared in when a checkout on a filesystem that folds case would make them one path.
setlist_name_canon() { # setlist_name_canon <name>
  local v="$1" u=ABCDEFGHIJKLMNOPQRSTUVWXYZ l=abcdefghijklmnopqrstuvwxyz i LC_ALL=C # in the shell, so no tool can fail it
  for ((i = 0; i < 26; i++)); do v="${v//${u:$i:1}/${l:$i:1}}"; done
  printf '%s' "$v"
}

# setlist_spelled_otherwise <root> <rel> -> "<rel up to the component>|<that component as the directory
# spells it>" for the first component of <rel> that exists on disk while no entry of its directory
# carries that exact spelling, or nothing. It reads the directory itself, so it answers for the
# filesystem it runs on: where case or Unicode form is folded, a name answers for an entry spelled
# otherwise; where nothing is folded, the name does not exist and nothing is printed.
setlist_spelled_otherwise() { # setlist_spelled_otherwise <root> <rel>
  local p="$1" rest="$2" comp done_rel="" e found want
  while [[ -n "$rest" ]]; do
    comp="${rest%%/*}"
    if [[ "$comp" == "$rest" ]]; then rest=""; else rest="${rest#*/}"; fi
    [[ -n "$comp" ]] || continue
    done_rel="${done_rel:+$done_rel/}$comp"
    [[ -e "$p/$comp" || -L "$p/$comp" ]] || return 0
    found=""
    for e in "$p"/* "$p"/.[!.]* "$p"/..?*; do
      if [[ "${e##*/}" == "$comp" ]] && [[ -e "$e" || -L "$e" ]]; then found=1; break; fi
    done
    if [[ -z "$found" ]]; then
      want="$(setlist_name_canon "$comp")"; found="another spelling"
      for e in "$p"/* "$p"/.[!.]* "$p"/..?*; do
        if [[ -e "$e" || -L "$e" ]] && [[ "$(setlist_name_canon "${e##*/}")" == "$want" ]]; then found="${e##*/}"; break; fi
      done
      printf '%s|%s' "$done_rel" "$found"
      return 0
    fi
    p="$p/$comp"
  done
  return 0
}

# THE RELEASED BYTES: scripts/setlist-released-blobs.txt, one row per path and blob a tagged release delivered, read
# by the remove and the refresh through these functions alone. The list is read whole and never evaluated. One
# carriage return at a row end is dropped first (a checkout that converts line ends writes one); a line opening with
# # is a comment; any other line that is not four TAB fields (a path with no control byte, a 40-hex blob that is not
# the empty blob, a kind, a release) leaves the WHOLE list unread, as does a missing or unreadable file or a list of
# no rows: nothing is then decided by it, and the caller says so with its Next line.
# WHAT A WRONG OR EDITED LIST CAN DO: at most, make a refresh replace a file a person had committed with no copy beside
# it, and the commit still holds that file. Nothing uncommitted is replaced without a copy (the bytes are read again
# where the backup is decided), and no file a person wrote is recorded as the one the stamp wrote.
# setlist_released_read <list> <instance>: sets SETLIST_REL_STATE (read or unread), SETLIST_REL_ROWS, and
# SETLIST_REL_CONV, 1 where the instance is the top of its work tree, so the path git reads is the path listed. With no
# <instance> it stays 0 and git is not asked: the refresh never reads a converted file by the list.
setlist_released_read() {
  local wt
  SETLIST_REL_STATE=unread; SETLIST_REL_ROWS=""; SETLIST_REL_CONV=0
  if [[ -f "$1" && ! -L "$1" && -r "$1" ]] \
     && SETLIST_REL_ROWS="$(LC_ALL=C awk -F'\t' '
          { sub(/\r$/, "") }
          /^#/ { next }
          { t = $0; gsub(/\t/, "", t)
            if (NF != 4 || $1 == "" || t ~ /[[:cntrl:]]/ || $2 !~ /^[0-9a-f]+$/ || length($2) != 40 \
                || $2 == "e69de29bb2d1d6434b8b29ae775ad8c2e48c5391" || $3 !~ /^(copy|constant|rendered)$/ \
                || $4 !~ /^[0-9]+[.][0-9]+[.][0-9]+$/) { bad = 1; exit }
            n++; print $1 "\t" $2 "\t" $4 }
          END { if (bad || n == 0) exit 3 }' "$1")"; then
    SETLIST_REL_STATE='read'
  else SETLIST_REL_ROWS=""; fi
  [[ -n "${2:-}" ]] || return 0
  wt="$(git -C "$2" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: no work tree means no converted reading, which proves nothing
  if [[ -n "$wt" && "$wt" -ef "$2" ]]; then SETLIST_REL_CONV=1; fi
}
# setlist_released_first <path> <blob> -> prints the first release that delivered those bytes at that path, or fails
setlist_released_first() {
  local r
  [[ "${SETLIST_REL_STATE:-}" == read && -n "$2" ]] || return 1
  r="$(SLH_P="$1" SLH_B="$2" awk -F'\t' '$1 == ENVIRON["SLH_P"] && $2 == ENVIRON["SLH_B"] { print $3; exit }' <<< "$SETLIST_REL_ROWS")"
  [[ -n "$r" ]] || return 1
  printf '%s' "$r"
}
# setlist_released_converted <instance> <path> -> the first release, by the second reading of the remove: the blob git
# makes of a file a checkout converted (core.autocrlf, a text attribute) through the clean filter of the repository,
# the reading every git add here makes, only where the index holds that very blob at that path.
setlist_released_converted() {
  local b ix
  [[ "${SETLIST_REL_STATE:-}" == read && "${SETLIST_REL_CONV:-0}" -eq 1 ]] || return 1
  b="$(git -C "$1" hash-object --path="$2" -- "$1/$2" 2>/dev/null)" || return 1
  ix="$(git -C "$1" ls-files -s -- ":(literal)$2" 2>/dev/null)" || return 1
  [[ "$ix" == *" $b 0"$'\t'"$2" ]] || return 1
  setlist_released_first "$2" "$b"
}

# MANY FILES, ONE GIT PROCESS. A pass over the stamped files that asked git once per file made a report of some eighty
# processes, which is minutes where each one starts slowly. A pass reads its files here first, and setlist_blob_of and
# setlist_head_line answer from that reading. ONLY A WHOLE ANSWER IS KEPT: a call that failed, or that printed anything
# but one blob id per file asked, names no file at all, and each is then asked alone, with the failure it always had.
# A name with a line break and a file this user cannot read are left out, so one of them never costs the others theirs.
# The reading is of one moment: a pass drops it before anything is written, and what guards a write asks git again.
SETLIST_BLOBS=""; SETLIST_HEADS=""; SETLIST_HEADS_OF=""
setlist_blobs_drop() { SETLIST_BLOBS=""; SETLIST_HEADS=""; SETLIST_HEADS_OF=""; }
setlist_blobs_read() { # setlist_blobs_read <file>...: SETLIST_BLOBS, one <file> TAB <blob> per line
  local f out got=$'\n' i=0; local -a a=()
  SETLIST_BLOBS=""
  for f in "$@"; do [[ "$f" == *$'\n'* || ! -f "$f" || ! -r "$f" ]] || a+=("$f"); done
  [[ "${#a[@]}" -gt 0 ]] || return 0
  out="$(git hash-object --no-filters -- "${a[@]}" 2>/dev/null)" || return 0 # fail-open-ok: no file is named, so each is asked alone below
  while IFS= read -r f; do
    [[ "$i" -lt "${#a[@]}" && "$f" =~ ^[0-9a-f]{40,64}$ ]] || return 0
    got="$got${a[$i]}"$'\t'"$f"$'\n'; i=$((i + 1))
  done <<< "$out"
  [[ "$i" -ne "${#a[@]}" ]] || SETLIST_BLOBS="$got"
}
setlist_blob_of() { # setlist_blob_of <file> -> the blob of its bytes: from the reading above where it names the file, else from git
  local b=""
  if [[ "$SETLIST_BLOBS" == *$'\n'"$1"$'\t'* ]]; then b="${SETLIST_BLOBS#*$'\n'"$1"$'\t'}"; b="${b%%$'\n'*}"; fi
  if [[ "$b" =~ ^[0-9a-f]{40,64}$ ]]; then printf '%s\n' "$b"; else git hash-object --no-filters -- "$1" 2>/dev/null; fi
}
setlist_heads_read() { # setlist_heads_read <instance> <path>...: SETLIST_HEADS, the lines of the tree of HEAD for those paths
  local out i="$1"; shift
  SETLIST_HEADS=""; SETLIST_HEADS_OF="$i"
  out="$(git -C "$i" ls-tree HEAD -- "$@" 2>/dev/null)" || return 0 # fail-open-ok: no path is named, so each is asked alone below
  SETLIST_HEADS=$'\n'"$out"$'\n'
}
setlist_head_line() { # setlist_head_line <instance> <path> -> the line of the tree of HEAD for it, or nothing where HEAD has none
  local l
  if [[ "$SETLIST_HEADS_OF" == "$1" && "$SETLIST_HEADS" == *$'\t'"$2"$'\n'* ]]; then
    l="${SETLIST_HEADS%%$'\t'"$2"$'\n'*}"; printf '%s\t%s\n' "${l##*$'\n'}" "$2"
  else git -C "$1" ls-tree HEAD -- "$2" 2>/dev/null; fi
}

# setlist_head_blob <instance> <path> -> prints the blob HEAD holds at <path> when the regular file there is that blob,
# or differs from it by the line ends a checkout converts alone (git reads it as unmodified, and the bytes without the
# carriage returns are the blob), so git gives the bytes back whatever replaces them. Any read that fails answers 1.
setlist_head_blob() {
  local h b
  [[ -f "$1/$2" && ! -L "$1/$2" ]] || return 1
  h="$(setlist_head_line "$1" "$2")" || return 1
  [[ "$h" == 100???" blob "* ]] || return 1
  h="${h#* blob }"; h="${h%%$'\t'*}"
  [[ "$h" =~ ^[0-9a-f]{40}$ ]] || return 1
  b="$(setlist_blob_of "$1/$2")" || return 1
  if [[ "$b" != "$h" ]]; then
    b="$(git -C "$1" hash-object --path="$2" -- "$1/$2" 2>/dev/null)" && [[ "$b" == "$h" ]] || return 1
    b="$(set -o pipefail; awk '{ sub(/\r$/, ""); print }' "$1/$2" | git hash-object --no-filters --stdin 2>/dev/null)" && [[ "$b" == "$h" ]] || return 1
  fi
  printf '%s' "$h"
}
# setlist_delivered_bytes <instance> <path> <source> -> 0 when the file at <path> holds bytes Setlist delivered at that
# very path and nobody changed since, so replacing it with no backup loses nothing. Both halves are asked: the copy is
# the blob HEAD holds (above), and that blob is a row of the list for that path, or <source>, the file of this plugin
# for it. Any read that fails answers 1: not proved, so the caller keeps a backup, leaves the file, and moves no
# record entry.
setlist_delivered_bytes() {
  local h b
  h="$(setlist_head_blob "$1" "$2")" || return 1
  ! setlist_released_first "$2" "$h" >/dev/null || return 0
  b="$(setlist_blob_of "$3")" && [[ "$b" == "$h" ]]
}

# THE NAME OF A BACKUP: <file>.setlist-backup, or <file>.<n>.setlist-backup from 2 where an earlier one stands. A
# backup of any name is never written over, and the file replaced now is always kept.
# setlist_backup_rel <root> <rel> -> prints the backup that already holds the bytes of <rel>, or the first free name.
setlist_backup_rel() {
  local n="$2.setlist-backup" i=1 c
  for c in "$1/$2".setlist-backup "$1/$2".[0-9]*.setlist-backup; do
    if [[ -f "$c" && ! -L "$c" ]] && cmp -s "$1/$2" "$c"; then printf '%s' "${c#"$1"/}"; return 0; fi
  done
  while [[ -e "$1/$n" || -L "$1/$n" ]]; do i=$((i + 1)); n="$2.$i.setlist-backup"; done
  printf '%s' "$n"
}
# setlist_backups_of <root> <rel> -> every regular backup of <rel>, numbered ones included, one per line
setlist_backups_of() {
  local c
  for c in "$1/$2".setlist-backup "$1/$2".[0-9]*.setlist-backup; do [[ ! -f "$c" ]] || printf '%s\n' "${c#"$1"/}"; done
}

# setlist_own_now <root> <rel> -> 0 when SETLIST_DELIVER_OWN has the row <rel> TAB <blob> and the file still holds that
# blob. The proof is made before the report and the write comes later, so a file saved in between is not the one proved.
setlist_own_now() {
  local b
  [[ $'\n'"${SETLIST_DELIVER_OWN:-}" == *$'\n'"$2"$'\t'* ]] || return 1
  b="$(git hash-object --no-filters -- "$1/$2" 2>/dev/null)" && [[ -n "$b" ]] || return 1
  [[ $'\n'"$SETLIST_DELIVER_OWN" == *$'\n'"$2"$'\t'"$b"$'\n'* ]]
}

# setlist_deliver_file <src> <root> <rel-dest> -> 0 delivered (any note on
# stdout), 1 refused or failed (the reason on stdout, nothing written through
# a link). A differing existing file is backed up first and the backup is
# NAMED, the .githooks/ rule: a backup nobody is told about is the same data
# loss one directory over. A file that is still the one the caller proved (setlist_own_now) is replaced with none, and named.
setlist_deliver_file() { # setlist_deliver_file <src> <root> <rel-dest>
  local src="$1" root="$2" rel="$3" reason dest bk="" note=""
  dest="$root/$rel"
  reason="$(setlist_deliver_dest_unsafe "$root" "$rel")"
  if [[ -n "$reason" ]]; then printf '%s' "$reason"; return 1; fi
  if [[ -f "$dest" ]] && cmp -s "$src" "$dest"; then return 0; fi # these bytes stand already: nothing is written
  if [[ -e "$dest" ]] && setlist_own_now "$root" "$rel"; then
    note="$(printf '%s held the bytes a Setlist release delivered, changed by nobody; it was replaced and no backup is kept' "$rel")"
  elif [[ -e "$dest" ]] && ! cmp -s "$src" "$dest"; then
    # THE BACKUP PATH IS A DESTINATION TOO. The dest guard above clears
    # "$rel"; it says nothing about "$rel.setlist-backup", and
    # `cp "$dest" "$dest.setlist-backup"` RESOLVES a symlink pre-placed there,
    # writing the old file over whatever the link points at (a foreign file
    # outside the instance) and then printing "the previous file is kept at
    # ...setlist-backup", which would be false. A symlink at the backup path
    # refuses exactly like one at the destination: the same rule, asked of the
    # sibling it was not asked of.
    local backup_reason
    backup_reason="$(setlist_deliver_dest_unsafe "$root" "$rel.setlist-backup")"
    if [[ -n "$backup_reason" ]]; then printf '%s' "$backup_reason"; return 1; fi
    # EVERY BACKUP IS KEPT: an earlier one is never copied over, and the file replaced now takes a name of its own
    # unless one of them already holds its bytes.
    bk="$(setlist_backup_rel "$root" "$rel")"
    if [[ ! -e "$root/$bk" ]] && ! setlist_cp "$dest" "$root/$bk"; then
      printf 'could not back up %s before replacing it; the previous file is still in place and was NOT replaced.' "$rel"
      return 1
    fi
    note="$(printf '%s differed and was replaced; the previous file is kept at %s' "$rel" "$bk")"
  fi
  # WRITTEN BESIDE ITS PLACE, THEN RENAMED OVER IT: a copy onto the live file that
  # failed or was killed left a prefix of it there, so the sentence below was false; a rename replaces the
  # file whole or not at all.
  local tmp
  tmp="$(setlist_stage_copy "$src" "$dest")" \
    || { printf 'could not write %s; whatever was there before is still in place%s.' "$rel" "${bk:+, and a copy of it is at $bk}"; return 1; }
  if ! mv -f "$tmp" "$dest"; then
    rm -f "$tmp" # the temporary this call made, by its exact name
    printf 'could not write %s; whatever was there before is still in place%s.' "$rel" "${bk:+, and a copy of it is at $bk}"
    return 1
  fi
  [[ -z "$note" ]] || printf '%s\n' "$note" # said only of a file that was replaced
  return 0
}

# A COPY IS BELIEVED ONLY WHERE BOTH FILES HOLD THE SAME BYTES: one cut short at status 0 left a hook that judges nothing.
setlist_cp() { cp "$@" && cmp -s -- "${@:$#-1:1}" "${@:$#}"; } # setlist_cp [-p] <src> <dest>

# setlist_stage_copy <src> <dest> -> prints the name of a new file beside <dest> holding the bytes and the
# mode of <src>; 1, with nothing left behind, when it could not be made. mktemp creates the name
# exclusively, so a link planted at a guessed name is never written through.
setlist_stage_copy() {
  local t
  t="$(mktemp "${2%/*}/.setlist-new.XXXXXX" 2>/dev/null)" || return 1
  if ! setlist_cp -p "$1" "$t" 2>/dev/null; then rm -f "$t"; return 1; fi
  # The executable bit of the file it replaces is kept, so a refresh never takes one away.
  if [[ -f "$2" && -x "$2" ]]; then chmod +x "$t" 2>/dev/null || { rm -f "$t"; return 1; }; fi
  printf '%s' "$t"
}

setlist_cp_new() { # setlist_cp_new <src> <dest>: the copy takes its name once it is whole, so a run again never finds a piece there
  local t; t="$(setlist_stage_copy "$1" "$2")" || return 1
  mv -f -- "$t" "$2" || { rm -f -- "$t"; return 1; }
}

# setlist_keep_line_ends <the config as it stands> <its rewrite> -> 0; the rewrite is given CRLF ends when every line of
# the config has them, so a rewrite of one key is not a change of every line. A config with mixed ends is written as jq
# writes it. A raw carriage return is not valid inside a JSON string, so counting the two characters reads the ends.
setlist_keep_line_ends() {
  local n r
  n="$(LC_ALL=C tr -cd '\n' < "$1" | wc -c | tr -d ' ')" && r="$(LC_ALL=C tr -cd '\r' < "$1" | wc -c | tr -d ' ')" || return 1
  [[ "$n" -gt 0 && "$n" == "$r" ]] || return 0
  if LC_ALL=C awk '{ sub(/\r$/, ""); print $0 "\r" }' "$2" > "$2.eol" 2>/dev/null && [[ -s "$2.eol" ]] && mv "$2.eol" "$2"; then return 0; fi
  rm -f "$2.eol"; return 1
}

# THE COPIES A KILLED RUN LEFT: a regular file named as setlist_stage_copy names one, in a directory this run stages in.
# setlist_strays <instance> <dest>:<source file>... -> "own|<rel>" for each whose bytes are a beginning of a source
# delivered to that directory (an empty or a cut copy is one), or a listed blob of a path in it; "other|<rel>" for
# any other, which only the user may remove. Nothing is written here.
setlist_strays() {
  local inst="$1" e s d seen=$'\n' f b n own; shift
  for e in "$@"; do
    d="${e%%:*}"; d="${d%/*}"
    [[ "$seen" != *$'\n'"$d"$'\n'* ]] || continue; seen="$seen$d"$'\n'
    [[ -d "$inst/$d" && ! -L "$inst/$d" ]] || continue
    for f in "$inst/$d"/.setlist-new.??????; do
      [[ -f "$f" && ! -L "$f" && "${f##*/}" =~ ^\.setlist-new\.[A-Za-z0-9]{6}$ ]] || continue
      own=other; n="$(wc -c < "$f" 2>/dev/null | tr -d ' ')"
      for s in "$@"; do
        b="${s%%:*}"; [[ "${b%/*}" == "$d" && -n "$n" && -f "${s#*:}" ]] || continue
        if [[ "$n" -le "$(wc -c < "${s#*:}" | tr -d ' ')" ]] && head -c "$n" "${s#*:}" | cmp -s - "$f"; then own=own; break; fi
      done
      if [[ "$own" == other && "${SETLIST_REL_STATE:-}" == read ]] && b="$(git hash-object --no-filters -- "$f" 2>/dev/null)" \
         && SLH_D="$d" SLH_B="$b" awk -F'\t' '{ p = $1; sub(/\/[^\/]*$/, "", p) } p == ENVIRON["SLH_D"] && $2 == ENVIRON["SLH_B"] { f = 1; exit } END { exit !f }' <<< "$SETLIST_REL_ROWS"; then own=own; fi
      printf '%s|%s\n' "$own" "$d/${f##*/}"
    done
  done
}

# THE TRACKED HOOK SET, DELIVERED BY ONE FUNCTION. The three git hooks, the library
# they source, and the audit and the forge check that refuse a library of another interface
# are one unit: each half without the other is a boundary that cannot run. stamp and refresh
# both deliver it here, all six or none; the two git settings, the arming decision and the chain stay
# with the callers, because they decide the shared configuration, not files. <dest>:<source>.
# THE ORDER IS THE ORDER OF THE RENAMES: what is read first, then what reads it. A run stopped between two of them
# leaves older hooks over the newer library, where all but the oldest run or refuse with a code; the other order
# left a new hook calling functions its library did not have yet, and an ordinary commit refused with no code.
SETLIST_HOOK_SET=(.githooks/setlist-hook-lib.sh:templates/git-hooks/setlist-hook-lib.sh .claude/hooks/trunk-audit.sh:scripts/trunk-audit.sh
  .claude/hooks/forge-check.sh:scripts/forge-check.sh .githooks/pre-commit:templates/git-hooks/pre-commit
  .githooks/pre-merge-commit:templates/git-hooks/pre-merge-commit .githooks/pre-push:templates/git-hooks/pre-push)

# THE PROFILE: what a stamp writes and a refresh delivers, never what a hook decides. One key,
# "profile" in .claude/sdd.json. ABSENT IS THE FULL SET, on every stamp shape any release left, so an
# instance that never recorded one is read exactly as before; only a stamp that was told solo, or the add of
# the forge check alone, writes it. The values a release knows are listed here; a later value joins this list,
# and the forge check, which runs where this library is not delivered, carries the same list (FC_PROFILES).
SETLIST_PROFILES="solo forge"
# THE GATES OF A CONFIG WITH NO gates BLOCK, one jq definition for every writer: the hooks and the check read an
# absent block as the single gate_command at close and push and nothing at commit, so a writer that adds the block
# writes exactly that, and no verdict changes. A present block is a statement the user made and is left as it is.
# shellcheck disable=SC2016,SC2034  # jq source, expanded by jq; read by the scripts that source this library
SETLIST_JQ_GATES_FROM_SINGLE='def setlist_gates_from_single: if .gates == null then .gates = {commit: "", close: (.gate_command // ""), push: (.gate_command // "")} else . end;'
# setlist_profile <sdd.json> -> prints "full" (absent key), or the recorded known value; 1 with the
# value printed as JSON and bounded when it is not one this release knows (the caller refuses: a profile
# it cannot read is never taken for a smaller one, nor silently for the full set of files). THE DECISION IS MADE
# INSIDE JQ, against the list as words, so a value with a trailing newline or two known words joined by a
# space is unknown here exactly as it is to any later reader that compares in jq.
setlist_profile() {
  local v
  v="$(jq -r --arg known "$SETLIST_PROFILES" 'if (type != "object") or (has("profile") | not) then "A" else .profile as $p
      | if (($p | type) == "string") and any(($known | split(" "))[]; . == $p) then "K" + $p else "U" + ($p | tojson) end end' "$1" 2>/dev/null)" \
    || { printf '%s' "(unreadable)"; return 1; }
  # ONE DOCUMENT, ONE VERDICT: jq answers once per document, so a file holding two answers on two lines,
  # and no arm below may read that as one known value. ABSENT IS THE FULL SET FOR EVER, a damaged file
  # too: when every document answers absent, the answer is the full set, as one absent document answers.
  case "$v" in
    *$'\n'*) [[ -n "${v//[A$'\n']/}" ]] || { printf 'full'; return 0; }
      printf '%s' "(more than one JSON document)"; return 1 ;;
    A) printf 'full'; return 0 ;;
    K?*) printf '%s' "${v#K}"; return 0 ;;
  esac
  setlist_shown text "${v#U}"; return 1
}
# setlist_profile_leaves <profile> <rel-path> -> 0 when that profile leaves the file out of a stamp and
# out of what a refresh delivers. The full set leaves nothing out.
setlist_profile_leaves() {
  case "$1:$2" in
    solo:.github/CODEOWNERS) return 0 ;;
    # forge: the check alone. It carries the workflow, the check, the library the check sources, the config and
    # the record, and leaves out everything else, the trunk audit among it (the check asks no audit there).
    forge:.github/workflows/setlist-forge-check.yml|forge:.claude/hooks/forge-check.sh|forge:.githooks/setlist-hook-lib.sh|forge:.claude/sdd.json|forge:.claude/stamp-record.json) return 1 ;;
    forge:*) return 0 ;;
  esac
  return 1
}
# setlist_profile_grown <profile> -> the profile one step up: forge grows to solo, solo to the full set, and the
# full set is the top.
setlist_profile_grown() { case "$1" in forge) printf 'solo' ;; solo|full) printf 'full' ;; esac; }
# setlist_hook_set_profile <profile>: the hook set of that profile, in SETLIST_HOOK_SET, for every reader below
# (state, not-this, deliver, unsafe), so "all of the set or none" and "a version is recorded only over the set" read
# the profile. forge: the library and the check, the two files the stamped workflow runs. Every other profile: six.
setlist_hook_set_profile() {
  if [[ "$1" == forge ]]; then
    SETLIST_HOOK_SET=(.githooks/setlist-hook-lib.sh:templates/git-hooks/setlist-hook-lib.sh .claude/hooks/forge-check.sh:scripts/forge-check.sh)
  fi
}
# THE FORGE SET AND NOTHING MORE. A config may say "profile": "forge" on an instance that carries more than the
# forge check alone (a hand edit, a commit straight on the trunk, a retrofit by an older plugin over a forge add).
# Such an instance is not read as forge by any reader. One rule, read here for a working tree and by the forge
# check on the base tree (FC_FORGE_MORE_PATHS there): a stamp record whose mode is not exactly "forge", the hooks
# path set to .githooks, or one of the paths below present.
SETLIST_FORGE_MORE_PATHS=".githooks/pre-push .claude/hooks/trunk-audit.sh"
# A QUESTION ANSWERED BY A STATUS ALONE reads a tool that did nothing and ended at 0 as yes, so each of these asks for
# the word. setlist_ref_there <repo> <full ref> -> 0 when git prints that ref back.
setlist_ref_there() { [[ "$(git -C "$1" show-ref --verify "$2" 2>/dev/null)" == *" $2" ]]; }
# setlist_jq_true <file> <filter> [jq option...] -> 0 when the last word jq prints is true.
setlist_jq_true() { local f="$1" q="$2" w; shift 2; w="$(jq "$@" "$q" "$f" 2>/dev/null)" && [[ "${w##*$'\n'}" == true ]]; }
# setlist_no_json <file> -> 0 when jq SAYS the file is not one JSON document, which a jq that fails never says. On a file
# it cannot open jq says it of nothing and ends at 2, so the status is asked for too.
setlist_no_json() { local w; w="$(jq -Rrs 'try (fromjson | if . == null then error else "json" end) catch "bad"' "$1" 2>/dev/null)" && [[ "$w" == bad ]]; }
# setlist_is_ancestor <repo> <commit id> <commit> -> 0 when git names the first as the base of the two.
setlist_is_ancestor() { [[ "$(git -C "$1" merge-base "$2" "$3" 2>/dev/null)" == "$2" ]]; }
# setlist_rec_forge <stamp record> -> 0 where it is one JSON object of mode "forge", 1 where it is not, 2 when it was not read.
setlist_rec_forge() {
  local w; [[ -f "$1" ]] || return 1
  w="$(jq -s 'length == 1 and (.[0] | type == "object") and .[0].mode == "forge"' "$1" 2>/dev/null)" || w=""
  case "$w" in true) return 0 ;; false) return 1 ;; esac
  setlist_no_json "$1" || return 2
  return 1
}
# setlist_forge_carries_more <instance> -> prints what the instance carries beyond the forge set, and 0; 1 and
# nothing printed when it carries the forge set alone.
setlist_forge_carries_more() {
  local inst="$1" p hp r out=""
  if [[ -e "$inst/.claude/stamp-record.json" || -L "$inst/.claude/stamp-record.json" ]]; then
    if ! jq -e -s 'length == 1 and (.[0] | type == "object")' "$inst/.claude/stamp-record.json" >/dev/null 2>&1; then
      out=".claude/stamp-record.json could not be read as one JSON object"
    elif jq -e '.mode != "forge" and (.mode | strings | ascii_downcase | gsub("[[:space:]]"; "")) == "forge"' "$inst/.claude/stamp-record.json" >/dev/null 2>&1; then
      out=".claude/stamp-record.json spells its mode another way than the forge add writes it"
    elif ! setlist_jq_true "$inst/.claude/stamp-record.json" '.mode == "forge"'; then
      out=".claude/stamp-record.json records a stamp that is not the forge check alone"
    fi
  fi
  hp="$(git -C "$inst" config --local --get core.hooksPath 2>/dev/null)" || hp="" # fail-open-ok: an unreadable setting is not that value, and the paths below are still read
  if [[ -n "$hp" ]]; then
    if setlist_names_githooks "$inst" "$hp"; then
      out="${out:+$out; }core.hooksPath is set to .githooks"
    fi
  fi
  for p in $SETLIST_FORGE_MORE_PATHS; do
    [[ ! -e "$inst/$p" && ! -L "$inst/$p" ]] || out="${out:+$out; }$(setlist_shown path "$p") is present"
  done
  [[ -n "$out" ]] || return 1
  printf '%s' "$out"
}

# THE SETTINGS ROW: the set wiring, which the stamp writes from the template and the refresh never
# writes; the refresh wiring check reads from the template the event and the tools each stamped hook
# needs, so a matcher the template changes is a change of one template line.
SETLIST_SETTINGS_ROW=.claude/settings.json:templates/claude/settings.json.tmpl
# setlist_settings_wants <plugin-root> <hook> -> "<event>|<matcher>" of the template entry running it
# The value handed to jq carries no leading slash and the filter adds it: under Git for Windows a
# native jq receives an argument that begins with one slash as a Windows path.
setlist_settings_wants() {
  grep -v '^{{IF:' "$1/${SETLIST_SETTINGS_ROW#*:}" | jq -r --arg h ".claude/hooks/$2.sh" 'first(.hooks | to_entries[]
    | .key as $e | .value[] | select(any(.hooks[]?; (.command // "") | endswith("/" + $h)))
    | "\($e)|\(.matcher // "")") // empty' 2>/dev/null
}

# setlist_this_plugins <src> <dest> -> 0 when <dest> carries the bytes of <src>, or the same bytes once the
# line endings of a CRLF checkout are folded at end of line only (as setlist_hook_blob_is_known reads a
# hook). The one reader of "the bytes of this plugin": the version is recorded over nothing else.
setlist_this_plugins() {
  [[ -f "$2" ]] || return 1
  cmp -s "$1" "$2" && return 0
  LC_ALL=C grep -qU $'\r' "$2" 2>/dev/null || return 1
  cmp -s "$1" <(awk '{ sub(/\r$/, ""); print }' "$2")
}

# setlist_hook_set_state <plugin-root> <instance> -> SETLIST_STATE, "<new|same|changed> <dest>"
# per row (the destinations are constants of this file, so a space separates them).
setlist_hook_set_state() {
  local r d s
  SETLIST_STATE=()
  for r in "${SETLIST_HOOK_SET[@]}"; do
    d="${r%%:*}"; s="${r#*:}"
    if [[ ! -f "$2/$d" ]]; then SETLIST_STATE+=("new $d")
    elif cmp -s "$1/$s" "$2/$d"; then SETLIST_STATE+=("same $d")
    else SETLIST_STATE+=("changed $d"); fi
  done
}

# setlist_hook_set_not_this <plugin-root> <instance> -> the rows whose file at the
# instance is not the bytes of this plugin, one per line; nothing when every row is.
setlist_hook_set_not_this() {
  local r
  for r in "${SETLIST_HOOK_SET[@]}"; do
    setlist_this_plugins "$1/${r#*:}" "$2/${r%%:*}" || printf '%s\n' "${r%%:*}"
  done
}

# setlist_hook_set_unsafe <instance> -> a reason when a destination of the set cannot receive
# its file (a symlinked .githooks, a directory at a hook name, a link on the way to .claude/hooks), or
# nothing. Asked before the first write, so a refusal can say nothing was changed.
setlist_hook_set_unsafe() {
  local e d r=""
  r="$(setlist_boundary_dir_unsafe "$1" 2>/dev/null)"
  for e in "${SETLIST_HOOK_SET[@]}"; do
    d="${e%%:*}"; [[ -z "$r" ]] || break
    case "$d" in
      .githooks/*) r="$(setlist_hook_dest_unsafe "$1/$d" 2>/dev/null)" ;;
      *) r="$(setlist_deliver_dest_unsafe "$1" "$d" 2>/dev/null)" ;;
    esac
  done
  printf '%s' "$r"
}

# __sl_run <caller> <what> <command...>: runs it; a failure is named with its command and stderr.
__sl_run() {
  local who="$1" what="$2" err rc=0; shift 2
  err="$("$@" 2>&1)" || rc=$?
  [[ "$rc" -ne 0 ]] || return 0
  printf '\n' >&2
  slh_say 2 "$who" "[ST-WRITE-FAILED] %t FAILED (exit %t)" "$what" "$rc"
  printf '  command: %s\n' "$(setlist_shown text "${*/#setlist_cp*/cp}")" >&2
  [[ -z "$err" ]] || printf '  stderr:  %s\n' "$(slh_bound text "$err")" >&2
  printf '%s\n' "Next: run the command printed above in the instance to see why it fails, then run /setlist:upgrade." >&2
  return 1
}

# setlist_deliver_hook_set <plugin-root> <instance> <caller> -> 0 when every row is delivered
# (notes on stdout, each led by <caller>), 1 when a write failed (named on stderr). A differing file is
# backed up and the backup named, and a backup already there is kept; under .githooks/ a
# link is replaced, never written through, and a dangling one is named with its target. The three
# hooks are executable or the delivery fails: git skips a hook it cannot run, in silence.
# ALL SIX OR NONE, BY CONSTRUCTION: every file of the set is first copied to a new
# name beside its place, with its mode, and every backup taken, before any live file is touched; only then
# is each renamed over its place. A copy onto the live file that failed or was killed left a prefix of an
# armed pre-push there, which could exit 0. A failure before the renames removes the new files this call
# made, by their names, and leaves every live file as it was; a failure between two renames leaves each
# file whole, the previous one or the one this plugin ships, and the caller reads which.
# SETLIST_DELIVER_OWN, set by the caller, holds a row for each destination whose bytes it proved are those of Setlist and
# held by HEAD, with their blob: one that still holds it carries nothing the user wrote, so no backup of it is taken.
setlist_deliver_hook_set() {
  local root="$1" inst="$2" who="$3" e d s f t i reason bk err
  local -a st_tmp=() st_dest=() st_rel=() notes=()
  mkdir -p "$inst/.claude/hooks" 2>/dev/null # fail-open-ok: the staging below names the file if this failed
  __sl_run "$who" "creating .githooks/" mkdir -p "$inst/.githooks" || return 1
  for e in "${SETLIST_HOOK_SET[@]}"; do
    d="${e%%:*}"; s="${e#*:}"
    [[ -f "$root/$s" ]] || continue
    f="$inst/$d"
    if [[ "$d" == .claude/* ]]; then
      reason="$(setlist_deliver_dest_unsafe "$inst" "$d")"
      [[ -z "$reason" ]] || { slh_say 2 "$who" "[ST-PATH-UNSAFE] could not deliver %t: %t Next: remove the symlink or directory the reason names, then run /setlist:upgrade." "$d" "${reason% Remove *}"; setlist_unstage ${st_tmp[@]+"${st_tmp[@]}"}; return 1; }
    elif [[ -L "$f" && ! -e "$f" ]]; then
      t="$(readlink "$f" 2>/dev/null || echo unknown)"
      notes+=("$(printf '%s: %s was a DANGLING symlink (to %s); the link was replaced by a regular file. Nothing was written at the link target.' "$who" "$d" "$(slh_bound name "$t")")")
    fi
    # These bytes stand already: nothing is staged or renamed, and a hook that lost its executable bit gets it back.
    if [[ -f "$f" && ! -L "$f" ]] && cmp -s "$root/$s" "$f"; then
      [[ "$d" != .githooks/pre-* || -x "$f" ]] || chmod +x "$f" 2>/dev/null || true # fail-open-ok: the test below fails the delivery on a hook that is not executable
      continue
    fi
    if [[ "$d" == .claude/* ]]; then t="differed and was replaced"; else t="differed from the shipped hook"; fi
    if [[ -e "$f" ]] && setlist_own_now "$inst" "$d"; then
      notes+=("$(printf '%s: %s %s; it held bytes Setlist delivered, changed by nobody, so no backup is kept' "$who" "$d" "$t")")
    elif [[ -e "$f" ]] && ! cmp -s "$root/$s" "$f"; then
      reason="$(setlist_deliver_dest_unsafe "$inst" "$d.setlist-backup")"
      if [[ "$d" == .claude/* && -n "$reason" ]]; then slh_say 2 "$who" "[ST-PATH-UNSAFE] could not deliver %t: %t Next: remove the symlink or directory the reason names, then run /setlist:upgrade." "$d" "${reason% Remove *}"; setlist_unstage ${st_tmp[@]+"${st_tmp[@]}"}; return 1; fi
      if [[ -L "$f.setlist-backup" ]]; then
        __sl_run "$who" "removing the symlink at $d.setlist-backup" rm -f "$f.setlist-backup" || { setlist_unstage ${st_tmp[@]+"${st_tmp[@]}"}; return 1; }
        notes+=("$(printf '%s: %s.setlist-backup was a symlink; it was removed (its target untouched) and a real backup takes its place.' "$who" "$d")")
      fi
      bk="$(setlist_backup_rel "$inst" "$d")"
      [[ -e "$inst/$bk" ]] || __sl_run "$who" "backing up the previous $d" setlist_cp "$f" "$inst/$bk" || { setlist_unstage ${st_tmp[@]+"${st_tmp[@]}"}; return 1; }
      notes+=("$(printf '%s: %s %s; the previous file is kept at %s' "$who" "$d" "$t" "$bk")")
      [[ ! -L "$f" ]] || notes+=("$(printf '%s: %s was a symlink; it becomes a regular file and the linked script was NOT touched.' "$who" "$d")")
    fi
    t="$(setlist_stage_copy "$root/$s" "$f")" \
      || { printf '\n' >&2; slh_say 2 "$who" "[ST-WRITE-FAILED] staging %t FAILED: its new copy could not be written beside it; no file of the set was replaced. Next: check that the directory of the file named is writable and has free space, then run /setlist:upgrade." "$d"; setlist_unstage ${st_tmp[@]+"${st_tmp[@]}"}; return 1; }
    st_tmp+=("$t"); st_dest+=("$f"); st_rel+=("$d")
  done
  i=0
  while [ "$i" -lt "${#st_tmp[@]}" ]; do
    if ! err="$(mv -f "${st_tmp[$i]}" "${st_dest[$i]}" 2>&1)"; then
      printf '\n' >&2
      slh_say 2 "$who" "[ST-WRITE-FAILED] installing %t FAILED: the rename of its new copy over it did not complete (%t); %t Next: check that the file named is not locked or protected from deletion by an access rule (ls -lO and ls -le show both on macOS, lsattr on Linux) and that its directory is writable, then run /setlist:upgrade." "${st_rel[$i]}" "$(setlist_shown text "${err:-no reason given}")" \
        "$( [[ "$i" -eq 0 ]] && printf 'no file of the set was replaced.' || printf 'the files before it in the set were replaced, each whole.' )"
      setlist_unstage "${st_tmp[@]:$i}"
      return 1
    fi
    i=$((i + 1))
  done
  [[ "${#notes[@]}" -eq 0 ]] || for t in "${notes[@]}"; do printf '%s\n' "$t"; done
  for d in pre-commit pre-merge-commit pre-push; do
    [[ " ${SETLIST_HOOK_SET[*]} " == *" .githooks/$d:"* ]] || continue # a profile whose set carries no git hook (forge)
    [[ -x "$inst/.githooks/$d" ]] || { slh_say 2 "$who" "[ST-HOOK-NOT-EXECUTABLE] .githooks/%t was delivered but is not executable; git would skip it in silence. Next: run chmod +x .githooks/%t in the instance, then run /setlist:upgrade." "$d" "$d"; return 1; }
  done
  return 0
}

# setlist_unstage <name>...: removes the new copies a delivery made and did not rename, each by its own name.
setlist_unstage() {
  local t
  for t in "$@"; do [[ -z "$t" ]] || rm -f "$t"; done
}

setlist_arming_target_foreign() { # setlist_arming_target_foreign <repo> -> prints .githooks when the target holds foreign files
  local repo="$1" top target
  top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: no work tree means no arming either
  [[ -n "$top" ]] || return 0
  target="$top/.githooks"
  [[ -d "$target" ]] || return 0
  if ! hooks_layer_is_ours "$target"; then
    printf '%s' ".githooks"
  fi
  return 0
}

# THE CHAIN. Where a hook layer that is not from Setlist already runs, git
# runs one hooks directory and arming would switch the other layer off, so the
# refresh and the stamp CHAIN it: arm .githooks, record where the other layer runs as "hooks_chain"
# in .claude/sdd.json, and every Setlist git hook runs, in that layer, the hook of the same
# name after its own verdict (slh_chain_displaced in the library). Hook names Setlist
# does not stamp get the fixed pass-through file, so the commit-msg of a manager keeps
# running. These helpers are shared so the two delivery paths decide one way.
#
# The names git runs (githooks(5)). A pass-through is written only under one of these,
# never under a helper a manager keeps beside its hooks (the husky `h`, for one).
SETLIST_GIT_HOOK_NAMES="applypatch-msg pre-applypatch post-applypatch pre-commit pre-merge-commit prepare-commit-msg commit-msg post-commit pre-rebase post-checkout post-merge pre-push pre-receive update proc-receive post-receive post-update reference-transaction push-to-checkout pre-auto-gc \
post-rewrite sendemail-validate fsmonitor-watchman p4-changelist p4-prepare-changelist p4-post-changelist p4-pre-submit post-index-change"

# setlist_chain_value <repo> -> the value recorded as "hooks_chain": the configured
# core.hooksPath as git config holds it, or the literal "$GIT_DIR/hooks" when the
# setting is unset and the displaced layer is the git default directory.
setlist_chain_value() { # setlist_chain_value <repo>
  local hp
  hp="$(git -C "$1" config --get core.hooksPath 2>/dev/null || true)" # fail-open-ok: unset reads as the default directory, which is what git runs then
  if [[ -n "$hp" ]]; then printf '%s' "$hp"; else printf '%s' '$GIT_DIR/hooks'; fi
}

# setlist_chainable <repo> <dir> -> 0 when <dir> is a directory the chain can run from:
# present, listable, and not the .githooks of Setlist itself. Anything else keeps the refusal,
# because a layer the guard cannot see is one it cannot promise to run.
setlist_chainable() { # setlist_chainable <repo> <dir>
  local top
  [[ -n "$2" && -d "$2" && -r "$2" && -x "$2" ]] || return 1
  top="$(git -C "$1" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: no work tree means no arming, which the caller has already decided
  [[ -n "$top" ]] || return 1
  [[ -e "$top/.githooks" && "$2" -ef "$top/.githooks" ]] && return 1
  return 0
}

# setlist_chain_passthrough_names <dir> -> one per line, the git hook names <dir> carries
# as executable files that Setlist does not stamp itself.
setlist_chain_passthrough_names() { # setlist_chain_passthrough_names <dir>
  local n
  for n in $SETLIST_GIT_HOOK_NAMES; do
    case "$n" in pre-commit|pre-merge-commit|pre-push) continue ;; esac
    [[ -f "$1/$n" && -x "$1/$n" ]] && printf '%s\n' "$n"
  done
  return 0
}
