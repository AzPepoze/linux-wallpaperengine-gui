import { spawn } from "child_process";
import { performance } from "perf_hooks";

type Task = { name: string; cmd: string; args: string[]; dir?: string };

async function runCommand(
	command: string,
	args: string[],
	name: string,
	dir: string = ".",
): Promise<{ success: boolean; duration: number; status: "PASS" | "WARN" | "FAIL" }> {
	console.log(`\x1b[36m▶ Running ${name}...\x1b[0m`);
	const start = performance.now();

	return new Promise((resolve) => {
		const proc = spawn(command, args, {
			stdio: "inherit",
			shell: true,
			cwd: dir,
		});

		proc.on("close", (code) => {
			const duration = (performance.now() - start) / 1000;
			if (code === 0) {
				console.log(
					`\x1b[32m✔ ${name} passed in ${duration.toFixed(2)}s\x1b[0m\n`,
				);
				resolve({ success: true, duration, status: "PASS" });
			} else if (code === 2) {
				console.log(
					`\x1b[33m⚠ ${name} finished with warnings in ${duration.toFixed(2)}s\x1b[0m\n`,
				);
				resolve({ success: true, duration, status: "WARN" });
			} else {
				console.log(
					`\x1b[31m✘ ${name} failed in ${duration.toFixed(2)}s (exit code ${code})\x1b[0m\n`,
				);
				resolve({ success: false, duration, status: "FAIL" });
			}
		});
	});
}

async function main() {
	const args = process.argv.slice(2);
	const runFrontend = args.includes("--frontend") || args.length === 0;
	const runBackend = args.includes("--backend") || args.length === 0;
	const runQt = args.includes("--qt") || args.length === 0;

	const totalStart = performance.now();
	console.log("\x1b[1m\x1b[35m=== Project Diagnostics ===\x1b[0m\n");

	const frontendTasks: Task[] = [
		{
			name: "Frontend (Svelte Check)",
			cmd: "bun",
			args: ["exec", "svelte-check", "--tsconfig", "./tsconfig.json"],
		},
		{
			name: "Frontend (TypeScript)",
			cmd: "bun",
			args: ["exec", "tsc", "-p", "tsconfig.json"],
		},
		{
			name: "Frontend (i18n Sync & Gen)",
			cmd: "bun",
			args: ["run", "utils/i18n-generate.ts"],
		},
		{
			name: "Frontend (i18n Check)",
			cmd: "bun",
			args: ["run", "utils/i18n-check.ts"],
		},
	];

	const backendTasks: Task[] = [
		{
			name: "Backend (Go Vet)",
			cmd: "go",
			args: ["vet", "./..."],
			dir: "src/backend",
		},
		{
			name: "Backend (Golangci-lint)",
			cmd: "golangci-lint",
			args: ["run"],
			dir: "src/backend",
		},
		{
			name: "Backend (Go Test)",
			cmd: "go",
			args: ["test", "./..."],
			dir: "src/backend",
		},
	];

	const qtBuildDir = "build/qt";
	const qtTasks: Task[] = [
		{
			name: "Qt (CMake Configure)",
			cmd: "cmake",
			args: ["-S", "src/qt", "-B", qtBuildDir, "-DCMAKE_BUILD_TYPE=Release"],
		},
		{
			name: "Qt (CMake Build)",
			cmd: "cmake",
			args: ["--build", qtBuildDir, "-j"],
		},
		{
			name: "Qt (CTest)",
			cmd: "ctest",
			args: ["--test-dir", qtBuildDir, "--output-on-failure"],
		},
		{
			name: "Qt (qmllint)",
			cmd: `cmake --build ${qtBuildDir} --target help | grep -q all_qmllint && cmake --build ${qtBuildDir} --target all_qmllint || echo "all_qmllint target not available"`,
			args: [],
		},
	];

	const tasks: Task[] = [
		...(runFrontend ? frontendTasks : []),
		...(runBackend ? backendTasks : []),
		...(runQt ? qtTasks : []),
	];

	if (tasks.length === 0) {
		console.log(
			"\x1b[33mNo tasks selected. Use --frontend, --backend, --qt, or no flags for all.\x1b[0m",
		);
		process.exit(0);
	}

	let allSuccess = true;
	const results: { name: string; success: boolean; duration: number; status: "PASS" | "WARN" | "FAIL" }[] = [];

	for (const task of tasks) {
		const result = await runCommand(
			task.cmd,
			task.args,
			task.name,
			task.dir,
		);
		results.push({ name: task.name, ...result });
		if (!result.success) allSuccess = false;
	}

	const totalDuration = (performance.now() - totalStart) / 1000;

	console.log("\x1b[1m\x1b[35m=== Summary ===\x1b[0m");
	results.forEach((r) => {
		let statusLabel = "\x1b[31mFAIL\x1b[0m";
		if (r.status === "PASS") statusLabel = "\x1b[32mPASS\x1b[0m";
		else if (r.status === "WARN") statusLabel = "\x1b[33mWARN\x1b[0m";
		
		console.log(
			`${statusLabel} | ${r.name.padEnd(25)} | ${r.duration.toFixed(2)}s`,
		);
	});

	console.log(
		`\n\x1b[1mTotal duration: ${totalDuration.toFixed(2)}s\x1b[0m`,
	);

	if (allSuccess) {
		console.log("\n\x1b[42m\x1b[30m ALL SELECTED CHECKS PASSED \x1b[0m");
		process.exit(0);
	} else {
		console.log("\n\x1b[41m\x1b[37m SOME CHECKS FAILED \x1b[0m");
		process.exit(1);
	}
}

main().catch((err) => {
	console.error(err);
	process.exit(1);
});
