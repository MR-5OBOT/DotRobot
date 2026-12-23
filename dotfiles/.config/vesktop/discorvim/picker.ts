/*
 * Vencord, a Discord client mod
 * Copyright (c) 2026 RyanAHayden
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

// / in the channels or servers pane: a fuzzy picker over just that list (this server's channels, your DMs, your
// servers), built from Discord's stores rather than the on-screen list, so it finds things scrolled out of view.

import { Channel } from "@vencord/discord-types";
import { ChannelRouter, ChannelStore, GuildChannelStore, GuildStore, NavigationRouter, ReadStateStore, RestAPI, SelectedChannelStore, SelectedGuildStore, SortedGuildStore, UserStore } from "@webpack/common";

import * as cursor from "./cursor";

export interface Item {
    label: string;
    hint?: string;
    unread?: boolean;
    select(): void;
}

let root: HTMLElement | null = null;
let input: HTMLInputElement;
let list: HTMLElement;
let counter: HTMLElement;
let items: Item[] = [];
let shown: Item[] = [];
let sel = 0;
let firstDrawn = 0;
let afterSelect: () => void = () => { };
let searchMessages = false;
let searchPage = 0;
let searchTotal = 0;
let searchStatus = "";
let searchVersion = 0;
let searchTimer: ReturnType<typeof setTimeout> | undefined;
let changeSearchPage: ((direction: number) => void) | undefined;

export const isOpen = () => root != null;

function dmName(c: Channel) {
    if (c.name) return c.name;
    return c.recipients.map(id => {
        const u = UserStore.getUser(id) as any;
        return u?.globalName ?? u?.username ?? id;
    }).join(", ");
}

function channelItems(): Item[] {
    const guildId = SelectedGuildStore.getGuildId();
    if (!guildId) {
        return ChannelStore.getSortedPrivateChannels().map(c => ({
            label: dmName(c),
            hint: c.isGroupDM() ? "group" : "DM",
            unread: ReadStateStore.hasUnread(c.id),
            select: () => ChannelRouter.transitionToChannel(c.id),
        }));
    }
    // favorites and the like aren't real servers: offer what the channel list shows
    if (!GuildStore.getGuild(guildId)) {
        return [...document.querySelectorAll<HTMLElement>('[class*="sidebarList_"] a[data-list-item-id]')].map(a => ({
            label: a.getAttribute("aria-label")?.split(/[,(]/)[0].trim() || a.textContent!.trim(),
            select: () => a.click(),
        }));
    }
    const { SELECTABLE = [], VOCAL = [] } = GuildChannelStore.getChannels(guildId) as any;
    return [...SELECTABLE, ...VOCAL].map(({ channel: c }: { channel: Channel; }) => ({
        label: (c.isVocal?.() ? "🔊 " : "# ") + c.name,
        hint: c.parent_id ? ChannelStore.getChannel(c.parent_id)?.name : undefined,
        unread: ReadStateStore.hasUnread(c.id),
        select: () => ChannelRouter.transitionToChannel(c.id),
    }));
}

function serverItems(): Item[] {
    return [...SortedGuildStore.getFlattenedGuildIds()]
        .sort((a, b) => (SelectedGuildStore.getLastSelectedTimestamp(b) ?? 0) - (SelectedGuildStore.getLastSelectedTimestamp(a) ?? 0))
        .map(id => GuildStore.getGuild(id)).filter(Boolean).map(g => ({
        label: g!.name,
        select: () => NavigationRouter.transitionToGuild(g!.id),
    }));
}

/** subsequence match, scoring consecutive runs and word starts higher; null for no match, else the score and which
 * characters matched (highlighted, like the picker in nvim) */
function match(text: string, q: string): { score: number; at: number[]; } | null {
    const t = text.toLowerCase();
    const at: number[] = [];
    let ti = 0, score = 0, run = 0;
    for (const ch of q.toLowerCase()) {
        const i = t.indexOf(ch, ti);
        if (i < 0) return null;
        run = i === ti ? run + 1 : 0;
        score += 1 + run * 2 + (i === 0 || /[\s\-_#]/.test(t[i - 1]) ? 3 : 0);
        at.push(i);
        ti = i + 1;
    }
    return { score: score - t.length * 0.01, at };
}

function label(text: string, at: number[]) {
    const span = Object.assign(document.createElement("span"), { className: "discorvim-picker-label" });
    let plain = "";
    const flush = () => { if (plain) span.append(plain); plain = ""; };
    // graphemes, so an emoji made of several characters stays whole
    [...new Intl.Segmenter().segment(text)].forEach(({ segment: ch, index }) => {
        if (!at.some(i => i >= index && i < index + ch.length)) return void (plain += ch);
        flush();
        span.append(Object.assign(document.createElement("mark"), { textContent: ch }));
    });
    flush();
    return span;
}

let matches = new Map<Item, number[]>();

function render() {
    const q = input.value.trim().replace(/\s+/g, "");
    matches = new Map();
    if (q && !searchMessages) {
        const scored = items.map(it => [it, match(it.label, q) ?? (it.hint && match(it.hint.replace(/\s/g, ""), q) ? { score: 0, at: [] } : null)] as const).filter(([, m]) => m) as [Item, { score: number; at: number[]; }][];
        scored.sort((a, b) => b[1].score - a[1].score);
        shown = scored.map(([it, m]) => (matches.set(it, m.at), it));
    } else shown = items;
    sel = Math.max(0, Math.min(sel, shown.length - 1));
    firstDrawn = Math.min(sel, Math.max(firstDrawn, sel - 49));
    counter.textContent = searchMessages ? (searchTotal ? `${searchPage * 25 + 1}–${searchPage * 25 + shown.length} / ~${searchTotal} · ${searchPage === 399 ? "refine search" : "PgUp/PgDn"}` : "") : `${shown.length}/${items.length}`;
    list.replaceChildren(...shown.slice(firstDrawn, firstDrawn + 50).map((it, n) => {
        const i = firstDrawn + n;
        const row = document.createElement("div");
        row.className = "discorvim-picker-row";
        if (i === sel) row.dataset.selected = "";
        if (it.unread) row.dataset.unread = "";
        row.append(Object.assign(document.createElement("span"), { className: "discorvim-picker-num", textContent: `${i + 1}.` }), label(it.label, matches.get(it) ?? []));
        if (it.hint) row.append(Object.assign(document.createElement("span"), { className: "discorvim-picker-hint", textContent: it.hint }));
        row.addEventListener("mousedown", e => {
            e.preventDefault();
            sel = i;
            choose();
        });
        return row;
    }));
    if (!shown.length) list.append(Object.assign(document.createElement("div"), { className: "discorvim-picker-empty", textContent: searchMessages ? searchStatus : "no matches" }));
    list.querySelector("[data-selected]")?.scrollIntoView({ block: "nearest" });
}

export function open(kind: "channels" | "servers", then: () => void) {
    const guildId = SelectedGuildStore.getGuildId();
    const title = kind === "servers" ? "Servers" : !guildId ? "Direct Messages" : `Channels in ${GuildStore.getGuild(guildId)?.name ?? "Favorites"}`;
    openList(title, kind === "channels" ? channelItems() : serverItems(), then);
}

export function openMessages(then: () => void) {
    const channelId = SelectedChannelStore.getChannelId();
    if (!channelId) return;
    const guildId = ChannelStore.getChannel(channelId)?.getGuildId();
    openList("Search messages", [], then);
    searchMessages = true;
    input.maxLength = 1024;
    searchStatus = "Type to search this channel";
    render();

    async function search(version: number, query: string, page: number) {
        try {
            const result = await RestAPI.get({
                url: guildId ? `/guilds/${guildId}/messages/search` : `/channels/${channelId}/messages/search`,
                query: { content: query, ...(guildId ? { channel_id: channelId } : {}), limit: 25, offset: page * 25 },
            });
            if (version !== searchVersion) return;
            if (!Array.isArray(result.body?.messages)) throw new Error("Search index not ready");
            searchTotal = result.body.total_results ?? 0;
            items = result.body.messages.flatMap((group: any[]) => {
                const m = group.find(message => message.hit) ?? group[0];
                if (!m) return [];
                return [{
                    label: (m.content || "[Attachment or embed]").replace(/\s+/g, " ").trim(),
                    hint: m.author?.global_name || m.author?.username,
                    select: () => cursor.goTo(channelId, m.id),
                }];
            });
            searchStatus = "No matches";
        } catch {
            if (version !== searchVersion) return;
            searchTotal = 0;
            searchStatus = "Search unavailable. Try again later.";
        }
        render();
    }

    const queue = () => {
        const version = ++searchVersion;
        clearTimeout(searchTimer);
        items = [];
        sel = 0;
        const query = input.value.trim();
        searchStatus = query ? "Searching…" : "Type to search this channel";
        searchTotal = 0;
        render();
        if (query) searchTimer = setTimeout(() => void search(version, query, searchPage), 350);
    };
    input.addEventListener("input", () => { searchPage = 0; queue(); });
    changeSearchPage = direction => {
        // shortcut: offset pagination stops at 10,000 results, use message-ID cursors if deeper paging is needed.
        if (direction > 0 && items.length && (searchPage + 1) * 25 < searchTotal && searchPage < 399) searchPage++;
        else if (direction < 0 && searchPage > 0) searchPage--;
        else return;
        queue();
    };
}

/** a picker over any list: what to show and what picking each does */
export function openList(title: string, list_: Item[], then: () => void) {
    close();
    items = list_;
    afterSelect = then;
    sel = 0;
    root = document.body.appendChild(Object.assign(document.createElement("div"), { className: "discorvim-picker" }));
    // a fieldset, so the title sits in the top border like nvim's floating windows
    const box = root.appendChild(Object.assign(document.createElement("fieldset"), { className: "discorvim-float discorvim-picker-box" }));
    box.append(Object.assign(document.createElement("legend"), { textContent: ` ${title} ` }));
    const prompt = box.appendChild(Object.assign(document.createElement("div"), { className: "discorvim-picker-prompt" }));
    prompt.append(Object.assign(document.createElement("span"), { className: "discorvim-picker-icon", textContent: "❯" }));
    input = prompt.appendChild(Object.assign(document.createElement("input"), { className: "discorvim-picker-input", spellcheck: false }));
    counter = prompt.appendChild(Object.assign(document.createElement("span"), { className: "discorvim-picker-count" }));
    list = box.appendChild(Object.assign(document.createElement("div"), { className: "discorvim-picker-list" }));
    input.addEventListener("input", () => { sel = 0; render(); });
    input.addEventListener("blur", () => setTimeout(() => { if (root && document.activeElement !== input) close(); }));
    root.addEventListener("mousedown", e => { if (e.target === root) close(); });
    render();
    input.focus();
}

export function close() {
    ++searchVersion;
    clearTimeout(searchTimer);
    searchMessages = false;
    changeSearchPage = undefined;
    searchPage = 0;
    searchTotal = 0;
    root?.remove();
    root = null;
}

function choose() {
    const it = shown[sel];
    close();
    if (!it) return;
    it.select();
    afterSelect();
}

/** keys while the picker's open; returns whether it used the key */
export function onKey(e: KeyboardEvent): boolean {
    const k = e.key;
    const ctrl = e.ctrlKey && !e.metaKey && !e.altKey;
    if (k === "Escape") close();
    else if (k === "Enter") choose();
    else if (searchMessages && (k === "PageDown" || k === "PageUp")) changeSearchPage?.(k === "PageDown" ? 1 : -1);
    else if (k === "ArrowDown" || ctrl && (k === "n" || k === "j")) sel = Math.min(shown.length - 1, sel + 1);
    else if (k === "ArrowUp" || ctrl && (k === "p" || k === "k")) sel = Math.max(0, sel - 1);
    else return false;
    if (root) render();
    return true;
}
