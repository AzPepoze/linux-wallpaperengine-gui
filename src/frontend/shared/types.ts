export type WallpaperProjectData = {
	title: string;
	description?: string;
	file: string;
	preview: string;
	type: string;
	tags?: string[];
	workshopid?: string;
	contentrating?: string;
	approved?: boolean;
	general?: {
		properties?: Record<string, any>;
	};
	[key: string]: any;
};

export type WallpaperData = {
	projectData: WallpaperProjectData | null;
	previewPath: string | undefined;
	thumbPath?: string;
	installDate?: number;
	folderPath?: string;
};

export type Wallpaper = WallpaperData & { folderName: string };

export interface ScreenConfig {
	name: string;
	wallpaper: string | null;
	playlist?: string;
	playlistInterval?: number;
}

export type AppConfig = {
	screens?: ScreenConfig[];
	FPS?: number;
	SILENCE?: boolean;
	customArgs?: string;
	customArgsEnabled?: boolean;
	volume?: number;
	noAutomute?: boolean;
	noAudioProcessing?: boolean;
	scaling?: string;
	clamping?: string;
	layer?: string;
	disableMouse?: boolean;
	disableParallax?: boolean;
	disableParticles?: boolean;
	noFullscreenPause?: boolean;
	customExecutableLocation?: string;
	cloneMode?: boolean;
	spanMode?: boolean;
	globalWallpaper?: string | null;
	fullscreenPauseOnlyActive?: boolean;
	fullscreenPauseIgnoreAppIds?: string[];
	screenshot?: string;
	screenshotDelay?: number;
	wallpaperEngineDir?: string;
	properties?: Record<string, string>;
	wallpaperProperties?: Record<string, Record<string, string>>;
	dumpStructure?: boolean;
	playlist?: string;
	playlistInterval?: number;
	nativeWayland?: boolean;
	autostart?: boolean;
	dynamicUiTheme?: boolean;
	dynamicSidebarTheme?: boolean;
	doubleClickApply?: boolean;
	transparentUi?: boolean;
	uiTransparency?: number;
	steamPaths?: string[];
	hookEnabled?: boolean;
	hideTrayLabel?: boolean;
	wallpaperChangeCommand?: string;
};

export type PropertyType =
	| "slider"
	| "boolean"
	| "bool"
	| "combolist"
	| "combo"
	| "color"
	| "text"
	| "textinput"
	| "group"
	| "unknown";

export interface WallpaperProperty {
	name: string;
	type: PropertyType;
	description: string;
	value: any;
	min?: number;
	max?: number;
	step?: number;
	options?: Record<string, string>;
}

export interface PlaylistSettings {
	clock: string;
	delay: number;
	mode: string;
	order: string;
	transition: boolean;
	updateonpause: boolean;
	videosequence: boolean;
}

export interface Playlist {
	name: string;
	items: string[];
	settings: PlaylistSettings;
}

export interface FilterConfig {
	categorytags: Record<string, boolean>;
	descending: boolean;
	ratingtags: Record<string, boolean>;
	resolutiontags: Record<string, boolean>;
	sort: string;
	sourcetags: Record<string, boolean>;
	tags: Record<string, boolean>;
	type: string;
	typetags: Record<string, boolean>;
	utilitytags: Record<string, boolean>;
}

export interface WorkshopQueryOptions {
	query_type?: number;
	page?: number;
	cursor?: string;
	numperpage?: number;
	requiredtags?: string[];
	excludedtags?: string[];
	match_all_tags?: boolean;
	search_text?: string;
	return_details?: boolean;
	return_tags?: boolean;
	return_previews?: boolean;
	item_type?: number;
}
