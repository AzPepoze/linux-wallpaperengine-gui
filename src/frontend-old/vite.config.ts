import { defineConfig } from "vite";
import { svelte } from "@sveltejs/vite-plugin-svelte";
import electron from "vite-plugin-electron/simple";
import path from "path";

export default defineConfig({
	root: ".",
	publicDir: "public",
	build: {
		outDir: "build",
	},
	plugins: [
		svelte(),
		electron({
			main: {
				entry: "main/main.ts",
				vite: {
					build: {
						outDir: "build/electron",
						rollupOptions: {
							external: ["steamworks.js"],
						},
					},
				},
			},
			preload: {
				input: "main/preload.ts",
				vite: {
					build: {
						outDir: "build/electron",
						rollupOptions: {
							external: ["steamworks.js"],
						},
					},
				},
			},
			renderer: {},
		}),
	],
	resolve: {
		alias: {
			"@": path.resolve(__dirname, "./svelte"),
			"@shared": path.resolve(__dirname, "./shared"),
		},
	},
});
