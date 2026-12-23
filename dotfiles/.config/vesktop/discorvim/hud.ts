/*
 * Vencord, a Discord client mod
 * Copyright (c) 2026 RyanAHayden
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

// The which-key popup (what can follow the keys typed so far) and the ? help sheet, as plain DOM so they don't
// depend on Discord's components.

import { bindings, continuations, prefixNames } from "./keymap";

let whichKey: HTMLElement | null = null;
let help: HTMLElement | null = null;

const pretty = (k: string) => k.replaceAll("<Space>", "␣ ").replace(/<C-(.)>/g, "Ctrl-$1").replaceAll("<CR>", "Enter")
    .replaceAll("<S-Tab>", "Shift-Tab").replaceAll("<Tab>", "Tab");

function el(tag: string, cls: string, text?: string) {
    const e = document.createElement(tag);
    e.className = cls;
    if (text != null) e.textContent = text;
    return e;
}

/** shows what can follow `pending`; hides with nothing pending */
export function showWhichKey(pending: string) {
    if (!pending) return hideWhichKey();
    whichKey ??= document.body.appendChild(el("fieldset", "discorvim-float discorvim-whichkey"));
    whichKey.replaceChildren();
    const name = prefixNames[pending];
    whichKey.append(el("legend", "", ` ${pretty(pending).trim()}${name ? " " + name : ""} `));

    const grid = el("div", "discorvim-whichkey-grid");
    // a group's own keys are listed under it, indented
    const addRows = (prefix: string, depth: number) => {
        for (const [key, desc] of continuations(prefix)) {
            const group = desc.startsWith("+");
            const row = el("div", "discorvim-whichkey-row");
            row.style.paddingLeft = `${depth * 3}ch`;
            row.append(el("kbd", "", pretty(key)), el("span", group ? "discorvim-group" : "", desc));
            grid.append(row);
            if (group) addRows(prefix + key, depth + 1);
        }
    };
    addRows(pending, 0);
    whichKey.append(grid);
    whichKey.append(el("div", "discorvim-whichkey-foot", "/ search"));
}

export function hideWhichKey() {
    whichKey?.remove();
    whichKey = null;
}

export const helpOpen = () => help != null;

export function toggleHelp() {
    if (help) return closeHelp();
    help = document.body.appendChild(el("div", "discorvim-help"));
    const sheet = help.appendChild(el("fieldset", "discorvim-float discorvim-help-sheet"));
    sheet.append(el("legend", "", " DiscorVim "));

    const groups = new Map<string, typeof bindings>();
    for (const b of bindings) groups.set(b.group, [...(groups.get(b.group) ?? []), b]);
    const cols = sheet.appendChild(el("div", "discorvim-help-cols"));
    for (const [group, bs] of groups) {
        const sec = cols.appendChild(el("section", ""));
        sec.append(el("h3", "", group));
        for (const { desc, keys } of bs) {
            const row = sec.appendChild(el("div", "discorvim-help-row"));
            row.appendChild(el("span", "discorvim-help-keys")).append(el("kbd", "", pretty(keys)));
            row.append(el("span", "", desc));
        }
    }
    sheet.append(el("p", "discorvim-help-sub", "? or Esc closes this"));
    help.addEventListener("mousedown", e => { if (e.target === help) closeHelp(); });
}

export function closeHelp() {
    help?.remove();
    help = null;
}

export function scrollHelp(dy: number) {
    help?.querySelector(".discorvim-help-sheet")?.scrollBy({ top: dy });
}
