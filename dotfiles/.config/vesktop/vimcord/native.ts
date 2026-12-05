/*
 * Vencord, a Discord client mod
 * Copyright (c) 2026 RyanAHayden
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import { BrowserWindow, IpcMainInvokeEvent, shell } from "electron";
import { mkdtemp, writeFile } from "fs/promises";
import { tmpdir } from "os";
import { basename, join } from "path";

/** macOS's traffic lights are native, so hiding them happens here (Windows/Linux buttons are Discord's own, hidden by CSS) */
export function setWindowButtons(e: IpcMainInvokeEvent, visible: boolean) {
    BrowserWindow.fromWebContents(e.sender)?.setWindowButtonVisibility?.(visible);
}

const ATTACHMENT_HOSTS = new Set(["cdn.discordapp.com", "media.discordapp.net"]);

/** downloads a PDF attachment and opens it in the system's PDF app. Any script in Discord's page can call this, so
 * it only fetches from Discord's CDN and only opens real PDFs (the system picks the app by content, not by name).
 * shortcut: the file stays in the temp dir until reboot; clean up here if that ever fills /tmp */
export async function openPdf(_: IpcMainInvokeEvent, url: string, filename: string) {
    const { hostname, protocol } = new URL(url);
    if (protocol !== "https:" || !ATTACHMENT_HOSTS.has(hostname)) throw new Error(`not a Discord attachment: ${url}`);
    const res = await fetch(url);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const data = Buffer.from(await res.arrayBuffer());
    if (data.subarray(0, 5).toString("latin1") !== "%PDF-") throw new Error("not a PDF");
    const file = join(await mkdtemp(join(tmpdir(), "vimcord-")), basename(filename).replace(/(\.pdf)?$/i, ".pdf"));
    await writeFile(file, data);
    const err = await shell.openPath(file);
    if (err) throw new Error(err);
}
