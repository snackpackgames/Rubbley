// Plays an exported web build in headless Chrome with touches and checks that every touch
// gesture is recognised (ADR 0011). CI runs it on the web-playtest export before deploying
// it. The gdUnit4 suites can't stand in for it: they never go through the browser, Godot's
// web layer or the export.
//
//   node scripts/web_smoke.mjs build/web-playtest
//
// Needs Node 22+ and Chrome; CHROME_BIN overrides where Chrome is. No npm packages. It reads
// moves from game/input/web_smoke_probe.gd through window.rubbleySmokeProbe.
import { spawn } from "node:child_process";
import { existsSync, mkdtempSync, rmSync } from "node:fs";
import { readFile } from "node:fs/promises";
import { createServer } from "node:http";
import { tmpdir } from "node:os";
import { extname, join, normalize, resolve } from "node:path";

const WIDTH = 360;
const HEIGHT = 640;
const LOAD_TIMEOUT_MS = 60_000;
const MOVE_TIMEOUT_MS = 5_000;
// Below Rubbley, who is in the middle, and clear of the HUD at the top.
const CLEAR = { x: WIDTH / 2, y: HEIGHT * 0.78 };
const RUBBLEY = { x: WIDTH / 2, y: HEIGHT / 2 };
const TYPES = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm" };

const sleep = (ms) => new Promise((done) => setTimeout(done, ms));

function findChrome() {
	const found = [
		process.env.CHROME_BIN,
		"/usr/bin/google-chrome",
		"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
		"C:/Program Files/Google/Chrome/Application/chrome.exe",
	].find((path) => path && existsSync(path));
	if (!found) throw new Error("Chrome not found; set CHROME_BIN");
	return found;
}

async function serve(root) {
	const server = createServer(async (request, response) => {
		const path = normalize(new URL(request.url, "http://localhost").pathname);
		try {
			const body = await readFile(join(root, path));
			response.writeHead(200, { "Content-Type": TYPES[extname(path)] ?? "application/octet-stream" });
			response.end(body);
		} catch {
			response.writeHead(404).end();
		}
	});
	await new Promise((done) => server.listen(0, "127.0.0.1", done));
	return server;
}

// Starts Chrome and returns its process and the DevTools address of its first page.
async function launch(profile) {
	const chrome = spawn(findChrome(), [
		"--headless=new", "--remote-debugging-port=0", `--user-data-dir=${profile}`,
		"--no-first-run", "--no-sandbox", "--mute-audio",
		"--use-angle=swiftshader", "--enable-unsafe-swiftshader", "about:blank",
	], { stdio: ["ignore", "ignore", "pipe"] });
	const port = await new Promise((done, fail) => {
		let said = "";
		chrome.stderr.on("data", (chunk) => {
			said += chunk;
			const match = said.match(/DevTools listening on ws:\/\/127\.0\.0\.1:(\d+)/);
			if (match) done(match[1]);
		});
		chrome.on("error", fail);
		chrome.on("exit", () => fail(new Error(`Chrome exited early:\n${said}`)));
	});
	const pages = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
	return { chrome, address: pages.find((page) => page.type === "page").webSocketDebuggerUrl };
}

// A DevTools connection: call(method, params) resolves with the result.
async function connect(address, onEvent) {
	const socket = new WebSocket(address);
	await new Promise((done, fail) => {
		socket.onopen = done;
		socket.onerror = () => fail(new Error("DevTools connection failed"));
	});
	const waiting = new Map();
	let last = 0;
	socket.onmessage = ({ data }) => {
		const message = JSON.parse(data);
		if (!message.id) return onEvent(message);
		const { done, fail } = waiting.get(message.id);
		waiting.delete(message.id);
		if (message.error) fail(new Error(message.error.message));
		else done(message.result);
	};
	return (method, params = {}) => new Promise((done, fail) => {
		waiting.set(++last, { done, fail });
		socket.send(JSON.stringify({ id: last, method, params }));
	});
}

const pair = (centre, half) => [
	{ x: centre.x - half, y: centre.y },
	{ x: centre.x + half, y: centre.y },
];
// One finger's positions per step, from and to, as [fingers at step 0, 1, ...].
const pinch = (from, to) => Array.from({ length: 13 }, (_, i) => pair(CLEAR, from + ((to - from) * i) / 12));
// Long strides: Chrome delivers one move a frame, and CI's software rendering makes frames slow,
// so short ones would fall under the swipe's speed threshold.
const swipe = Array.from({ length: 4 }, (_, i) => [{ x: RUBBLEY.x + i * 50, y: RUBBLEY.y }]);

async function main() {
	const root = resolve(process.argv[2] ?? "build/web-playtest");
	if (!existsSync(join(root, "index.html"))) throw new Error(`No web export in ${root}`);
	const server = await serve(root);
	const profile = mkdtempSync(join(tmpdir(), "rubbley-smoke-"));
	const said = [];
	let chrome;
	try {
		const launched = await launch(profile);
		chrome = launched.chrome;
		const call = await connect(launched.address, (event) => {
			if (event.method === "Runtime.consoleAPICalled") {
				said.push(event.params.args.map((arg) => arg.value).join(" "));
			}
		});
		const evaluate = async (expression) => {
			const answer = await call("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
			if (answer.exceptionDetails) throw new Error(answer.exceptionDetails.exception?.description);
			return answer.result.value;
		};
		// Takes what the game has reported since the last call, waiting for something.
		const heard = async (timeoutMs) => {
			const until = Date.now() + timeoutMs;
			while (Date.now() < until) {
				if (await evaluate("(window.rubbleySmokeProbe ?? []).length > 0")) break;
				await sleep(50);
			}
			await sleep(300); // Long enough for a wrong second move to show up too.
			return evaluate("(window.rubbleySmokeProbe ?? []).splice(0)");
		};

		await call("Runtime.enable");
		await call("Page.enable");
		await call("Emulation.setDeviceMetricsOverride", {
			width: WIDTH, height: HEIGHT, deviceScaleFactor: 1, mobile: true,
		});
		await call("Emulation.setTouchEmulationEnabled", { enabled: true, maxTouchPoints: 5 });
		await call("Page.addScriptToEvaluateOnNewDocument", { source: "window.rubbleySmokeProbe = [];" });
		await call("Page.navigate", { url: `http://127.0.0.1:${server.address().port}/index.html` });
		const ready = await heard(LOAD_TIMEOUT_MS);
		if (!ready[0]?.startsWith("ready")) {
			throw new Error(`The game never started.\n${said.join("\n")}`);
		}
		await sleep(2000);

		// The browser's own touches: they bring the pointer events, and so the mouse motion,
		// that a phone's do.
		const byBrowser = async (steps) => {
			const send = (type, points) => call("Input.dispatchTouchEvent", {
				type, touchPoints: points.map((point, id) => ({ ...point, id })),
			});
			for (let n = 1; n <= steps[0].length; n++) await send("touchStart", steps[0].slice(0, n));
			for (const points of steps.slice(1)) {
				await send("touchMove", points);
				await sleep(16);
			}
			await send("touchEnd", []);
		};
		// Made-up touches with chosen identifiers, since Chrome only ever numbers from 0 and
		// other browsers may use any integer.
		const withIds = (ids) => (steps) => evaluate(`(async () => {
			const ids = ${JSON.stringify(ids)}, steps = ${JSON.stringify(steps)};
			const canvas = document.getElementById("canvas");
			const send = (type, points, from = 0) => {
				const touches = points.map((point, i) => new Touch({
					identifier: ids[i], target: canvas, clientX: point.x, clientY: point.y,
				}));
				canvas.dispatchEvent(new TouchEvent(type, {
					touches, changedTouches: touches.slice(from), bubbles: true, cancelable: true,
				}));
			};
			for (let n = 1; n <= steps[0].length; n++) send("touchstart", steps[0].slice(0, n), n - 1);
			for (const points of steps.slice(1)) {
				send("touchmove", points);
				await new Promise((done) => setTimeout(done, 16));
			}
			send("touchend", steps.at(-1));
		})()`);

		// The swipe goes first, while Rubbley is still in the middle of the screen.
		const cases = [
			["swipe on Rubbley", "spin", byBrowser, swipe],
			["pinch in", "well TOUCH", byBrowser, pinch(80, 24)],
			["pinch out", "repel TOUCH", byBrowser, pinch(24, 80)],
			["pinch in, negative touch ids", "well TOUCH", withIds([-1561325488, -1]), pinch(80, 24)],
			["pinch out, negative touch ids", "repel TOUCH", withIds([-1, 0]), pinch(24, 80)],
			["pinch in, huge touch ids", "well TOUCH", withIds([2147483646, 2147483647]), pinch(80, 24)],
		];
		let failures = 0;
		for (const [name, expected, play, steps] of cases) {
			await play(steps);
			const moves = await heard(MOVE_TIMEOUT_MS);
			const passed = moves.length === 1 && moves[0].startsWith(expected);
			if (!passed) failures++;
			console.log(`${passed ? "ok  " : "FAIL"} ${name}: expected [${expected}], heard [${moves.join(", ")}]`);
			await sleep(700); // Stamina recovers.
		}
		if (failures > 0) throw new Error(`${failures} of ${cases.length} gestures failed`);
		console.log("All touch gestures work in the web build");
	} finally {
		server.close();
		if (chrome) {
			const gone = new Promise((done) => chrome.once("exit", done));
			chrome.kill();
			await gone;
		}
		rmSync(profile, { recursive: true, force: true, maxRetries: 10, retryDelay: 200 });
	}
}

main().then(() => process.exit(0), (error) => {
	console.error(error.message);
	process.exit(1);
});
