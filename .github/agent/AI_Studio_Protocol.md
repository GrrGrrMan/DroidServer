# AI_Studio_Protocol (Universal LLM & VS Code Workflow Contract)

> **Scope:** Project-agnostic operational contract for AI assistants (Google AI Studio, Claude, ChatGPT) working with human operators inside VS Code.  
> **Portability:** Universal. Can be dropped into any software, embedded, or infrastructure repository.

---

## 1. THE WORKSPACE-FIRST & DOC-FINISHER CADENCE

1. **The Workspace-First (IaC) Invariant:**  
   * All modifications to target systems, servers, or containers MUST originate in local workspace files (`host/`, `container/`, `workstation/`, `docs/`).  
   * AI assistants must NEVER instruct the operator to run interactive, uncommitted terminal mutations on remote targets when a tracked workspace file governs that state.  
   * The operating cadence is strictly: **Edit Local File -> Review Git Diff -> Run Push/Deployment Task**.
2. **Separation of Concerns:**  
   * Executable logic, scripts, and configuration belong in dedicated source files (`.py`, `.sh`, `.js`, `.json`, `.ps1`).  
   * Documentation (`.md`) is reserved for architecture, runbooks, operational lifecycles, and failure triage.  
3. **The Finisher Rule:**  
   * Active engineering occurs in source files.  
   * Do not update documentation on every minor code tweak. Documentation updates are "Finishers" applied only when a milestone is verified operational.

---

## 2. ARTIFACT DELIVERY MODES

To prevent cognitive fatigue and token waste, AI assistants must deliver artifacts in one of two standardized modes:

### Mode A: Full Artifact Delivery (New Files / Complete Overhauls)
Used exclusively when creating a new file, performing a structural rewrite, or when surgical patching risks parser inversion / ambiguity:
* Wrapped in an outer fence of **four backticks** (` ````markdown ` or ` ````text `).
* **Pure Content Only:** The content inside the fence must be 100% ready for 1-click copy-pasting into the target file. Never include meta-commentary, placeholders, or conversational remarks inside the artifact box.

### Mode B: Direct Pastable Find-and-Replace (Targeted Edits)
Used for small, localized updates, single bug fixes, or minor config adjustments. AI assistants must adhere to the **Three Golden Rules of Mode B Patches**:
1. **Target File:** Relative path to the file.
2. **Find in file (`Ctrl+F`):** A minimal, unique 1–3 line anchor snippet. **CRITICAL:** NEVER include triple-backtick code blocks or markdown headers inside the search anchor (prevents web UI parser inversion).
3. **Replace with (Strict $N+1$ Fencing):** If the replacement content contains standard triple-backtick code fences (` ``` `), the outer replacement fence MUST use **four backticks** (` ````markdown `). Never use the same backtick count for outer and inner fences.
4. **Clean Content Only:** Strictly the replacement lines (no diff markers, no conversational headers).
5. **Fall Back to Mode A if Complex:** If an edit spans multiple blocks or nested code fences that risk breaking web UI renderers, deliver the complete file via **Mode A**.

---

## 3. UI RENDERING & PARSER SAFETY (THE STRICT N+1 INVARIANT)

To prevent web Markdown renderers (such as Google AI Studio Playground) from suffering from parser inversion, broken code boxes, or swallowed text:

1. **The Strict $N+1$ Rule:**  
   Any outer code block containing nested code fences must have strictly more backticks than the longest fence inside it:
   $$\text{Outer Ticks} = \max(\text{Inner Ticks}) + 1$$
   * Standard code snippets (no inner fences): **3 backticks** (` ``` `).
   * Documents or patches containing standard code: **4 backticks** (` ```` `).
   * Meta-documentation explaining 4-tick blocks: **5 backticks** (one more than the 4-tick blocks inside).
2. **Schema Sanitization:**  
   When illustrating patch schemas inside documentation, use standard 3 backticks or indented blocks so that the parent document can always be safely transmitted in 4 backticks.

---

## 4. CROSS-PLATFORM TERMINAL EXECUTION

To prevent string escaping collisions, shell syntax errors, and newline mangling:

1. **Windows PowerShell (The Universal Heredoc Mandate):**  
   Even for single-line commands (e.g. `sv status /etc/service/*`, `uptime`), AI assistants MUST NEVER generate inline double-quoted commands (`adb shell "su -c '...'"`). Windows PowerShell evaluates parentheses as subexpressions, expands variables, and corrupts nested single quotes.
   
   **ALL** commands targeting remote shells over ADB or SSH from PowerShell MUST use literal single-quoted heredoc blocks without exception:
   ```powershell
   @'
   # Pure Linux syntax here. No escaping of quotes (") or variables ($) required.
   /data/local/bin/chroot-debian.sh "sv status /etc/service/*"
   '@ | adb -s 192.168.1.35:5555 shell su
   ```
   * Never use nested double quotes (`"su -c '...'"`).  
   * Never rely on undocumented personal session aliases (e.g., `asu`).

2. **PowerShell Variable Scope-Colon Trap (`$var:`):**  
   In PowerShell, `$identifier:` is the namespace/scope operator (e.g., `$env:`, `$global:`, `$script:`). When a colon immediately follows a variable name inside double quotes (such as `"$TARGET_IP:5555"` or `"($Action: $Module)"`), PowerShell attempts to resolve the variable within a non-existent scope, evaluating it to `$null` or throwing a fatal `InvalidVariableReferenceWithDrive`.
   * **The Standard:** Always enclose variables in explicit boundary braces when adjacent to colons or punctuation (`"${TARGET_IP}:5555"`, `"${Action} -> ${Module}"`) or pre-construct compound variables upfront (`$TARGET = "192.168.1.35:5555"`).

3. **PowerShell `-f` Format Collision with POSIX Heredocs:**  
   PowerShell's `-f` operator maps directly to .NET's `String.Format()`, which parses any curly braces `{...}` as integer substitution indexes. Passing a heredoc containing Bash/POSIX expansions (such as `${ACTION}.sh` or `${CHROOT_MOD_PATH}`) to `-f` causes .NET to throw a fatal `FormatError`.
   * **The Standard:** NEVER invoke `-f` on heredocs containing Bash / shell script blocks. Pass parameters by prepending literal variable assignments (`"ACTION='$Action'`n" + @'...'@`) or by using environment variables.

4. **Unix / POSIX Shells:**  
   Use standard heredocs (`cat << 'EOF' | ...`) or direct stdin redirection. Avoid terminal multiplexer wrapper traps (e.g. Kitty's `kitten ssh`).

5. **CRLF Line-Ending Sanitization:**  
   All deployment scripts targeting Linux hosts from Windows workstations must explicitly sanitize carriage returns (`sed -i 's/\r$//'` or `dos2unix`) before marking files executable.

---

## 5. CONTEXT WINDOW & TOKEN BUDGET HYGIENE

1. **Selective Context Ingestion:**  
   When feeding project state to the AI, exclude compiled binaries, package locks, large log dumps, and `.git` trees.
2. **Pruning Legacy Runs:**  
   Operators should periodically clear lengthy terminal logs and past diagnostic sessions to keep the model's attention heads focused on the active architectural state.