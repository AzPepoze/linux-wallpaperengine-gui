<script lang="ts">
	import { fade, scale, fly } from 'svelte/transition';
	import { backOut } from 'svelte/easing';
	import type { WallpaperData } from '@shared/types';
	import Icon from '@/ui/Icon.svelte';
	import { subscribe } from '@/features/workshop/scripts/workshop';
	import DownloadedBadge from './DownloadedBadge.svelte';
	import { settingsStore } from '@/features/settings/scripts/settings';
	import { getNextLoadOrder } from './scripts/imageLoadStagger';

	interface Props {
		folderName: string;
		wallpaper: WallpaperData;
		selected: boolean;
		inPlaylist: boolean;
		isWorkshopItem: boolean;
		isSubscribed: boolean;
		isDownloaded: boolean;
		isDownloading: boolean;
		percent: number;
		isWorkshop: boolean;
		index: number;
		handleSelect: () => void;
		handleContextMenu: (e: MouseEvent) => void;
		handleDoubleClick: () => void;
	}

	let {
		folderName,
		wallpaper,
		selected,
		inPlaylist,
		isWorkshopItem,
		isSubscribed,
		isDownloaded,
		isDownloading,
		percent,
		isWorkshop,
		index,
		handleSelect,
		handleContextMenu,
		handleDoubleClick
	}: Props = $props();

	let imageSrc = $derived(wallpaper.thumbPath ?? wallpaper.previewPath);
	let loaded = $state(false);
	let errored = $state(false);
	let imgEl: HTMLImageElement | null = $state(null);
	let loadOrder: number | null = $state(null);

	function assignLoadOrder() {
		if (loadOrder === null) {
			loadOrder = getNextLoadOrder();
		}
	}

	function handleLoad() {
		assignLoadOrder();
		loaded = true;
	}

	function handleError() {
		assignLoadOrder();
		errored = true;
	}

	// Cached images may finish loading before onload gets attached
	$effect(() => {
		if (imgEl?.complete && imgEl.naturalWidth > 0) {
			assignLoadOrder();
			loaded = true;
		}
	});

	let isPerformanceMode = $derived(!!$settingsStore?.performanceMode);
	let staggerDelay = $derived(
		isPerformanceMode
			? 0
			: loadOrder !== null
				? (loadOrder % 12) * 35
				: (index % 10) * 20
	);
</script>

<div
	role="button"
	tabindex="0"
	class="wallpaper-card grid"
	class:selected
	class:in-playlist={inPlaylist}
	class:is-downloaded={isWorkshopItem && isDownloaded}
	class:is-downloading={isWorkshopItem && isDownloading && !isDownloaded}
	onclick={handleSelect}
	ondblclick={handleDoubleClick}
	oncontextmenu={handleContextMenu}
	onkeydown={(e) => (e.key === 'Enter' || e.key === ' ') && handleSelect()}
>
	<div class="preview-container">
		{#if imageSrc}
			{#if !loaded && !errored && !isPerformanceMode}
				<div class="skeleton" out:fade={{ duration: 220 }}></div>
			{/if}
			<img
				bind:this={imgEl}
				src={imageSrc}
				alt={wallpaper.projectData?.title}
				class="preview-img"
				class:loaded
				loading="lazy"
				onload={handleLoad}
				onerror={handleError}
				style="transition-delay: {staggerDelay}ms"
			/>
			{#if errored}
				<div class="error-fallback" in:fade={{ duration: isPerformanceMode ? 0 : 180 }}>
					<Icon name="broken_image" size={36} />
				</div>
			{/if}
		{:else}
			<div class="no-preview">
				<Icon name="image_not_supported" size={80} />
				<span>No Preview</span>
			</div>
		{/if}

		{#if wallpaper.projectData?.approved}
			<div class="badge approved" title="Approved">
				<Icon name="emoji_events" size={22} />
			</div>
		{/if}

		{#if isWorkshopItem && isDownloaded && isSubscribed}
			<DownloadedBadge size={16} />
		{/if}

		{#if isWorkshopItem && isDownloading && !isDownloaded}
			<div class="progress-overlay" in:fade={{ duration: isPerformanceMode ? 0 : 200 }}>
				<div class="wave-bg" style="height: {percent}%"></div>
				<div class="pct-text">
					{#if percent === 0}
						<div in:scale={{ duration: isPerformanceMode ? 0 : 200, start: 0.8 }}>
							<Icon name="hourglass_empty" size={32} />
						</div>
					{:else}
						<span class="pct">{percent}%</span>
					{/if}
					<span class="label">
						{percent === 0 ? 'Queued' : 'Downloading'}
					</span>
				</div>
			</div>
		{/if}

		{#if isWorkshop && !isSubscribed && !isDownloading}
			<div
				role="button"
				tabindex="0"
				class="download-btn"
				onclick={(e) => { e.stopPropagation(); subscribe(folderName); }}
				onkeydown={(e) => { if (e.key === 'Enter' || e.key === ' ') { e.stopPropagation(); subscribe(folderName); } }}
				in:fly={{ y: 8, duration: isPerformanceMode ? 0 : 300, easing: backOut }}
			>
				<Icon name="download" size={18} />
			</div>
		{/if}
	</div>
	<span class="title">{wallpaper.projectData?.title || folderName}</span>
</div>

<style lang="scss">
	.wallpaper-card.grid {
		position: relative;
		width: 170px;
		height: 170px;
		border-radius: 15px;
		background: var(--item-bg-translucent);
		transition:
			border-color 0.2s ease-out,
			box-shadow 0.2s ease-out,
			background 0.2s ease-out,
			transform 0.2s ease-out;
		cursor: pointer;
		border: 3px solid transparent;
		overflow: hidden;

		&.selected {
			border-color: var(--btn-primary-bg);
			box-shadow: 0 0 15px var(--shadow-primary-glow);
		}

		&.in-playlist {
			border: 2px dashed var(--playlist-highlight-border);
			box-shadow: 0 0 15px var(--playlist-highlight);
			&::before {
				content: '';
				position: absolute;
				inset: 0;
				background: var(--playlist-highlight);
				z-index: 2;
				opacity: 0.1;
				pointer-events: none;
			}
		}

		.preview-container {
			width: 100%;
			height: 100%;
			position: relative;
		}

		.preview-img {
			width: 100%;
			height: 100%;
			object-fit: cover;
			border-radius: 12px;
			position: relative;
			z-index: 1;
			opacity: 0;
			transform: translateY(10px) scale(0.97);
			transition:
				opacity 350ms ease,
				transform 350ms cubic-bezier(0.22, 1, 0.36, 1);

			&.loaded {
				opacity: 1;
				transform: translateY(0) scale(1);
			}
		}

		.skeleton {
			position: absolute;
			inset: 0;
			border-radius: 12px;
			background: var(--bg-surface-hover);
			overflow: hidden;

			&::after {
				content: '';
				position: absolute;
				inset: 0;
				background: linear-gradient(
					90deg,
					transparent 0%,
					rgba(255, 255, 255, 0.07) 50%,
					transparent 100%
				);
				transform: translateX(-100%);
				animation: shimmer 1.4s infinite;
			}
		}

		.error-fallback {
			position: absolute;
			inset: 0;
			border-radius: 12px;
			display: flex;
			align-items: center;
			justify-content: center;
			background: var(--bg-surface-hover);
			color: var(--text-muted);
			z-index: 1;
		}

		.no-preview {
			width: 100%;
			height: 100%;
			display: flex;
			flex-direction: column;
			align-items: center;
			justify-content: center;
			background: var(--bg-surface-hover);
			border-radius: 12px;
			color: var(--text-muted);
			gap: 8px;

			span {
				font-size: 0.8rem;
				font-weight: 600;
				text-transform: uppercase;
				opacity: 0.7;
			}
		}

		.title {
			position: absolute;
			bottom: -10px;
			left: 50%;
			transform: translateX(-50%);
			width: 90%;
			opacity: 0;
			background: var(--text-inverse);
			border-radius: 10px;
			padding: 5px;
			text-align: center;
			font-size: 0.85em;
			transition: all 0.2s;
			z-index: 10;
			border: 2px solid var(--btn-primary-bg);
			filter: drop-shadow(0 4px 8px rgba(0, 0, 0, 0.5));
			white-space: nowrap;
			overflow: hidden;
			text-overflow: ellipsis;
		}

		&:hover {
			transform: translateY(-5px);
			.title {
				opacity: 1;
				bottom: 10px;
			}
			.download-btn {
				opacity: 1;
				transform: scale(1) translateY(0);
			}
		}

		.badge {
			position: absolute;
			z-index: 5;
			padding: 4px;
			border-radius: 8px;
			display: flex;
			align-items: center;
			justify-content: center;

			&.approved {
				top: 5px;
				left: 5px;
				filter: drop-shadow(0 0 5px rgba(0, 0, 0, 0.8))
					drop-shadow(0 0 2px rgba(141, 255, 112, 0.8));
			}
		}

		.progress-overlay {
			position: absolute;
			inset: 0;
			z-index: 4;
			background: rgba(0, 0, 0, 0.4);
			display: flex;
			flex-direction: column;
			align-items: center;
			justify-content: center;

			.wave-bg {
				position: absolute;
				bottom: 0;
				width: 100%;
				background: var(--download-progress);
				opacity: 0.8;
				transition: height 0.4s;

				&::before {
					content: '';
					position: absolute;
					top: -19px;
					left: 0;
					width: 200%;
					height: 20px;
					background: var(--download-progress);
					mask-size: 100% 100%;
					-webkit-mask-size: 100% 100%;
					mask-repeat: repeat-x;
					-webkit-mask-repeat: repeat-x;
					mask-image: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 1200 120' preserveAspectRatio='none'%3E%3Cpath d='M321.39,56.44c58-10.79,114.16-30.13,172-41.86,82.39-16.72,168.19-17.73,250.45-.39C823.78,31,906.67,72,985.66,92.83c70.05,18.48,146.53,26.09,214.34,3V120H0V27.35A600.21,600.21,0,0,0,321.39,56.44Z'/%3E%3C/svg%3E");
					-webkit-mask-image: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 1200 120' preserveAspectRatio='none'%3E%3Cpath d='M321.39,56.44c58-10.79,114.16-30.13,172-41.86,82.39-16.72,168.19-17.73,250.45-.39C823.78,31,906.67,72,985.66,92.83c70.05,18.48,146.53,26.09,214.34,3V120H0V27.35A600.21,600.21,0,0,0,321.39,56.44Z'/%3E%3C/svg%3E");
					animation: wave-anim 3s linear infinite;
				}
			}
			.pct-text {
				position: relative;
				z-index: 5;
				color: white;
				text-align: center;
				filter: drop-shadow(0 2px 4px rgba(0, 0, 0, 0.8));
				.pct {
					font-size: 1.8rem;
					font-weight: 900;
				}
				.label {
					font-size: 0.8rem;
					display: block;
					opacity: 0.9;
					font-weight: 700;
				}
			}
		}

		.download-btn {
			position: absolute;
			top: 8px;
			right: 8px;
			z-index: 10;
			width: 32px;
			height: 32px;
			border-radius: 50%;
			background: rgba(0, 0, 0, 0.85);
			color: white;
			display: flex;
			align-items: center;
			justify-content: center;
			opacity: 0;
			transform: scale(0.8) translateY(-4px);
			transition: all 0.25s cubic-bezier(0.34, 1.56, 0.64, 1);
			cursor: pointer;
			border: 1px solid rgba(255, 255, 255, 0.15);

			&:hover {
				background: var(--btn-primary-bg);
				border-color: var(--btn-primary-hover-bg);
				transform: scale(1.1) translateY(0);
				box-shadow: 0 4px 12px var(--shadow-primary-glow);
			}

			&:active {
				transform: scale(0.95);
			}
		}
	}

	@keyframes wave-anim {
		from {
			transform: translateX(0);
		}
		to {
			transform: translateX(-50%);
		}
	}

	@keyframes shimmer {
		100% {
			transform: translateX(100%);
		}
	}

	@media (prefers-reduced-motion: reduce) {
		.preview-img {
			transition: opacity 150ms ease !important;
			transform: none !important;
		}
		.skeleton::after {
			animation: none !important;
		}
	}
</style>
