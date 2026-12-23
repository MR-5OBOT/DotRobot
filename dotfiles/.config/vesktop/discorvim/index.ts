/*
 * Vencord, a Discord client mod
 * Copyright (c) 2026 RyanAHayden
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import definePlugin from "@utils/types";
import { AccessibilityStore, FluxDispatcher, PendingReplyStore, React, SelectedChannelStore } from "@webpack/common";

import * as cursor from "./cursor";
import { clearComposer, keybind, logger } from "./discord";
import { closeHelp, helpOpen, hideWhichKey, scrollHelp, showWhichKey, toggleHelp } from "./hud";
import { Binding, byKeys, deleteSelection, isPrefix, searchKeys, yankSelection } from "./keymap";
import { isEditable, mode, somethingOpen } from "./mode";
import { listNameColor, messageNameColor, patches } from "./names";
import * as panes from "./panes";
import * as picker from "./picker";
import { applyHidden, onResize, settings, windowButtons } from "./settings";
import managedStyle from "./style.css?managed";

let pending = "";
let whichKeyTimer: ReturnType<typeof setTimeout> | undefined;
let frame = 0;
let interval: ReturnType<typeof setInterval> | undefined;
// Discord focuses the message box whenever a channel opens; after a DiscorVim key opened it, that would throw you into
// insert mode, so for a moment afterwards that focus is undone
let keepNormalUntil = 0;

function reset() {
    pending = "";
    clearTimeout(whichKeyTimer);
    hideWhichKey();
}

// Brings everything that shows the mode up to date: the faint-while-typing cursor, and the message
// cursor itself, which is always on screen in normal mode (like vim's) so it's clear where j/k and r will act.
function update() {
    frame = 0;
    const m = mode();
    const c = document.body.classList;
    c.toggle("discorvim-insert", m === "INSERT");
    c.toggle("discorvim-visual", m === "VISUAL");
    if ((m === "NORMAL" || m === "VISUAL") && panes.current() === "messages") cursor.place();
    panes.tick();
    // left on while a popup was open: off once it's closed
    keyboardModeOff();
}

const schedule = () => void (frame ||= requestAnimationFrame(update));

// Discord's quick switcher (Space Space): typing filters, Ctrl-j/k or Ctrl-n/p move, Esc closes. If focus leaves
// the box some other way (a click), hjkl mode: j/k move, Enter opens, i or / types again, Esc closes
function quickSwitcher() {
    const input = document.querySelector<HTMLInputElement>('[class*="quickswitcher_"] input[aria-controls]');
    const list = input && document.getElementById(input.getAttribute("aria-controls")!);
    return list?.getAttribute("role") === "listbox" ? input : null;
}

/** sends a key to an element, focused or not. Discord's lists read keyCode, which a constructed event can't be given
 * any other way */
function sendKey(target: HTMLElement, key: string, keyCode: number) {
    const ev = new KeyboardEvent("keydown", { key, code: key, bubbles: true, cancelable: true });
    for (const prop of ["keyCode", "which"]) Object.defineProperty(ev, prop, { get: () => keyCode });
    (ev as any).discorvim = true;
    target.dispatchEvent(ev);
}

function onSwitcherKey(e: KeyboardEvent, qs: HTMLInputElement) {
    const typing = document.activeElement === qs;
    const k = keyName(e);
    const down = k === "<C-j>" || k === "<C-n>" || !typing && (k === "j" || e.key === "ArrowDown");
    const up = k === "<C-k>" || k === "<C-p>" || !typing && (k === "k" || e.key === "ArrowUp");
    if (down || up) return consume(e), sendKey(qs, down ? "ArrowDown" : "ArrowUp", down ? 40 : 38);
    if (typing) {
        if (k === "<Esc>") consume(e), sendKey(qs, "Escape", 27);
        return;
    }
    consume(e);
    if (k === "<CR>" || k === "l") sendKey(qs, "Enter", 13);
    else if (k === "i" || k === "/") qs.focus();
    else if (k === "<Esc>" || k === "q") sendKey(qs, "Escape", 27);
}

// Discord's menus (right-click, the Active Now card's) already take the arrows: j/k/h/l are those, q closes
function onMenuKey(e: KeyboardEvent, menu: HTMLElement) {
    const arrows: Record<string, [string, number]> = { j: ["ArrowDown", 40], k: ["ArrowUp", 38], h: ["ArrowLeft", 37], l: ["ArrowRight", 39], q: ["Escape", 27] };
    const arrow = arrows[keyName(e) ?? ""];
    if (!arrow) return;
    consume(e);
    const active = document.activeElement as HTMLElement | null;
    sendKey(active && menu.contains(active) ? active : menu, ...arrow);
}

const PROFILE_ITEM = "data-discorvim-profile-item";

// what j/k/h/l move between in a profile: anything Tab would reach (buttons, links, tabs, mutual servers...),
// except text boxes (i goes there)
function profileItems(profile: HTMLElement) {
    return [...profile.querySelectorAll<HTMLElement>('button, a[href], [role="button"], [role="tab"], [role="link"], [role="listitem"][tabindex], [tabindex="0"]')]
        .filter(el => el.getClientRects().length && !el.closest("[disabled], [aria-disabled='true']")
            && !el.parentElement?.closest('button, a[href], [role="button"], [role="link"]') && !isEditable(el));
}

const center = (r: DOMRect) => ({ x: r.left + r.width / 2, y: r.top + r.height / 2 });

/** the item nearest `from` in a direction on screen, preferring ones in line with it */
function nearest(items: HTMLElement[], from: HTMLElement, dir: "up" | "down" | "left" | "right") {
    const a = center(from.getBoundingClientRect());
    let best: HTMLElement | undefined, bestScore = Infinity;
    for (const el of items) {
        if (el === from) continue;
        const b = center(el.getBoundingClientRect());
        const along = dir === "down" ? b.y - a.y : dir === "up" ? a.y - b.y : dir === "right" ? b.x - a.x : a.x - b.x;
        const across = dir === "up" || dir === "down" ? Math.abs(b.x - a.x) : Math.abs(b.y - a.y);
        if (along < 4) continue;
        const score = along + across * 2;
        if (score < bestScore) [best, bestScore] = [el, score];
    }
    return best;
}

/** Ctrl-h/l: the item across the split (the profile's column beside this one) nearest in height. The column is the
 * widest box around `from` that still has items wholly beside it. */
function acrossSplit(items: HTMLElement[], from: HTMLElement, root: HTMLElement, dir: "left" | "right") {
    let side: HTMLElement[] = [];
    for (let el: HTMLElement | null = from; el && el !== root; el = el.parentElement) {
        const r = el.getBoundingClientRect();
        const beside = items.filter(i => {
            const b = i.getBoundingClientRect();
            return dir === "right" ? b.left >= r.right - 1 : b.right <= r.left + 1;
        });
        if (!beside.length && side.length) break;
        if (beside.length) side = beside;
    }
    const { y } = center(from.getBoundingClientRect());
    return side.sort((a, b) => Math.abs(center(a.getBoundingClientRect()).y - y) - Math.abs(center(b.getBoundingClientRect()).y - y))[0];
}

const profileDirs: Record<string, "up" | "down" | "left" | "right"> = { j: "down", k: "up", h: "left", l: "right" };

// an open profile (popout or modal): j/k/h/l move between its buttons, links, tabs and servers by where they are on
// screen, Ctrl-h/l jump across its split, and Enter clicks; d/u scroll, H/L its tabs, i its message box, q closes. The item gets real
// focus, so Discord draws its focus ring, and Tab carries on from it.
function onProfileKey(e: KeyboardEvent, profile: HTMLElement) {
    const k = keyName(e);
    const active = document.activeElement as HTMLElement | null;
    const marked = profile.querySelector<HTMLElement>(`[${PROFILE_ITEM}]`);
    const current = active && active !== marked && profile.contains(active) && profileItems(profile).includes(active) ? active : marked;
    const split = k === "<C-h>" ? "left" : k === "<C-l>" ? "right" : undefined;
    const dir = profileDirs[k ?? ""] ?? split;
    if (dir) {
        consume(e);
        const items = profileItems(profile);
        if (!items.length) return;
        const next = !current || !items.includes(current) ? dir === "up" || dir === "left" ? items.at(-1) : items[0]
            : split ? acrossSplit(items, current, profile, split) : nearest(items, current, dir);
        if (!next) return;
        marked?.removeAttribute(PROFILE_ITEM);
        next.setAttribute(PROFILE_ITEM, "");
        next.focus({ preventScroll: true });
        next.scrollIntoView({ block: "nearest" });
        return;
    }
    if (k === "<CR>" && current) return consume(e), current.click();
    const scroll = { d: 300, u: -300 }[k ?? ""];
    if (scroll) return consume(e), panes.scrollable(profile)?.scrollBy({ top: scroll });
    if (k === "H" || k === "L") {
        consume(e);
        const tabs = [...profile.querySelectorAll<HTMLElement>('[role="tab"]')];
        const i = tabs.findIndex(t => t.getAttribute("aria-selected") === "true");
        if (tabs.length) tabs[(i + (k === "L" ? 1 : -1) + tabs.length) % tabs.length].click();
    } else if (k === "i") {
        consume(e);
        profile.querySelector<HTMLElement>('[role="textbox"], textarea, input[type="text"]')?.focus();
    } else if (k === "q") {
        consume(e);
        sendKey(profile, "Escape", 27);
    }
}

// any other popup: j/k and d/u scroll the top one, every other key is Discord's. Its widest scroller is the
// content; a sidebar can come before it.
function onPopupKey(e: KeyboardEvent) {
    const top = { j: 40, k: -40, d: 300, u: -300 }[keyName(e) ?? ""];
    const popup = top && [...document.querySelectorAll<HTMLElement>('[role="dialog"], [role="alertdialog"]')].at(-1);
    const box = popup && panes.scrollables(popup).sort((a, b) => b.clientWidth - a.clientWidth)[0];
    if (box) consume(e), box.scrollBy({ top });
}

const isComposer = (el: Element) => !!el.closest('[class*="channelTextArea"]') && !el.closest('li[id^="chat-messages-"]');

function onFocusIn(e: FocusEvent) {
    const t = e.target as Element;
    if (Date.now() < keepNormalUntil && isEditable(t) && isComposer(t)) setTimeout(() => (t as HTMLElement).blur());
    schedule();
}

function updateWhichKey() {
    clearTimeout(whichKeyTimer);
    const delay = settings.store.whichKeyDelay;
    if (delay < 0) return;
    // like which-key: typing the whole sequence quickly never flashes the popup
    if (document.querySelector(".discorvim-whichkey")) showWhichKey(pending);
    else whichKeyTimer = setTimeout(() => showWhichKey(pending), delay);
}

/** the key in vim notation, or null for keys DiscorVim never touches (Cmd/Alt combos, Tab, arrows, F-keys...) */
function keyName(e: KeyboardEvent): string | null {
    if (e.metaKey || e.altKey) return null;
    const k = e.key;
    if (k === "Escape") return "<Esc>";
    // Ctrl+Shift combos stay Discord's and Vesktop's (devtools, deafen, search everywhere)
    if (e.ctrlKey) return k.length === 1 && !e.shiftKey ? `<C-${k.toLowerCase()}>` : null;
    if (k === " ") return "<Space>";
    if (k === "Enter") return "<CR>";
    if (k === "Tab") return e.shiftKey ? "<S-Tab>" : "<Tab>";
    return k.length === 1 ? k : null;
}

function consume(e: KeyboardEvent) {
    e.preventDefault();
    e.stopImmediatePropagation();
}

// capture phase on window: runs before Discord's own keybinds and its type-anywhere-to-start-a-message
function onKeyDown(e: KeyboardEvent) {
    handleKey(e);
    schedule();
}

function runBinding(binding: Binding) {
    if (binding.in === "messages" && panes.current() !== "messages") return;
    // visual mode only moves; acting on the selection is y and Ctrl-d
    if (cursor.visual() && binding.group !== "Moving") return;
    // bindings meant to start typing (i, a, r) keep the focus they give the message box
    keepNormalUntil = binding.insert ? 0 : Date.now() + 1500;
    try {
        binding.run();
    } catch (err) {
        logger.error(`${binding.keys} failed`, err);
    }
}

function handleKey(e: KeyboardEvent) {
    if ((e as any).discorvim) return;
    const qs = quickSwitcher();
    if (qs) return onSwitcherKey(e, qs);

    // only scrolling, and moving in the picker, repeat while held. Any other key bound here is swallowed, or Discord
    // would act on the repeats (its own Ctrl-U is the member list)
    const name = keyName(e) ?? "";
    const repeats = picker.isOpen() ? /^(Arrow(Down|Up)|<C-[jknp]>)$/ : /^[jkdu]$/;
    if (e.isComposing || e.repeat && !repeats.test(name || e.key)) {
        // Enter still held after picking Reply in the key search would send a draft already in the message box
        if (e.repeat && name === "<CR>" && !e.shiftKey && isEditable(document.activeElement) && isComposer(document.activeElement)) return consume(e);
        if (helpOpen() || pending || name === "<C-k>" || byKeys.has(name) && !isEditable(document.activeElement) && !somethingOpen()) consume(e);
        return;
    }

    if (picker.isOpen()) {
        if (e.key === "Enter") keepNormalUntil = Date.now() + 1500;
        if (picker.onKey(e)) consume(e);
        return;
    }

    if (helpOpen()) {
        consume(e);
        const k = keyName(e);
        if (k === "<Esc>" || k === "?" || k === "q") closeHelp();
        else if (k === "/") {
            closeHelp();
            searchKeys("", runBinding);
        }
        else if (k === "j") scrollHelp(40);
        else if (k === "k") scrollHelp(-40);
        else if (k === "d") scrollHelp(300);
        else if (k === "u") scrollHelp(-300);
        return;
    }

    // Alt-z, typing or not: start the message over. Behind a popup it's the popup's
    if (e.altKey && !e.ctrlKey && !e.metaKey && !e.shiftKey && e.key === "z" && !somethingOpen()) {
        consume(e);
        return clearComposer();
    }

    const target = document.activeElement;
    // Discord's own Ctrl-K (the quick switcher) is off: Space Space opens it. In suggestions Ctrl-k still goes up
    if (name === "<C-k>" && !(isEditable(target) && suggestionsOpen(target))) return consume(e);
    if (isEditable(target)) return onInsertKey(e, target);
    const menu = document.querySelector<HTMLElement>('[role="menu"]');
    if (menu) return reset(), onMenuKey(e, menu);
    // the whole dialog it's in: parts of the profile (mutual servers, friends) sit beside the profile itself
    const profile = document.querySelector<HTMLElement>(".user-profile-popout, .user-profile-modal, .user-profile-modal-v2");
    if (profile) return reset(), onProfileKey(e, profile.closest<HTMLElement>('[role="dialog"]') ?? profile);
    if (somethingOpen()) return reset(), onPopupKey(e);

    const key = keyName(e);
    if (key == null) return;

    // Esc always stays in normal mode (Discord's would jump to the message box from a focused message). Each press
    // backs out of one thing: keys typed so far, visual mode, a list pane, a pending reply, then marks the channel read
    if (key === "<Esc>") {
        consume(e);
        const channelId = SelectedChannelStore.getChannelId();
        if (pending) reset();
        else if (cursor.visual()) cursor.endVisual();
        else if (panes.current() !== "messages") panes.focus("messages");
        else if (PendingReplyStore.getPendingReply(channelId)) FluxDispatcher.dispatch({ type: "DELETE_PENDING_REPLY", channelId });
        else keybind("MARK_CHANNEL_READ", "esc");
        return;
    }

    if (cursor.visual() && !pending) {
        if (key === "y") return consume(e), yankSelection();
        if (key === "<C-d>") return consume(e), deleteSelection();
        if (key === "v") return consume(e), cursor.endVisual();
    }

    // Enter on a focused button or link in the chat (Tab navigation, or one just clicked) is Discord's: it clicks it
    if (!pending && key === "<CR>" && !panes.inList() && target?.closest('a, button, [role="button"]')) return;

    if (!pending && key === "?") {
        consume(e);
        return toggleHelp();
    }

    // / after a prefix searches what can follow it, like which-key's popup but by name
    if (pending && key === "/") {
        consume(e);
        const prefix = pending;
        reset();
        return searchKeys(prefix, runBinding);
    }

    const seq = pending + key;
    if (isPrefix(seq)) {
        pending = seq;
        consume(e);
        return updateWhichKey();
    }

    const binding = byKeys.get(seq);
    const wasPending = pending;
    reset();

    if (binding) {
        consume(e);
        runBinding(binding);
    } else if (wasPending || settings.store.swallowUnmapped && key.length === 1) {
        // a typo inside a sequence, or an unmapped letter: drop it rather than have Discord start a message with it
        consume(e);
    }
}

const suggestionsOpen = (target: HTMLElement) => !!document.querySelector('[role="listbox"]') || !!target.getAttribute("aria-activedescendant");

// Esc in a text box goes to normal mode, keeping the draft and any reply (a second Esc cancels that). Only open
// suggestions or a popup get it first, so Esc closes those. A message being edited keeps Discord's Esc: cancel the edit.
function leavesInput(target: HTMLElement) {
    if (!settings.store.escapeLeavesInput) return false;
    if (target.closest('li[id^="chat-messages-"]')) return false;
    return !suggestionsOpen(target) && !somethingOpen();
}

// in a text box: Esc back to normal mode, and Ctrl-n/p or Ctrl-j/k through the suggestions (mentions, emoji,
// commands, quick switcher)
function onInsertKey(e: KeyboardEvent, target: HTMLElement) {
    reset();
    // cancelling an edit is Discord's, but it then focuses the message box: stay in normal mode instead
    if (e.key === "Escape" && target.closest('li[id^="chat-messages-"]')) keepNormalUntil = Date.now() + 800;
    if (e.key === "Escape" && !e.ctrlKey && !e.metaKey && !e.altKey && !e.shiftKey && leavesInput(target)) {
        consume(e);
        target.blur();
        return;
    }
    if (!e.ctrlKey || e.metaKey || e.altKey || e.shiftKey) return;
    const down = e.key === "n" || e.key === "j";
    const up = e.key === "p" || e.key === "k";
    if (!down && !up) return;
    // only with suggestions showing: otherwise these keys stay Discord's
    if (!suggestionsOpen(target)) return;
    consume(e);
    sendKey(target, down ? "ArrowDown" : "ArrowUp", down ? 40 : 38);
}

// with nothing open; in a popup, Tab between its buttons (with Discord's focus outline) is how you get around it
function keyboardModeOff() {
    if (somethingOpen()) return;
    if (AccessibilityStore.keyboardModeEnabled) FluxDispatcher.dispatch({ type: "ACCESSIBILITY_KEYBOARD_MODE_DISABLE" });
}

function onMouseDown(e: MouseEvent) {
    // a click in the message box means to type: only the focus Discord gives it by itself is undone
    if (isComposer(e.target as Element)) keepNormalUntil = 0;
    cursor.onClick(e);
    panes.onClick(e);
    schedule();
}

function onWindowResize() {
    onResize();
    schedule();
}

export default definePlugin({
    name: "DiscorVim",
    description: "Vim-style keyboard navigation: lazygit-style panes (1-4), a message cursor (j/k, gg/G, d/u), message actions (r, e, Ctrl-d, yy, +), hideable channel/server/member lists, a Space leader and which-key hints. Press ? for every binding.",
    authors: [{ name: "RyanAHayden", id: 265609899709300736n }],
    settings,
    // marks this plugin's settings window, so style.css can hide its Authors block and no other plugin's
    settingsAboutComponent: () => React.createElement("span", {
        ref: (el: HTMLElement | null) => el?.closest(".vc-settings-modal-content")?.classList.add("discorvim-settings"),
    }),
    managedStyle,
    patches,
    messageNameColor,
    listNameColor,

    start() {
        cursor.setScrollOff(settings.store.scrollOff);
        windowButtons(!settings.store.hideWindowButtons);
        keyboardModeOff();
        panes.setOnChange(schedule);
        applyHidden();
        onResize();
        window.addEventListener("keydown", onKeyDown, true);
        document.addEventListener("mousedown", onMouseDown, true);
        document.addEventListener("mousemove", panes.onMouseMove, { capture: true, passive: true });
        document.addEventListener("focusin", onFocusIn, true);
        document.addEventListener("focusout", schedule, true);
        window.addEventListener("resize", onWindowResize);
        // popups closing and messages loading don't send anything DiscorVim listens to: catch up on those
        interval = setInterval(schedule, 500);
        schedule();
    },

    stop() {
        window.removeEventListener("keydown", onKeyDown, true);
        document.removeEventListener("mousedown", onMouseDown, true);
        document.removeEventListener("mousemove", panes.onMouseMove, true);
        document.removeEventListener("focusin", onFocusIn, true);
        document.removeEventListener("focusout", schedule, true);
        window.removeEventListener("resize", onWindowResize);
        clearInterval(interval);
        cancelAnimationFrame(frame);
        frame = 0;
        reset();
        closeHelp();
        picker.close();
        cursor.clear();
        panes.clear();
        windowButtons(true);
        document.body.classList.remove("discorvim-insert", "discorvim-visual");
    },

    flux: {
        // Discord's keyboard mode (Tab between buttons, focus outlines) gets in the way of DiscorVim's: switch it back off,
        // unless a popup is open
        ACCESSIBILITY_KEYBOARD_MODE_ENABLE() {
            setTimeout(keyboardModeOff);
        },
        CHANNEL_SELECT() {
            reset();
            cursor.clear();
            schedule();
        },
    },
});
