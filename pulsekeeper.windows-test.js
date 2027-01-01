// End-to-end test on real Windows: npm's own .cmd shims, fake CLIs and real Task Scheduler entries.
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

// It creates and removes the real `pulsekeeper` tasks, so it must never run on a person's machine.
if (process.platform !== 'win32' || !process.env.CI) throw new Error('run only on a Windows CI runner');

const root = path.join(process.env.RUNNER_TEMP, "pk test (Pat O'Brien)");
const data = path.join(root, 'data');
// Long enough that the task command passes the 261 characters `schtasks /TR` accepts.
const prefix = path.join(root, 'npm global folder for a very long windows account name', 'and a second long folder name');
const source = path.join(root, 'fake-clis');
const state = path.join(process.env.LOCALAPPDATA, 'agent-scripts', 'pulsekeeper');
const stable = path.join(process.env.LOCALAPPDATA, 'pulsekeeper', 'pulsekeeper');
for (const dir of [data, prefix, source]) fs.mkdirSync(dir, { recursive: true });

const fake = `#!/usr/bin/env node
const fs = require('node:fs');
const { spawnSync } = require('node:child_process');
const data = ${JSON.stringify(data)};
const args = process.argv.slice(2);
if (args[0] === '--version') console.log('fake 1.0');
else if (args[0] === 'auth') console.log('{"loggedIn": true}');
else if (args[0] !== 'login') {
  const probe = "Add-Type -Name W -Namespace P -MemberDefinition '[DllImport(\\"kernel32.dll\\")] public static extern System.IntPtr GetConsoleWindow();'; [P.W]::GetConsoleWindow().ToInt64()";
  const window = spawnSync('powershell', ['-NoProfile', '-Command', probe], { encoding: 'utf8' }).stdout.trim();
  fs.writeFileSync(data + '/' + (args[0] === 'exec' ? 'codex' : 'claude') + '.json', JSON.stringify({ args, window }));
  if (fs.existsSync(data + '/hang')) setTimeout(() => {}, 120000); else console.log('ok');
}
`;
fs.writeFileSync(path.join(source, 'fake.js'), fake);
fs.writeFileSync(path.join(source, 'package.json'), JSON.stringify({ name: 'pk-fake-clis', version: '1.0.0', bin: { claude: 'fake.js', codex: 'fake.js' } }));

const env = { ...process.env, Path: `${prefix};${process.env.Path || process.env.PATH}` };
delete env.PATH;
const sh = (command, extra = {}) => {
  const result = spawnSync(command, { shell: true, encoding: 'utf8', env: { ...env, ...extra }, timeout: 180000 });
  console.log(`> ${command}\n${result.stdout}${result.stderr}`);
  return { ...result, output: `${result.stdout}${result.stderr}` };
};
const ok = (command, extra) => { const result = sh(command, extra); assert.strictEqual(result.status, 0, command); return result.output; };
const pulsekeeper = (args, extra) => sh(`"${process.execPath}" "${stable}" ${args}`, extra);
const read = (file) => (fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : '');
const log = () => read(path.join(state, 'cron.log'));
const wait = (seconds) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, seconds * 1000);

// npm writes the same shims it writes for the real CLIs; `npm pack` plus `npm exec` is the npx path.
ok(`npm install --global --prefix "${prefix}" "${source}"`);
ok(`npm pack --pack-destination "${root}"`);
const tarball = path.join(root, fs.readdirSync(root).find((file) => file.endsWith('.tgz')));
assert.ok(fs.existsSync(path.join(prefix, 'claude.cmd')), 'npm made a .cmd shim');

ok(`npm exec --yes --package="${tarball}" -- pulsekeeper install --start now`);
assert.ok(fs.existsSync(stable), 'the scheduled copy exists');

for (const name of ['pulsekeeper', 'pulsekeeper-codex']) {
  const xml = ok(`schtasks /Query /TN ${name} /XML`);
  assert.match(xml, /<DisallowStartIfOnBatteries>false</);
  assert.match(xml, /<StopIfGoingOnBatteries>false</);
  assert.match(xml, /<StartWhenAvailable>true</);
  ok(`schtasks /Run /TN ${name}`);
}
for (let i = 0; i < 45 && !(/claude ok;/.test(log()) && /codex ok;/.test(log())); i++) wait(2);
console.log(log());
assert.match(log(), /claude ok;/, 'the scheduled Claude ping succeeded');
assert.match(log(), /codex ok;/, 'the scheduled Codex ping succeeded');
const claude = JSON.parse(read(path.join(data, 'claude.json')));
const codex = JSON.parse(read(path.join(data, 'codex.json')));
assert.strictEqual(claude.args[claude.args.indexOf('--tools') + 1], '', 'the empty --tools value survives cmd.exe');
assert.strictEqual(claude.args[claude.args.indexOf('--system-prompt') + 1], 'Respond exactly with: ok');
assert.ok(codex.args.includes('model_reasoning_effort="low"'), 'quotes survive cmd.exe');
assert.strictEqual(claude.window, '0', 'the Claude task opens no console window');
assert.strictEqual(codex.window, '0', 'the Codex task opens no console window');

assert.strictEqual(pulsekeeper('check').status, 0);
assert.match(pulsekeeper('triage').output, /claude\.cmd fake 1\.0/);

// The scheduled tasks must not take the due pings below.
for (const name of ['pulsekeeper', 'pulsekeeper-codex']) ok(`schtasks /Change /TN ${name} /DISABLE`);

// Git Bash reports npm's extensionless shell script, so install.sh passes that.
pulsekeeper('reset --start now');
assert.strictEqual(pulsekeeper(`ping --claude "${path.join(prefix, 'claude')}"`).status, 0);

// A CLI that hangs is stopped, including the process behind the shim.
fs.writeFileSync(path.join(data, 'hang'), '');
pulsekeeper('reset --start now');
assert.match(pulsekeeper(`ping --claude "${path.join(prefix, 'claude.cmd')}"`, { PULSEKEEPER_TIMEOUT_SECONDS: '10' }).output, /failed/);
const left = ok(`powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'node.exe' -and $_.CommandLine -like '*pk-fake-clis*' } | Measure-Object | ForEach-Object Count"`);
assert.strictEqual(left.trim(), '0', 'no fake CLI is left running');
const broken = pulsekeeper('check');
assert.notStrictEqual(broken.status, 0, 'check fails while pings fail');
assert.match(broken.output, /claude: the last 1 ping\(s\) failed/);
fs.rmSync(path.join(data, 'hang'));

// A scheduled ping has no window or stderr to read, so a startup failure must reach the log.
pulsekeeper('ping --claude C:\\missing\\claude.exe');
assert.match(log(), /claude executable not found/);

// A task made by 1.1.0 runs Node directly: check must find it and ask for a reinstall.
const old = spawnSync('schtasks', ['/Create', '/F', '/TN', 'pulsekeeper', '/SC', 'MINUTE', '/MO', '5', '/TR',
  `"${process.execPath}" "${stable}" ping --claude "${process.execPath}"`], { encoding: 'utf8' });
assert.strictEqual(old.status, 0, old.stderr);
ok('schtasks /Change /TN pulsekeeper /DISABLE');
fs.rmSync(path.join(state, 'last-run'), { force: true });
assert.match(pulsekeeper('check').output, /claude: there is no record of the schedule running/);

assert.strictEqual(pulsekeeper('remove').status, 0);
assert.notStrictEqual(sh('schtasks /Query /TN pulsekeeper').status, 0);
assert.notStrictEqual(sh('schtasks /Query /TN pulsekeeper-codex').status, 0);
const again = pulsekeeper('remove');
assert.strictEqual(again.status, 0);
assert.doesNotMatch(again.output, /ERROR/, 'removing twice shows no errors');

console.log('pulsekeeper Windows tests passed');
