#!/usr/bin/env node
// Builds the prompt and terminal themes from Esper Themes, so the shell, the
// terminal and VS Code agree on what a color is.
//
//   zsh/.zsh/p10k-themes/        powerlevel10k palettes (applied by p10k-theme.zsh)
//   terminal/iterm2/             profiles, and presets to import by hand
//   terminal/ghostty/themes/     themes
//   terminal/kitty/              themes
//   terminal/alacritty/          themes
//   terminal/windows-terminal/   color schemes, as a settings fragment
//   terminal/tmux/themes/        status bar, borders and messages
//   terminal/delta/              diff colors for git's pager, one feature a theme
//
// Usage: node scripts/build-terminal-themes.js [themes-dir]
//
// Without an argument the themes come from ~/projects/esper-themes/themes,
// or failing that from the newest esper-themes extension VS Code has installed.

const fs = require("fs");
const os = require("os");
const path = require("path");
const crypto = require("crypto");

const ROOT = path.join(__dirname, "..");

// The prompt's colors, by theme. A name is one of the terminal's sixteen
// ("Yellow", "BrightBlue"), or a "surface" (the status bar's background).
// Neighbors on the prompt are os > dir > git, so those three have to differ.
// Q and Mix are left out: they are made on demand, and as shipped they are
// LCARS and Helix again.
const THEMES = {
  LCARS: { os: "Yellow", dir: "Magenta", clean: "Blue", modified: "BrightYellow", conflict: "BrightRed", info: "Cyan", muted: "White" },
  Replicant: { os: "Cyan", dir: "Blue", clean: "Green", modified: "Yellow", conflict: "Red", info: "Blue", muted: "White" },
  Oblivion: { os: "BrightWhite", dir: "Cyan", clean: "Green", modified: "Yellow", conflict: "Red", info: "Blue", muted: "White" },
  Synthwave: { os: "Magenta", dir: "Cyan", clean: "Blue", modified: "Yellow", conflict: "Red", info: "BrightBlue", muted: "White" },
  Tomcat: { os: "White", dir: "BrightWhite", clean: "Cyan", modified: "Yellow", conflict: "Red", info: "Green", muted: "White" },
  Fellowship: { os: "Green", dir: "surface", clean: "Green", modified: "Yellow", conflict: "Red", info: "Blue", muted: "White" },
  Cooper: { os: "Cyan", dir: "Blue", clean: "Green", modified: "Yellow", conflict: "Red", info: "Blue", muted: "White" },
  Razorback: { os: "Cyan", dir: "Blue", clean: "Green", modified: "Yellow", conflict: "Red", info: "Blue", muted: "White" },
  Bluey: { os: "White", dir: "surface", clean: "Green", modified: "Yellow", conflict: "Red", info: "Magenta", muted: "White" },
  "Bluey Night": { os: "Magenta", dir: "Cyan", clean: "Green", modified: "Yellow", conflict: "Red", info: "Blue", muted: "White" },
  Helix: { os: "Cyan", dir: "Magenta", clean: "Green", modified: "Yellow", conflict: "Red", info: "Blue", muted: "White" },
};

// Diffs are green and red, whatever those are in the theme. In LCARS the two are
// nearly the same color, so its additions are blue.
const DIFF = { LCARS: { plus: "Blue", minus: "BrightRed" } };

const ANSI = ["Black", "Red", "Green", "Yellow", "Blue", "Magenta", "Cyan", "White"];
const SIXTEEN = [...ANSI, ...ANSI.map((name) => `Bright${name}`)];
const AA = 4.5;

function findThemes() {
  if (process.argv[2]) return path.resolve(process.argv[2]);
  const source = path.join(os.homedir(), "projects", "esper-themes", "themes");
  if (fs.existsSync(source)) return source;
  const extensions = path.join(os.homedir(), ".vscode", "extensions");
  const installed = fs.existsSync(extensions)
    ? fs
        .readdirSync(extensions)
        .filter((name) => name.startsWith("esperinnovations.esper-themes-"))
        .sort((a, b) => a.localeCompare(b, undefined, { numeric: true }))
    : [];
  if (!installed.length) throw new Error("Esper Themes not found: pass the themes directory");
  return path.join(extensions, installed[installed.length - 1], "themes");
}

// ---- color math -----------------------------------------------------------

const channels = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
const toHex = (rgb) => "#" + rgb.map((v) => Math.round(v).toString(16).padStart(2, "0")).join("").toUpperCase();

// Terminals have no alpha: flatten a translucent color onto what it sits on.
function flatten(hex, under) {
  if (hex.length < 9) return hex.toUpperCase();
  const alpha = parseInt(hex.slice(7, 9), 16) / 255;
  const below = channels(under);
  return toHex(channels(hex).map((v, i) => v * alpha + below[i] * (1 - alpha)));
}

const mix = (top, under, amount) => {
  const below = channels(under);
  return toHex(channels(top).map((v, i) => v * amount + below[i] * (1 - amount)));
};

function luminance(hex) {
  const [r, g, b] = channels(hex).map((v) => {
    const c = v / 255;
    return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function contrast(a, b) {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (hi + 0.05) / (lo + 0.05);
}

// ---- reading a theme --------------------------------------------------------

function readTheme(dir, name) {
  const file = path.join(dir, `${name.replace(/ /g, "-")}-color-theme.json`);
  const { colors, type } = JSON.parse(fs.readFileSync(file, "utf8"));
  const bg = colors["terminal.background"] || colors["editor.background"];
  const fg = colors["terminal.foreground"] || colors["editor.foreground"];
  const ansi = {};
  for (const key of SIXTEEN) ansi[key] = flatten(colors[`terminal.ansi${key}`], bg);
  return {
    name,
    slug: name.toLowerCase().replace(/ /g, "-"),
    light: type === "light",
    bg: flatten(bg, bg),
    fg: flatten(fg, bg),
    cursor: flatten(colors["terminalCursor.foreground"] || colors["editorCursor.foreground"] || fg, bg),
    selection: flatten(colors["terminal.selectionBackground"] || colors["editor.selectionBackground"], bg),
    surface: flatten(colors["statusBar.background"], bg),
    ansi,
  };
}

// ---- writers ------------------------------------------------------------------

const made = [];
function write(file, text) {
  const full = path.join(ROOT, file);
  fs.mkdirSync(path.dirname(full), { recursive: true });
  fs.writeFileSync(full, text);
  made.push(file);
}

const NOTE = "Built from Esper Themes by scripts/build-terminal-themes.js.";

function p10k(t) {
  const lines = [];
  const inks = {};
  for (const [role, pick] of Object.entries(THEMES[t.name])) {
    const back = pick === "surface" ? t.surface : t.ansi[pick];
    const ink = contrast(t.bg, back) >= contrast(t.fg, back) ? t.bg : t.fg;
    const ratio = contrast(ink, back);
    if (ratio < AA) throw new Error(`${t.name}: ${role} text is ${ratio.toFixed(2)}:1 on ${back}`);
    inks[role] = ink;
    lines.push(`  ${role.padEnd(14)}'${back}'`, `  ${`${role}_ink`.padEnd(14)}'${ink}'`);
  }
  // The git text is one color whatever the state (see p10k-theme.zsh).
  if (inks.clean !== inks.modified || inks.clean !== inks.conflict) throw new Error(`${t.name}: git states need one ink`);
  // The frame and the $ sign are drawn on the terminal's own background.
  const line = THEMES[t.name].os === "surface" ? t.fg : t.ansi[THEMES[t.name].os];
  lines.push(`  ${"frame".padEnd(14)}'${line}'`);
  lines.push(`  ${"ok".padEnd(14)}'${t.ansi.Green}'`, `  ${"error".padEnd(14)}'${t.ansi.Red}'`);
  write(
    `zsh/.zsh/p10k-themes/${t.slug}.zsh`,
    `# ${t.name}, for powerlevel10k. ${NOTE}\n# Colors only: ../p10k-theme.zsh puts them on the prompt.\ntypeset -gA p10k_palette=(\n${lines.join("\n")}\n)\n`
  );
}

const itermColor = (hex) => {
  const [r, g, b] = channels(hex).map((v) => Number((v / 255).toFixed(6)));
  return { "Color Space": "sRGB", "Red Component": r, "Green Component": g, "Blue Component": b, "Alpha Component": 1 };
};

function itermColors(t) {
  const out = {};
  SIXTEEN.forEach((key, i) => (out[`Ansi ${i} Color`] = itermColor(t.ansi[key])));
  out["Background Color"] = itermColor(t.bg);
  out["Foreground Color"] = itermColor(t.fg);
  out["Bold Color"] = itermColor(t.fg);
  out["Cursor Color"] = itermColor(t.cursor);
  out["Cursor Text Color"] = itermColor(t.bg);
  out["Selection Color"] = itermColor(t.selection);
  out["Selected Text Color"] = itermColor(t.fg);
  return out;
}

function itermPreset(t) {
  const body = Object.entries(itermColors(t))
    .map(([key, color]) => {
      const parts = Object.entries(color)
        .map(([k, v]) => `\t\t<key>${k}</key>\n\t\t${typeof v === "string" ? `<string>${v}</string>` : `<real>${v}</real>`}`)
        .join("\n");
      return `\t<key>${key}</key>\n\t<dict>\n${parts}\n\t</dict>`;
    })
    .join("\n");
  write(
    `terminal/iterm2/presets/Esper ${t.name}.itermcolors`,
    `<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<!-- ${NOTE} -->\n<plist version="1.0">\n<dict>\n${body}\n</dict>\n</plist>\n`
  );
}

// iTerm2 knows a profile by its Guid, so it has to stay the same between builds.
function guid(text) {
  const h = crypto.createHash("sha1").update(`esper-terminal/${text}`).digest("hex").toUpperCase();
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-5${h.slice(13, 16)}-A${h.slice(17, 20)}-${h.slice(20, 32)}`;
}

function ghostty(t) {
  const palette = SIXTEEN.map((key, i) => `palette = ${i}=${t.ansi[key]}`).join("\n");
  write(
    `terminal/ghostty/themes/Esper ${t.name}`,
    `# ${NOTE}\n${palette}\nbackground = ${t.bg}\nforeground = ${t.fg}\ncursor-color = ${t.cursor}\ncursor-text = ${t.bg}\nselection-background = ${t.selection}\nselection-foreground = ${t.fg}\n`
  );
}

function kitty(t) {
  const palette = SIXTEEN.map((key, i) => `color${i} ${t.ansi[key]}`).join("\n");
  write(
    `terminal/kitty/${t.slug}.conf`,
    `# Esper ${t.name}. ${NOTE}\nforeground ${t.fg}\nbackground ${t.bg}\ncursor ${t.cursor}\ncursor_text_color ${t.bg}\nselection_foreground ${t.fg}\nselection_background ${t.selection}\n${palette}\n`
  );
}

function alacritty(t) {
  const group = (prefix) => ANSI.map((key) => `${key.toLowerCase()} = "${t.ansi[prefix + key]}"`).join("\n");
  write(
    `terminal/alacritty/${t.slug}.toml`,
    `# Esper ${t.name}. ${NOTE}\n[colors.primary]\nbackground = "${t.bg}"\nforeground = "${t.fg}"\n\n[colors.cursor]\ntext = "${t.bg}"\ncursor = "${t.cursor}"\n\n[colors.selection]\ntext = "${t.fg}"\nbackground = "${t.selection}"\n\n[colors.normal]\n${group("")}\n\n[colors.bright]\n${group("Bright")}\n`
  );
}

function tmux(t) {
  const { os: accent, dir, conflict } = THEMES[t.name];
  const pick = (role) => (role === "surface" ? t.surface : t.ansi[role]);
  const on = (back) => `bg=${back},fg=${contrast(t.bg, back) >= contrast(t.fg, back) ? t.bg : t.fg}`;
  const bar = mix(t.fg, t.bg, 0.1);
  write(
    `terminal/tmux/themes/${t.slug}.conf`,
    `# Esper ${t.name}. ${NOTE}
set -g status-style "bg=${bar},fg=${t.fg}"
set -g status-left-style "${on(pick(accent))},bold"
set -g status-right-style "${on(pick(dir))}"
set -g window-status-style "bg=${bar},fg=${t.fg}"
set -g window-status-current-style "${on(pick(accent))},bold"
set -g window-status-activity-style "bg=${bar},fg=${t.ansi.Red}"
set -g window-status-bell-style "${on(pick(conflict))}"
set -g pane-border-style "fg=${mix(t.fg, t.bg, 0.3)}"
set -g pane-active-border-style "fg=${pick(accent)}"
set -g message-style "${on(pick(accent))}"
set -g message-command-style "${on(pick(dir))}"
set -g mode-style "bg=${t.selection},fg=${t.fg}"
set -g display-panes-active-colour "${pick(accent)}"
set -g clock-mode-colour "${pick(accent)}"
`
  );
}

// The code keeps the terminal's own sixteen colors ("ansi"); only what marks a
// line as added or removed comes from here.
function delta(t) {
  const { plus, minus } = DIFF[t.name] || { plus: "Green", minus: "Red" };
  const [add, del] = [t.ansi[plus], t.ansi[minus]];
  const quiet = mix(t.fg, t.bg, 0.55);
  const accent = t.ansi[THEMES[t.name].os];
  return `[delta "esper-${t.slug}"]
	${t.light ? "light" : "dark"} = true
	syntax-theme = ansi
	plus-style = "syntax ${mix(add, t.bg, 0.16)}"
	plus-emph-style = "syntax ${mix(add, t.bg, 0.36)}"
	minus-style = "syntax ${mix(del, t.bg, 0.16)}"
	minus-emph-style = "syntax ${mix(del, t.bg, 0.36)}"
	line-numbers-plus-style = "${add}"
	line-numbers-minus-style = "${del}"
	line-numbers-zero-style = "${quiet}"
	line-numbers-left-style = "${quiet}"
	line-numbers-right-style = "${quiet}"
	file-style = "bold ${accent}"
	file-decoration-style = "${accent} ul"
	hunk-header-style = "file line-number syntax"
	hunk-header-decoration-style = "${quiet} box"
`;
}

// Windows Terminal says "purple" where everyone else says magenta.
function windowsScheme(t) {
  const out = { name: `Esper ${t.name}`, background: t.bg, foreground: t.fg, cursorColor: t.cursor, selectionBackground: t.selection };
  for (const key of SIXTEEN) {
    const word = key.replace("Magenta", "Purple");
    out[word[0].toLowerCase() + word.slice(1)] = t.ansi[key];
  }
  return out;
}

// ---- main -----------------------------------------------------------------------

const dir = findThemes();
const themes = Object.keys(THEMES).map((name) => readTheme(dir, name));
for (const t of themes) {
  p10k(t);
  itermPreset(t);
  ghostty(t);
  kitty(t);
  alacritty(t);
  tmux(t);
}
write("terminal/delta/esper.gitconfig", `# ${NOTE}\n# .gitconfig includes this and picks one; DELTA_FEATURES, which \`theme\` sets, wins.\n${themes.map(delta).join("\n")}`);
write(
  "terminal/iterm2/esper-profiles.json",
  JSON.stringify({ Profiles: themes.map((t) => ({ Name: `Esper ${t.name}`, Guid: guid(t.slug), "Dynamic Profile Parent Name": "Default", Tags: ["Esper"], "Use Separate Colors for Light and Dark Mode": false, ...itermColors(t) })) }, null, 2) + "\n"
);
write("terminal/windows-terminal/esper.json", JSON.stringify({ schemes: themes.map(windowsScheme) }, null, 2) + "\n");
console.log(`${themes.length} themes, ${made.length} files, from ${dir}`);
