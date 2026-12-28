#!/usr/bin/env node
// ZCode Mobile 桥接：把电脑上的工作区、会话与命令暴露成一条 WebSocket。
// 用法：node server.mjs --workspace . --port 8787 [--token xxx] [--backend auto|zcode|demo]

import http from "node:http";
import os from "node:os";
import path from "node:path";
import fs from "node:fs";
import crypto from "node:crypto";
import { spawn } from "node:child_process";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const require = createRequire(import.meta.url);
const { WebSocketServer } = require("ws");

// ---------- 参数 ----------

function parseArgs(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i += 1) {
    const key = argv[i];
    if (!key.startsWith("--")) continue;
    const name = key.slice(2);
    const next = argv[i + 1];
    if (next && !next.startsWith("--")) {
      out[name] = next;
      i += 1;
    } else {
      out[name] = true;
    }
  }
  return out;
}

const args = parseArgs(process.argv.slice(2));
const WORKSPACE = path.resolve(String(args.workspace ?? process.cwd()));
const PORT = Number(args.port ?? 8787);
const HOST = String(args.host ?? "0.0.0.0");
const TOKEN = String(args.token ?? crypto.randomBytes(9).toString("base64url"));
const BACKEND = String(args.backend ?? "auto");
const ZCODE_BIN = String(args.zcode ?? "zcode");
const VERSION = "0.1.0";

const WORKSPACE_KEY = "ws-local";

if (!fs.existsSync(WORKSPACE)) {
  console.error(`[bridge] 工作区不存在：${WORKSPACE}`);
  process.exit(1);
}

// ---------- 状态 ----------

const sessions = new Map();
let seq = 0;

function nowSeconds() {
  return Date.now() / 1000;
}

function machineInfo() {
  return {
    id: crypto.createHash("sha1").update(os.hostname()).digest("hex").slice(0, 12),
    name: os.hostname(),
    platform: `${process.platform} ${os.arch()}`,
    online: true,
    version: VERSION,
  };
}

function workspaceInfo() {
  return {
    id: WORKSPACE_KEY,
    path: WORKSPACE,
    label: path.basename(WORKSPACE) || WORKSPACE,
    kind: "local",
    connectionState: "connected",
  };
}

function sessionSummary(s) {
  return {
    id: s.id,
    title: s.title,
    workspaceKey: s.workspaceKey,
    workspaceLabel: s.workspaceLabel,
    updatedAt: s.updatedAt,
    status: s.running ? "running" : "idle",
    unread: false,
  };
}

function listSummaries() {
  return [...sessions.values()]
    .sort((a, b) => b.updatedAt - a.updatedAt)
    .map(sessionSummary);
}

function snapshot(s) {
  return {
    messages: s.messages,
    tools: s.tools,
    running: s.running,
    permissions: [...s.permissions.values()],
  };
}

function touch(s) {
  s.updatedAt = nowSeconds();
}

function createSession(title) {
  seq += 1;
  const id = `s-${Date.now().toString(36)}-${seq}`;
  const s = {
    id,
    title: title || "新对话",
    workspaceKey: WORKSPACE_KEY,
    workspaceLabel: path.basename(WORKSPACE) || WORKSPACE,
    updatedAt: nowSeconds(),
    running: false,
    messages: [],
    tools: [],
    permissions: new Map(),
    child: null,
  };
  sessions.set(id, s);
  return s;
}

// ---------- 后端探测 ----------

let backend = "demo";

function detect() {
  if (BACKEND === "demo") {
    backend = "demo";
    return Promise.resolve();
  }
  return new Promise((resolve) => {
    const child = spawn(ZCODE_BIN, ["--version"], {
      cwd: WORKSPACE,
      shell: process.platform === "win32",
      timeout: 8000,
    });
    child.on("error", () => {
      backend = "demo";
      resolve();
    });
    child.on("exit", (code) => {
      backend = code === 0 ? "zcode" : "demo";
      resolve();
    });
  });
}

// ---------- 执行 ----------

function emit(ws, event, params) {
  send(ws, { event, params });
}

function send(ws, object) {
  if (!ws || ws.readyState !== 1) return;
  ws.send(JSON.stringify(object));
}

function sessionEvent(ws, s, type, payload) {
  emit(ws, "session", { sessionId: s.id, type, payload });
}

function pushAssistantDelta(ws, s, delta, reasoning) {
  if (!delta) return;
  let last = s.messages[s.messages.length - 1];
  if (!last || last.role !== "assistant" || last.streaming !== true) {
    last = {
      id: `m-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 6)}`,
      role: "assistant",
      text: "",
      reasoning: null,
      createdAt: nowSeconds(),
      streaming: true,
    };
    s.messages.push(last);
  }
  if (reasoning) {
    last.reasoning = (last.reasoning || "") + delta;
  } else {
    last.text += delta;
  }
  sessionEvent(ws, s, "model.streaming", {
    kind: reasoning ? "reasoning_delta" : "text_delta",
    delta,
    messageId: last.id,
  });
}

function finishTurn(ws, s, errorMessage) {
  const last = s.messages[s.messages.length - 1];
  if (last && last.role === "assistant") last.streaming = false;
  s.running = false;
  s.child = null;
  touch(s);
  if (errorMessage) {
    sessionEvent(ws, s, "turn.failed", { error: { message: errorMessage } });
  } else {
    sessionEvent(ws, s, "turn.completed", {});
  }
  emit(ws, "state", { machine: machineInfo(), workspaces: [workspaceInfo()], sessions: listSummaries() });
}

function runZcode(ws, s, text) {
  return new Promise((resolve) => {
    let child;
    try {
      child = spawn(ZCODE_BIN, ["--prompt", text], {
        cwd: WORKSPACE,
        shell: process.platform === "win32",
      });
    } catch (error) {
      finishTurn(ws, s, `启动 zcode 失败：${error.message}`);
      resolve();
      return;
    }
    s.child = child;
    let stderr = "";

    child.stdout.setEncoding("utf8");
    child.stdout.on("data", (chunk) => {
      pushAssistantDelta(ws, s, chunk, false);
    });
    child.stderr.setEncoding("utf8");
    child.stderr.on("data", (chunk) => {
      stderr += chunk;
      if (stderr.length > 4000) stderr = stderr.slice(-4000);
    });
    child.on("error", (error) => {
      finishTurn(ws, s, `zcode 启动失败：${error.message}`);
      resolve();
    });
    child.on("close", (code) => {
      if (s.child !== child) {
        resolve();
        return;
      }
      if (code !== 0 && stderr.trim()) {
        finishTurn(ws, s, stderr.trim().split("\n").slice(-3).join("\n"));
      } else {
        finishTurn(ws, s, null);
      }
      resolve();
    });
  });
}

const DEMO_LINES = [
  "收到。这轮走的是演示模式，电脑上没有找到 zcode 可执行文件。\n\n",
  "当前工作区：",
  WORKSPACE,
  "\n\n在电脑上装好 zcode 后，桥接会自动切到真实执行，手机上什么都不用改。",
];

function runDemo(ws, s, text) {
  return new Promise((resolve) => {
    let index = 0;
    const tick = () => {
      if (index >= DEMO_LINES.length) {
        finishTurn(ws, s, null);
        resolve();
        return;
      }
      pushAssistantDelta(ws, s, DEMO_LINES[index], false);
      index += 1;
      setTimeout(tick, 260);
    };
    // 先回显一句用户指令的摘要，避免看起来像卡住。
    pushAssistantDelta(ws, s, `「${text.slice(0, 40)}」\n\n`, false);
    setTimeout(tick, 220);
  });
}

// ---------- 文件 ----------

const SKIP = new Set(["node_modules", ".git", "build", "DerivedData", ".next", "dist", "__pycache__"]);

function listTree(root, depthLimit = 2) {
  const out = [];
  const walk = (dir, depth) => {
    if (depth > depthLimit) return;
    let entries;
    try {
      entries = fs.readdirSync(dir, { withFileTypes: true });
    } catch {
      return;
    }
    entries.sort((a, b) => {
      if (a.isDirectory() !== b.isDirectory()) return a.isDirectory() ? -1 : 1;
      return a.name.localeCompare(b.name);
    });
    for (const entry of entries) {
      if (entry.name.startsWith(".") && entry.name !== ".env") continue;
      if (SKIP.has(entry.name)) continue;
      const full = path.join(dir, entry.name);
      const rel = path.relative(WORKSPACE, full).split(path.sep).join("/");
      let size;
      try {
        if (!entry.isDirectory()) size = fs.statSync(full).size;
      } catch {
        size = undefined;
      }
      out.push({ path: rel, name: entry.name, dir: entry.isDirectory(), depth, size });
      if (entry.isDirectory()) walk(full, depth + 1);
    }
  };
  walk(root, 1);
  return out;
}

function readFileSafe(rel) {
  const target = path.resolve(WORKSPACE, rel);
  if (!target.startsWith(WORKSPACE)) throw new Error("越界路径");
  const stat = fs.statSync(target);
  if (stat.isDirectory()) throw new Error("这是个目录");
  if (stat.size > 400 * 1024) {
    const text = fs.readFileSync(target, "utf8").slice(0, 400 * 1024);
    return { path: rel, text, truncated: true };
  }
  return { path: rel, text: fs.readFileSync(target, "utf8"), truncated: false };
}

function runCommand(command) {
  return new Promise((resolve) => {
    const child = spawn(command, {
      cwd: WORKSPACE,
      shell: true,
      windowsHide: true,
      timeout: 60000,
    });
    let stdout = "";
    let stderr = "";
    child.stdout.setEncoding("utf8");
    child.stdout.on("data", (c) => {
      stdout += c;
      if (stdout.length > 60000) stdout = stdout.slice(-60000);
    });
    child.stderr.setEncoding("utf8");
    child.stderr.on("data", (c) => {
      stderr += c;
      if (stderr.length > 60000) stderr = stderr.slice(-60000);
    });
    child.on("close", (code) => resolve({ stdout, stderr, code }));
    child.on("error", (error) => resolve({ stdout, stderr: error.message, code: -1 }));
  });
}

function gitDiff() {
  return new Promise((resolve) => {
    const child = spawn("git", ["diff", "--numstat", "--no-color", "HEAD"], {
      cwd: WORKSPACE,
      shell: process.platform === "win32",
    });
    let out = "";
    child.stdout.setEncoding("utf8");
    child.stdout.on("data", (c) => {
      out += c;
    });
    child.on("error", () => resolve({ files: [] }));
    child.on("close", async () => {
      const rows = out.split("\n").filter(Boolean);
      if (rows.length === 0) {
        resolve({ files: [] });
        return;
      }
      const files = [];
      for (const row of rows) {
        const [added, removed, file] = row.split("\t");
        const patch = await diffOf(file);
        files.push({
          path: file,
          status: added === "-" ? "B" : "M",
          added: Number(added) || 0,
          removed: Number(removed) || 0,
          patch,
        });
      }
      resolve({ files });
    });
  });
}

function diffOf(file) {
  return new Promise((resolve) => {
    const child = spawn("git", ["diff", "--no-color", "--", file], {
      cwd: WORKSPACE,
      shell: process.platform === "win32",
    });
    let out = "";
    child.stdout.setEncoding("utf8");
    child.stdout.on("data", (c) => {
      out += c;
    });
    child.on("error", () => resolve(""));
    child.on("close", () => resolve(out));
  });
}

// ---------- 方法表 ----------

function makeHandlers(ws) {
  return {
    async state() {
      return { machine: machineInfo(), workspaces: [workspaceInfo()], sessions: listSummaries() };
    },

    async "sessions.list"() {
      return { sessions: listSummaries() };
    },

    async "session.create"(params) {
      const title = typeof params.title === "string" ? params.title : "";
      const s = createSession(title);
      return { session: sessionSummary(s) };
    },

    async "session.open"(params) {
      const s = sessions.get(params.sessionId);
      if (!s) throw new Error("会话不存在");
      return snapshot(s);
    },

    async "session.send"(params) {
      const s = sessions.get(params.sessionId);
      if (!s) throw new Error("会话不存在");
      const text = String(params.text ?? "").trim();
      if (!text) throw new Error("指令为空");
      if (s.running) throw new Error("这个会话还在跑");

      s.messages.push({
        id: `m-${Date.now().toString(36)}`,
        role: "user",
        text,
        reasoning: null,
        createdAt: nowSeconds(),
        streaming: false,
      });
      if (s.messages.length === 1) s.title = text.slice(0, 24);
      s.running = true;
      touch(s);

      sessionEvent(ws, s, "turn.started", {});

      const runner = backend === "zcode" ? runZcode : runDemo;
      runner(ws, s, text).catch((error) => finishTurn(ws, s, error.message));
      return { ok: true };
    },

    async "session.stop"(params) {
      const s = sessions.get(params.sessionId);
      if (!s) throw new Error("会话不存在");
      if (s.child) {
        try {
          s.child.kill();
        } catch {}
      }
      s.running = false;
      s.child = null;
      touch(s);
      return { ok: true };
    },

    async "permission.respond"(params) {
      const requestId = params.requestId;
      for (const s of sessions.values()) {
        if (s.permissions.has(requestId)) s.permissions.delete(requestId);
      }
      return { ok: true };
    },

    async "files.tree"(params) {
      const rel = String(params.path ?? "");
      const target = rel ? path.resolve(WORKSPACE, rel) : WORKSPACE;
      if (!target.startsWith(WORKSPACE)) throw new Error("越界路径");
      return { entries: listTree(target, 2).map((e) => ({
        ...e,
        path: rel ? `${rel}/${e.path}`.replace(/\\/g, "/") : e.path,
      })) };
    },

    async "files.read"(params) {
      return readFileSafe(String(params.path ?? ""));
    },

    async "review.diff"() {
      return gitDiff();
    },

    async "terminal.exec"(params) {
      const command = String(params.command ?? "").trim();
      if (!command) throw new Error("命令为空");
      return runCommand(command);
    },
  };
}

// ---------- 服务 ----------

const server = http.createServer((req, res) => {
  if (req.url === "/health") {
    res.writeHead(200, { "content-type": "application/json" });
    res.end(JSON.stringify({ ok: true, backend, workspace: WORKSPACE, version: VERSION }));
    return;
  }
  res.writeHead(200, { "content-type": "text/plain; charset=utf-8" });
  res.end(
    [
      "ZCode Mobile bridge",
      `workspace: ${WORKSPACE}`,
      `backend: ${backend}`,
      `ws: ws://<本机IP>:${PORT}/zcode?token=${TOKEN}`,
    ].join("\n")
  );
});

const wss = new WebSocketServer({ server, path: "/zcode" });

wss.on("connection", (ws, req) => {
  const url = new URL(req.url, "http://localhost");
  const queryToken = url.searchParams.get("token") ?? "";
  let authed = queryToken === TOKEN;
  const handlers = makeHandlers(ws);

  ws.on("message", async (raw) => {
    let msg;
    try {
      msg = JSON.parse(raw.toString());
    } catch {
      return;
    }

    if (msg.type === "hello") {
      if (!authed) authed = msg.token === TOKEN;
      if (!authed) {
        emit(ws, "question", { question: "配对令牌不正确" });
        ws.close(4401, "bad token");
        return;
      }
      emit(ws, "pair", { state: "online" });
      emit(ws, "state", { machine: machineInfo(), workspaces: [workspaceInfo()], sessions: listSummaries() });
      return;
    }

    if (!authed) {
      send(ws, { id: msg.id, error: { code: 401, message: "未配对" } });
      return;
    }

    const handler = handlers[msg.method];
    if (!handler) {
      send(ws, { id: msg.id, error: { code: 404, message: `未知方法 ${msg.method}` } });
      return;
    }

    try {
      const result = await handler(msg.params ?? {});
      send(ws, { id: msg.id, result: result ?? {} });
    } catch (error) {
      send(ws, { id: msg.id, error: { code: 500, message: error.message } });
    }
  });
});

function localIPs() {
  const out = [];
  for (const list of Object.values(os.networkInterfaces())) {
    for (const item of list ?? []) {
      if (item.family === "IPv4" && !item.internal) out.push(item.address);
    }
  }
  return out;
}

function ping(host) {
  return `http://${host}:${PORT}/health`;
}

async function printBanner() {
  const ips = localIPs();
  console.log("");
  console.log("ZCode Mobile bridge");
  console.log(`  workspace : ${WORKSPACE}`);
  console.log(`  backend   : ${backend}${backend === "demo" ? "（未找到 zcode，演示模式）" : ""}`);
  console.log(`  token     : ${TOKEN}`);
  console.log("");
  console.log("手机连接地址（同一 Wi-Fi）：");
  for (const ip of ips) {
    console.log(`  ws://${ip}:${PORT}/zcode?token=${TOKEN}`);
  }
  console.log(`  本机自测：${ping("127.0.0.1")}`);
  console.log("");

  try {
    const qrcode = require("qrcode-terminal");
    const payload = ips.length ? `ws://${ips[0]}:${PORT}/zcode?token=${TOKEN}` : `ws://127.0.0.1:${PORT}/zcode?token=${TOKEN}`;
    qrcode.generate(payload, { small: true });
  } catch {
    console.log("（想要二维码就装一下 qrcode-terminal）");
  }
}

await detect();
server.listen(PORT, HOST, () => {
  printBanner();
});
