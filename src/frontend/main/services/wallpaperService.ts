import { ipcMain } from "electron";
import { socketClient } from "../socket-client";
import { logger } from "../logger";
import {
	getConfig,
	updateScreenConfig,
	updateConfig,
	updateWallpaperProperties,
	resetWallpaperProperty,
	resetWallpaperProperties,
} from "../utils/configHelper";

export function registerWallpaperService() {
	ipcMain.handle("apply-wallpapers", async () => {
		logger.ipcReceived("apply-wallpapers");
		return await socketClient.send("apply-wallpapers");
	});

	ipcMain.handle(
		"set-wallpaper",
		async (_, screenName: string, wallpaperFolderName: string | null) => {
			logger.ipcReceived(
				"set-wallpaper",
				screenName,
				wallpaperFolderName,
			);
			await updateScreenConfig(screenName, wallpaperFolderName);
			const config = await getConfig();
			if (config.cloneMode || config.spanMode) {
				await updateConfig({
					globalWallpaper: wallpaperFolderName,
				});
			}
			return await socketClient.send("apply-wallpapers");
		},
	);

	ipcMain.handle(
		"toggle-clone-mode",
		async (_, enabled: boolean, globalWallpaper?: string | null) => {
			logger.ipcReceived(
				"toggle-clone-mode",
				enabled,
				globalWallpaper,
			);
			const updateData: any = { cloneMode: enabled };
			if (enabled) {
				updateData.spanMode = false;
			}
			if (globalWallpaper !== undefined) {
				updateData.globalWallpaper = globalWallpaper;
			}
			await updateConfig(updateData);
			return await socketClient.send("apply-wallpapers");
		},
	);

	ipcMain.handle(
		"toggle-span-mode",
		async (_, enabled: boolean, globalWallpaper?: string | null) => {
			logger.ipcReceived(
				"toggle-span-mode",
				enabled,
				globalWallpaper,
			);
			const updateData: any = { spanMode: enabled };
			if (enabled) {
				updateData.cloneMode = false;
			}
			if (globalWallpaper !== undefined) {
				updateData.globalWallpaper = globalWallpaper;
			}
			await updateConfig(updateData);
			return await socketClient.send("apply-wallpapers");
		},
	);

	ipcMain.handle("clear-all-wallpapers", async () => {
		logger.ipcReceived("clear-all-wallpapers");
		await updateConfig({ screens: [] });
		return await socketClient.send("apply-wallpapers");
	});

	ipcMain.handle("load-wallpapers", async (_, params) => {
		logger.ipcReceived("load-wallpapers", params);
		return await socketClient.send("load-wallpapers", params);
	});

	ipcMain.handle("get-wallpaper-preview", async (_, path: string) => {
		logger.ipcReceived("get-wallpaper-preview", path);
		return { success: true, data: path }; // In Go we already prefix with wallpaper://
	});

	ipcMain.handle("get-wallpaper-project-data", async (_, id: string) => {
		logger.ipcReceived("get-wallpaper-project-data", id);
		return await socketClient.send("get-wallpaper-project-data", { id });
	});

	ipcMain.handle("get-playlists", async () => {
		logger.ipcReceived("get-playlists");
		return await socketClient.send("get-playlists");
	});

	ipcMain.handle("start-playlist", async (_, playlistName: string, intervalMinutes: number, screenName?: string) => {
		logger.ipcReceived("start-playlist", playlistName, intervalMinutes, screenName);
		return await socketClient.send("start-playlist", { playlistName, intervalMinutes, screenName });
	});

	ipcMain.handle("stop-playlist", async (_, screenName?: string) => {
		logger.ipcReceived("stop-playlist", screenName);
		return await socketClient.send("stop-playlist", { screenName });
	});

	ipcMain.handle("update-playlist-interval", async (_, playlistName: string, intervalMinutes: number, screenName?: string) => {
		logger.ipcReceived("update-playlist-interval", playlistName, intervalMinutes, screenName);
		return await socketClient.send("update-playlist-interval", { playlistName, intervalMinutes, screenName });
	});

	ipcMain.handle("create-playlist", async (_, name: string) => {
		logger.ipcReceived("create-playlist", name);
		return await socketClient.send("create-playlist", { name });
	});

	ipcMain.handle("rename-playlist", async (_, oldName: string, newName: string) => {
		logger.ipcReceived("rename-playlist", oldName, newName);
		return await socketClient.send("rename-playlist", { oldName, newName });
	});

	ipcMain.handle("delete-playlist", async (_, name: string) => {
		logger.ipcReceived("delete-playlist", name);
		return await socketClient.send("delete-playlist", { name });
	});

	ipcMain.handle("update-playlist-wallpapers", async (_, name: string, items: string[]) => {
		logger.ipcReceived("update-playlist-wallpapers", name, items);
		return await socketClient.send("update-playlist-wallpapers", { name, items });
	});

	ipcMain.handle("get-wallpaper-properties", async (_, id: string) => {
		logger.ipcReceived("get-wallpaper-properties", id);
		// For now returning empty as parsing properties output is complex
		return [];
	});

	ipcMain.handle(
		"save-wallpaper-property",
		async (_, id: string, key: string, value: string) => {
			logger.ipcReceived("save-wallpaper-property", id, key, value);
			await updateWallpaperProperties(id, key, value);
			return await socketClient.send("apply-wallpapers");
		},
	);

	ipcMain.handle(
		"reset-wallpaper-property",
		async (_, id: string, key: string) => {
			logger.ipcReceived("reset-wallpaper-property", id, key);
			await resetWallpaperProperty(id, key);
			return await socketClient.send("apply-wallpapers");
		},
	);

	ipcMain.handle("reset-wallpaper-properties", async (_, id: string) => {
		logger.ipcReceived("reset-wallpaper-properties", id);
		await resetWallpaperProperties(id);
		return await socketClient.send("apply-wallpapers");
	});

	ipcMain.handle("get-wallpaper-base-path", async () => {
		logger.ipcReceived("get-wallpaper-base-path");
		return await socketClient.send("get-wallpaper-base-path");
	});

	ipcMain.handle("get-builtin-wallpaper-base-path", async () => {
		logger.ipcReceived("get-builtin-wallpaper-base-path");
		return await socketClient.send("get-builtin-wallpaper-base-path");
	});

	ipcMain.handle("get-assets-base-path", async () => {
		logger.ipcReceived("get-assets-base-path");
		return await socketClient.send("get-assets-base-path");
	});

	ipcMain.handle("get-installed-filters", async () => {
		logger.ipcReceived("get-installed-filters");
		return await socketClient.send("get-installed-filters");
	});

	ipcMain.handle("save-installed-filters", async (_, filters: any) => {
		logger.ipcReceived("save-installed-filters");
		return await socketClient.send("save-installed-filters", filters);
	});

	ipcMain.handle("get-workshop-filters", async () => {
		logger.ipcReceived("get-workshop-filters");
		return await socketClient.send("get-workshop-filters");
	});

	ipcMain.handle("save-workshop-filters", async (_, filters: any) => {
		logger.ipcReceived("save-workshop-filters");
		return await socketClient.send("save-workshop-filters", filters);
	});

	ipcMain.handle("start-preview", async (_, wallpaperId: string, geometry?: string) => {
		logger.ipcReceived("start-preview", wallpaperId, geometry);
		return await socketClient.send("start-preview", {
			wallpaperId,
			geometry: geometry || "0x0x1280x720",
		});
	});

	ipcMain.handle("stop-preview", async () => {
		logger.ipcReceived("stop-preview");
		return await socketClient.send("stop-preview");
	});

	ipcMain.handle("is-preview-running", async () => {
		logger.ipcReceived("is-preview-running");
		return await socketClient.send("is-preview-running");
	});
}
