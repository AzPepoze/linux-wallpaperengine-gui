import { app } from "electron";
import path from "node:path";
import os from "node:os";

const APP_CACHE_NAME = "linux-wallpaperengine-gui";

export function getUserCacheDir(): string {
	const xdgCacheHome = process.env.XDG_CACHE_HOME;
	if (xdgCacheHome && path.isAbsolute(xdgCacheHome)) return xdgCacheHome;
	return path.join(os.homedir(), ".cache");
}

export function getAppCacheDir(): string {
	return path.join(getUserCacheDir(), APP_CACHE_NAME);
}

export function getThumbsDir(): string {
	return path.join(getAppCacheDir(), "thumbs");
}

export function normalizePath(filePath: string): string {
	if (filePath.startsWith("~")) {
		return path.join(app.getPath("home"), filePath.slice(1));
	}
	return filePath;
}

export function normalizePaths(...paths: string[]): string[] {
	return paths.map(normalizePath);
}
