import QtQuick

// JS port of MarkupConverter::toMarkdown; the C++ converter is not registered as a QML singleton.
QtObject {
    id: markupRoot

    function isSafeLink(url) {
        return /^(https?|steam):\/\//i.test((url || "").trim());
    }

    function toMarkdown(raw) {
        let text = raw || "";
        text = text.replace(/<!--[\s\S]*?-->/g, "");
        text = text.replace(/<(script|style)\b[^>]*>[\s\S]*?(<\/\1\s*>|$)/gi, "");
        text = text.replace(/<hr\s*\/?>/gi, "\n\n---\n\n");
        text = text.replace(/<big>([\s\S]*?)<\/big>/gi, (match, content) => content.length < 50 ? "\n\n## " + content + "\n\n" : "\n\n**" + content + "**\n\n");
        text = text.replace(/<br\s*\/?>/gi, "  \n");
        text = text.replace(/<\/?[A-Za-z][A-Za-z0-9]*[^>]*>/g, "");
        text = text.replace(/\[img\]([\s\S]*?)\[\/img\]/gi, (match, url) => markupRoot.isSafeLink(url) ? "![](" + url.trim() + ")" : "");
        text = text.replace(/\[url=([^\]]+)\]([\s\S]*?)\[\/url\]/gi, (match, url, label) => markupRoot.isSafeLink(url) ? "[" + label + "](" + url.trim() + ")" : label);
        text = text.replace(/\[url\]([\s\S]*?)\[\/url\]/gi, (match, url) => markupRoot.isSafeLink(url) ? "[" + url.trim() + "](" + url.trim() + ")" : url);
        text = text.replace(/\[b\]([\s\S]*?)\[\/b\]/gi, "**$1**");
        text = text.replace(/\[i\]([\s\S]*?)\[\/i\]/gi, "*$1*");
        text = text.replace(/\[u\]([\s\S]*?)\[\/u\]/gi, "$1");
        text = text.replace(/\[(?:s|strike)\]([\s\S]*?)\[\/(?:s|strike)\]/gi, "~~$1~~");
        text = text.replace(/\[code\]([\s\S]*?)\[\/code\]/gi, "`$1`");
        const hashes = { "1": "#", "2": "##", "3": "###" };
        text = text.replace(/\[(h[1-3])\]([\s\S]*?)\[\/h[1-3]\]/gi, (match, tag, content) => "\n\n" + hashes[tag.charAt(1)] + " " + content + "\n\n");
        text = text.replace(/\[\/?o?list\]/gi, "\n");
        text = text.replace(/\[\*\]/g, "\n- ");
        text = text.replace(/\[\/?(?:b|i|u|s|strike|url|img|o?list|h[1-3]|quote|code|center|color|size|font|spoiler|noparse)(?:=[^\]]*)?\]/gi, "");
        return text.trim();
    }
}
