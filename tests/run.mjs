// Headless test runner for Bank-o-Robux server modules.
// Usage: node tests/run.mjs
// Needs the Luau CLI (`luau`) in PATH, or set LUAU_BIN to its full path.
// The runner bundles tests with the real Luau module sources and runs them in Luau
// with a small Roblox shim (mock script tree, fake DataStore, fake clock, fake wait).

import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");

const modulePaths = [
	"src/shared/Types.luau",
	"src/shared/Config.luau",
	"src/shared/Hideout.luau",
	"src/shared/RunLayout.luau",
	"src/server/ProfileSchema.luau",
	"src/server/DailyRewards.luau",
	"src/server/ClassShop.luau",
	"src/server/CosmeticShop.luau",
	"src/server/ProfileService.luau",
	"src/server/LobbyService.luau",
	"src/server/RunService.luau",
];

const testParts = [
	"tests/framework.luau",
	"tests/cases_data.luau",
	"tests/cases_lobby.luau",
	"tests/cases_hideout.luau",
	"tests/cases_run.luau",
];

function luaLongString(text) {
	let equals = "====";
	while (text.includes("]" + equals + "]")) {
		equals += "=";
	}
	return "[" + equals + "[" + text + "]" + equals + "]";
}

function readText(path) {
	return readFileSync(join(root, path), "utf8").replace(/\r\n/g, "\n");
}

const lines = ["local SOURCES = {"];
for (const path of modulePaths) {
	lines.push("\t[" + JSON.stringify(path) + "] = " + luaLongString(readText(path)) + ",");
}
lines.push("};");
for (const part of testParts) {
	lines.push(readText(part));
}
lines.push('print(string.format("TOTAL passed=%d failed=%d", passed, failed));');
lines.push('if failed > 0 then error("Some tests failed") end');

const tempDir = mkdtempSync(join(tmpdir(), "bankorobux-tests-"));
const bundlePath = join(tempDir, "suite_bundle.luau");
writeFileSync(bundlePath, lines.join("\n"), "utf8");

const luauBin = process.env.LUAU_BIN || "luau";
const result = spawnSync(luauBin, [bundlePath], { stdio: "inherit" });
rmSync(tempDir, { recursive: true, force: true });

if (result.error) {
	console.error("Could not run Luau (" + luauBin + "): " + result.error.message);
	process.exit(1);
}
process.exit(result.status === null ? 1 : result.status);
