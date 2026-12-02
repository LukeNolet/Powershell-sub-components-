#!/usr/bin/env node
/**
 * assemble-tool.mjs - build a tool from the shared components without copying by hand.
 *
 * Source of truth: github.com/LukeNolet/Powershell-sub-components- tools/assemble-tool.mjs
 * Run it from a checkout of this repository (it needs components/manifest.json and the
 * component files). Tools do not vendor it.
 *
 *   node tools/assemble-tool.mjs list [--admin recommended] [--group system]
 *       Components with version, Administrator need, PowerShell and Windows range.
 *
 *   node tools/assemble-tool.mjs add <Component...> --tool <tool repo folder> [--optional]
 *       Adds components (name with or without "Toolkit-") and every component they
 *       depend on to an existing tool: copies the files into its shared folder, embeds
 *       them into every launcher in toolkit.json in dependency order, and re-syncs.
 *       --optional also adds optional dependencies (for example Log for Activity).
 *
 *   node tools/assemble-tool.mjs new --name "Windows Update Diagnostic" --prefix Wud \
 *        --file Invoke-WindowsUpdateDiagnostic --dir ../Windows11-Update-Diagnostic \
 *        [--components Toolkit-OsInfo,Toolkit-ServiceState] [--admin recommended]
 *       Creates a new tool repository folder: launcher, an entry module with
 *       Invoke-<Prefix>Checks and Invoke-<Prefix>Tool (log, session guards, dependency
 *       check, running indicator, memory check), toolkit.json with functionPrefix, tests,
 *       README and CHANGELOG skeletons, the verify workflow and vendored tools.
 *
 * Files are written as ASCII with CRLF line endings. No dependencies: Node 18+.
 */
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const manifest = JSON.parse(fs.readFileSync(path.join(HERE, 'components/manifest.json'), 'utf8')).components;
const byName = new Map(manifest.map((c) => [c.name, c]));
const norm = (n) => (n.startsWith('Toolkit-') ? n : `Toolkit-${n}`);
const crlf = (t) => t.replace(/\r\n/g, '\n').replace(/\n/g, '\r\n');
const die = (m) => { console.error(`[FAIL] ${m}`); process.exit(1); };

const argv = process.argv.slice(2);
const cmd = argv.shift();
const opt = {};
const pos = [];
for (let i = 0; i < argv.length; i++) {
  if (argv[i].startsWith('--')) {
    const k = argv[i].slice(2);
    opt[k] = (argv[i + 1] && !argv[i + 1].startsWith('--')) ? argv[++i] : true;
  } else pos.push(argv[i]);
}

/** Components plus their dependencies, dependencies first. */
function resolve(requested, withOptional) {
  const out = [];
  const seen = new Set();
  const visit = (n, trail) => {
    if (seen.has(n)) return;
    const c = byName.get(n);
    if (!c) die(`unknown component ${n} (node tools/assemble-tool.mjs list)`);
    if (trail.includes(n)) die(`dependency cycle: ${[...trail, n].join(' -> ')}`);
    for (const d of [...c.dependsOn, ...(withOptional ? c.optionalDependsOn : [])]) visit(d, [...trail, n]);
    seen.add(n);
    out.push(n);
  };
  requested.forEach((r) => visit(norm(r), []));
  return out;
}

function sharedDirOf(tool) {
  for (const d of ['components/shared', 'modular/lib/components']) {
    if (fs.existsSync(path.join(tool, d))) return d;
  }
  return 'components/shared';
}

function embed(tool, rel, names, sharedDir) {
  const p = path.join(tool, rel);
  const lines = fs.readFileSync(p, 'latin1').replace(/\r\n/g, '\n').split('\n');
  const have = new Set(lines.map((l) => l.match(/^# >>> COMPONENT (\S+)/)).filter(Boolean).map((m) => path.posix.basename(m[1], '.ps1')));
  const add = names.filter((n) => !have.has(n));
  if (!add.length) return 0;
  let at = -1;
  lines.forEach((l, i) => { const m = l.match(/^# <<< COMPONENT (\S+)/); if (m && /Toolkit-[A-Za-z0-9]+\.ps1$/.test(m[1])) at = i + 1; });
  if (at < 0) {
    const s = lines.indexOf('#===PS1_START===');
    if (s < 0) die(`${rel}: no #===PS1_START=== marker`);
    at = s + 1;
    while (at < lines.length && /^(Set-StrictMode|\$ErrorActionPreference|param\(|\s*$|#(?! >>>))/.test(lines[at])) at++;
  }
  const block = add.flatMap((n) => [`# >>> COMPONENT ${sharedDir}/${n}.ps1`, `# <<< COMPONENT ${sharedDir}/${n}.ps1`]);
  lines.splice(at, 0, ...block);
  fs.writeFileSync(p, crlf(lines.join('\n')), 'latin1');
  return add.length;
}

function copyComponents(tool, names, sharedDir) {
  fs.mkdirSync(path.join(tool, sharedDir), { recursive: true });
  for (const n of names) {
    fs.copyFileSync(path.join(HERE, byName.get(n).path), path.join(tool, sharedDir, `${n}.ps1`));
  }
}

function runNode(tool, script) {
  const local = path.join(tool, 'tools', script);
  if (!fs.existsSync(local)) die(`${local} not found; copy the vendored tools first`);
  execFileSync('node', [local], { cwd: tool, stdio: 'inherit' });
}

if (cmd === 'list') {
  for (const c of manifest) {
    if (opt.admin && c.admin !== opt.admin) continue;
    if (opt.group && c.group !== opt.group) continue;
    const dep = c.dependsOn.map((d) => d.replace('Toolkit-', '')).join(',') || '-';
    console.log(`${c.name.padEnd(28)} ${c.version.padEnd(6)} admin=${c.admin.padEnd(11)} ps ${c.powershell.min}-${c.powershell.max} build>=${c.windows.minBuild}  needs: ${dep}`);
  }
} else if (cmd === 'add') {
  const tool = path.resolve(String(opt.tool || '.'));
  const cfg = JSON.parse(fs.readFileSync(path.join(tool, 'toolkit.json'), 'utf8'));
  const names = resolve(pos, !!opt.optional);
  const sharedDir = sharedDirOf(tool);
  copyComponents(tool, names, sharedDir);
  let n = 0;
  for (const rel of cfg.launcherFiles || []) n += embed(tool, rel, names, sharedDir);
  runNode(tool, 'sync-components.mjs');
  console.log(`[ OK ] ${names.length} component(s) in ${sharedDir}, ${n} new embed block(s). Next: update README, CHANGELOG and tests.`);
} else if (cmd === 'new') {
  for (const k of ['name', 'prefix', 'file', 'dir']) if (!opt[k] || opt[k] === true) die(`--${k} is required`);
  const prefix = String(opt.prefix);
  if (!/^[A-Z][a-z]+$/.test(prefix)) die('--prefix must be one capital letter then lower-case letters, for example Wud');
  const tool = path.resolve(String(opt.dir));
  if (fs.existsSync(tool) && fs.readdirSync(tool).length) die(`${tool} exists and is not empty`);
  const file = String(opt.file);
  const adminMode = ['None', 'Recommended', 'Required'].find((a) => a.toLowerCase() === String(opt.admin || 'recommended').toLowerCase()) || 'Recommended';
  const base = ['SafeHelpers', 'Log', 'ScrollbackReplay', 'SessionGuards', 'Activity', 'Confirm', 'MemoryCheck', 'DependencyCheck'];
  const extra = String(opt.components || '').split(',').map((s) => s.trim()).filter(Boolean);
  const names = resolve([...base, ...extra], true);
  const sharedDir = 'components/shared';
  const read = (p) => fs.readFileSync(path.join(HERE, p), 'latin1');
  const put = (rel, text) => { const p = path.join(tool, rel); fs.mkdirSync(path.dirname(p), { recursive: true }); fs.writeFileSync(p, crlf(text), 'latin1'); };

  // Vendored tools, workflow and rules.
  for (const f of ['check-shared-drift.mjs', 'sync-components.mjs', 'sync-launcher.mjs', 'verify-toolkit.mjs', 'Test-ToolkitLaunchers.ps1', 'Test-ToolkitSyntax.ps1']) {
    fs.mkdirSync(path.join(tool, 'tools'), { recursive: true });
    fs.copyFileSync(path.join(HERE, 'tools', f), path.join(tool, 'tools', f));
  }
  fs.copyFileSync(path.join(HERE, 'launcher/launcher-block.cmd'), path.join(tool, 'tools/launcher-block.cmd'));
  fs.mkdirSync(path.join(tool, '.github/workflows'), { recursive: true });
  fs.copyFileSync(path.join(HERE, 'tools/workflow-template/verify-toolkit.yml'), path.join(tool, '.github/workflows/verify-toolkit.yml'));
  fs.copyFileSync(path.join(HERE, '.gitattributes'), path.join(tool, '.gitattributes'));
  fs.copyFileSync(path.join(HERE, 'LICENSE'), path.join(tool, 'LICENSE'));
  put('.gitignore', 'node_modules/\ndist/\nlogs/\n');

  // Entry module: the host-callable Checks entry and the standalone session entry.
  const px = prefix;
  put(`components/${px}-Main.ps1`, `# ============================================================================
# Component : ${px}-Main
# Version   : 1.0.0
# Requires  : Windows PowerShell 5.1 or PowerShell 7.x, Set-StrictMode 2.0 safe
# Depends on: every shared component embedded in ${file}.cmd
# Purpose   : Entry points of ${opt.name}.
#               Invoke-${px}Checks - the work only: returns Tool, ExitCode, Result and the
#                   findings. No log, guards, prompts or exit, so a host can call it.
#               Invoke-${px}Tool - the standalone session: log, session guards,
#                   dependency check, running indicator, memory check, then the checks.
# ============================================================================
Set-StrictMode -Version 2.0

function Invoke-${px}Checks {
    Set-ToolkitActivityStep -Step 1 -Label 'First check'
    Write-ToolkitTrace 'CHECK' 'replace this with the tool''s checks'
    # Add one Get-${px}... function per check, in its own file under components/.
    return [PSCustomObject]@{ Tool = '${opt.name}'; ExitCode = 0; Result = 'Completed'; Findings = @() }
}

function Invoke-${px}Tool {
    $nonInteractive = ($env:TOOLKIT_NONINTERACTIVE -eq '1')
    $exitCode = 1
    $result = 'Failed'
    $env:LOG_FILE = [string](Initialize-ToolkitLog -PreferredDir $env:SCRIPT_DIR -Prefix '${file}')
    try {
        [void](Enter-ToolkitSessionGuards -AllowScroll ($env:TOOLKIT_ALLOW_SCROLL -eq '1') -NonInteractive $nonInteractive)
        Write-ToolkitLog ('${opt.name} v' + $env:TOOL_VERSION) 'Cyan'
        $dep = Test-ToolkitDependencies -ToolName '${opt.name}' -MinimumBuild 10240 -Admin ${adminMode}
        Write-ToolkitDependencyReport -Result $dep
        if (-not $dep.Ok) { $exitCode = 1; return }
        Start-ToolkitActivity -Name '${opt.name}' -TotalSteps 1
        $null = Test-ToolkitFreeMemory -MinimumMB 256 -RecommendedMB 512 -Purpose '${opt.name}'
        $r = Invoke-${px}Checks
        $exitCode = $r.ExitCode
        $result = $r.Result
    } catch {
        Write-ToolkitError $_ 'Invoke-${px}Tool'
        Write-ToolkitLog ('[ERROR] ' + $_.Exception.Message) 'Red'
        $exitCode = 1
        $result = 'Failed'
    } finally {
        Stop-ToolkitActivity -Result $result
        Stop-ToolkitLog -ExitCode $exitCode
        Exit-ToolkitSessionGuards
        if (-not $nonInteractive) { Wait-ToolkitExitKey -PausedFlagPath $env:TOOLKIT_PAUSED_FLAG }
        $global:TOOLKIT_EXIT_CODE = $exitCode
    }
}
`);

  // Launcher: the template head, then a payload that only lists what to embed.
  const tpl = read('launcher/Toolkit-Launcher.template.cmd').replace(/\r\n/g, '\n');
  const head = tpl.slice(0, tpl.indexOf('#===PS1_START==='));
  const setVar = (t, k, v) => t.replace(new RegExp(`^set "${k}=.*"$`, 'm'), `set "${k}=${v}"`);
  let h = head;
  h = h.replace(/Toolkit launcher template - copy this file to start a new tool/, `${opt.name} (assembled by tools/assemble-tool.mjs)`);
  h = setVar(h, 'TOOL_NAME', opt.name);
  h = setVar(h, 'TOOL_VERSION', '1.0.0');
  h = setVar(h, 'TOOL_TITLE', `${opt.name} v1.0.0`);
  h = setVar(h, 'TOOL_ADMIN_REASON', 'Administrator rights give complete results.');
  h = setVar(h, 'TOOL_SWITCHES', '');
  h = h.replace(/^:: Version : .*$/m, ':: Version : 1.0.0');
  const markers = [
    ...names.map((n) => `# >>> COMPONENT ${sharedDir}/${n}.ps1\n# <<< COMPONENT ${sharedDir}/${n}.ps1`),
    `# >>> COMPONENT components/${px}-Main.ps1\n# <<< COMPONENT components/${px}-Main.ps1`,
  ].join('\n');
  put(`${file}.cmd`, `${h}#===PS1_START===\nSet-StrictMode -Version 2.0\n$ErrorActionPreference = 'Stop'\n\n${markers}\n\nInvoke-${px}Tool\n`);
  put('toolkit.json', JSON.stringify({
    tool: opt.name, launcherFiles: [`${file}.cmd`], versionFiles: ['CHANGELOG.md'], ignore: ['node_modules/', 'dist/'], functionPrefix: px,
  }, null, 2) + '\n');
  copyComponents(tool, names, sharedDir);
  put('CHANGELOG.md', `# Changelog\n\nAll notable changes to ${opt.name} are listed here, newest first.\n\n## [1.0.0] - ${new Date().toISOString().slice(0, 10)}\n\n### Added\n- First version, assembled from the shared components with tools/assemble-tool.mjs.\n`);
  put('README.md', `# ${opt.name}\n\nTODO: what it checks, every output and report, exit codes, switches. Every feature must be\ndocumented here in the same pull request that adds it.\n\n## How it is built\n\n- \`${file}.cmd\` is standalone: the shared launcher block plus a PowerShell payload that\n  embeds \`components/shared/*.ps1\` (verbatim copies of\n  [Powershell-sub-components-](https://github.com/LukeNolet/Powershell-sub-components-)) and\n  \`components/${px}-Main.ps1\`. Edit \`components/\`, then run \`node tools/sync-components.mjs\`.\n- Every function this tool defines uses the \`${px}\` prefix (\`functionPrefix\` in \`toolkit.json\`).\n- \`Invoke-${px}Checks\` is the host entry; \`Invoke-${px}Tool\` is the standalone session.\n- Logs: \`logs\\\\\` next to the script, very verbose, never shown in the terminal.\n\n## Sources\n\n- TODO: list every source used, in the format \`- [Title](URL) - Publisher: what it backs.\`\n\n## License\n\nMIT, see [LICENSE](LICENSE).\n`);
  put(`tests/${px}.Tests.ps1`, `# Pester 5 tests for components\\${px}-Main.ps1. Mock every call that reads or changes the PC.\nBeforeAll {\n    $root = Split-Path -Parent $PSScriptRoot\n    . (Join-Path $root 'components/${px}-Main.ps1')\n    function Set-ToolkitActivityStep { param($Step, $Label) }\n    function Write-ToolkitTrace { param($Category, $Message) }\n}\n\nDescribe 'Invoke-${px}Checks' {\n    It 'returns a result object' {\n        $r = Invoke-${px}Checks\n        $r.ExitCode | Should -Be 0\n    }\n}\n`);
  runNode(tool, 'sync-components.mjs');
  runNode(tool, 'sync-launcher.mjs');
  console.log(`[ OK ] created ${tool}. Next: write the checks, run node tools/verify-toolkit.mjs, then document everything in README.md.`);
} else {
  console.log('Usage: node tools/assemble-tool.mjs list | add <Component...> --tool <dir> | new --name ... --prefix ... --file ... --dir ...');
  process.exit(cmd ? 1 : 0);
}
