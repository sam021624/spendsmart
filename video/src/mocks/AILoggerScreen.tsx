/**
 * AILoggerScreen mock – 390×844
 * Chat interface: green user bubbles, white AI bubbles, lightning credit badge
 */
import React from "react";

const FONT = "system-ui, -apple-system, 'SF Pro Display', sans-serif";

const StatusBar: React.FC = () => (
  <div style={{ height: 44, display: "flex", alignItems: "center", justifyContent: "space-between", padding: "0 20px", flexShrink: 0 }}>
    <span style={{ fontSize: 15, fontWeight: 600, fontFamily: FONT, color: "#fff" }}>9:41</span>
    <div style={{ display: "flex", gap: 5, alignItems: "center", fontSize: 13, color: "#fff", fontWeight: 500, fontFamily: FONT }}>
      <span>WiFi 🔋</span>
    </div>
  </div>
);

export const AILoggerScreen: React.FC = () => (
  <div style={{ width: 390, height: 844, background: "#0a0f14", fontFamily: FONT, display: "flex", flexDirection: "column", overflow: "hidden" }}>
    <StatusBar />

    {/* Header */}
    <div style={{ padding: "8px 20px 12px", display: "flex", justifyContent: "space-between", alignItems: "center", flexShrink: 0 }}>
      <div>
        <div style={{ fontSize: 20, fontWeight: 700, color: "#fff" }}>AI Logger</div>
        <div style={{ fontSize: 12, color: "rgba(255,255,255,0.5)", marginTop: 2 }}>Describe any expense in plain language</div>
      </div>
      {/* Credits badge */}
      <div style={{ background: "linear-gradient(135deg, #5b21b6, #7c3aed)", borderRadius: 20, padding: "6px 12px", display: "flex", alignItems: "center", gap: 5 }}>
        <span style={{ fontSize: 13 }}>⚡</span>
        <span style={{ fontSize: 12, fontWeight: 700, color: "#fff" }}>10 credits</span>
      </div>
    </div>

    {/* Chat area */}
    <div style={{ flex: 1, overflowY: "hidden", padding: "0 16px", display: "flex", flexDirection: "column", gap: 12, justifyContent: "flex-end", paddingBottom: 12 }}>

      {/* AI welcome bubble */}
      <div style={{ display: "flex", gap: 8, alignItems: "flex-end" }}>
        <div style={{ width: 32, height: 32, borderRadius: "50%", background: "linear-gradient(135deg, #2d6a4f, #52b788)", display: "flex", alignItems: "center", justifyContent: "center", flexShrink: 0 }}>
          <span style={{ fontSize: 14 }}>✦</span>
        </div>
        <div style={{ background: "#1e2530", borderRadius: "18px 18px 18px 4px", padding: "12px 14px", maxWidth: "75%" }}>
          <div style={{ fontSize: 13, color: "#e8f0e5", lineHeight: 1.5 }}>
            Hi! I'm your AI expense logger. Just describe what you spent and I'll categorize it automatically. 🤖
          </div>
        </div>
      </div>

      {/* User bubble */}
      <div style={{ display: "flex", justifyContent: "flex-end" }}>
        <div style={{ background: "linear-gradient(135deg, #2d6a4f, #40916c)", borderRadius: "18px 18px 4px 18px", padding: "12px 14px", maxWidth: "75%" }}>
          <div style={{ fontSize: 13, color: "#fff", lineHeight: 1.5 }}>
            Spent ₱150 on burger lunch
          </div>
        </div>
      </div>

      {/* AI response bubble */}
      <div style={{ display: "flex", gap: 8, alignItems: "flex-end" }}>
        <div style={{ width: 32, height: 32, borderRadius: "50%", background: "linear-gradient(135deg, #2d6a4f, #52b788)", display: "flex", alignItems: "center", justifyContent: "center", flexShrink: 0 }}>
          <span style={{ fontSize: 14 }}>✦</span>
        </div>
        <div style={{ background: "#1e2530", borderRadius: "18px 18px 18px 4px", padding: "12px 14px", maxWidth: "80%" }}>
          <div style={{ fontSize: 13, color: "#e8f0e5", lineHeight: 1.5 }}>
            Logged <strong style={{ color: "#52b788" }}>₱150</strong> under <strong style={{ color: "#f97316" }}>Food 🍔</strong>
          </div>
          {/* Confirmation chip */}
          <div style={{ marginTop: 8, background: "rgba(45,106,79,0.25)", borderRadius: 10, padding: "6px 10px", display: "inline-flex", alignItems: "center", gap: 5 }}>
            <span style={{ fontSize: 11 }}>✅</span>
            <span style={{ fontSize: 11, color: "#74c69d", fontWeight: 600 }}>Transaction saved</span>
          </div>
        </div>
      </div>

      {/* User follow-up bubble */}
      <div style={{ display: "flex", justifyContent: "flex-end" }}>
        <div style={{ background: "linear-gradient(135deg, #2d6a4f, #40916c)", borderRadius: "18px 18px 4px 18px", padding: "12px 14px", maxWidth: "75%" }}>
          <div style={{ fontSize: 13, color: "#fff", lineHeight: 1.5 }}>
            Paid ₱280 for Grab ride to work
          </div>
        </div>
      </div>

      {/* AI second response */}
      <div style={{ display: "flex", gap: 8, alignItems: "flex-end" }}>
        <div style={{ width: 32, height: 32, borderRadius: "50%", background: "linear-gradient(135deg, #2d6a4f, #52b788)", display: "flex", alignItems: "center", justifyContent: "center", flexShrink: 0 }}>
          <span style={{ fontSize: 14 }}>✦</span>
        </div>
        <div style={{ background: "#1e2530", borderRadius: "18px 18px 18px 4px", padding: "12px 14px", maxWidth: "80%" }}>
          <div style={{ fontSize: 13, color: "#e8f0e5", lineHeight: 1.5 }}>
            Done! <strong style={{ color: "#52b788" }}>₱280</strong> logged under <strong style={{ color: "#3b82f6" }}>Transport 🚌</strong>
          </div>
          <div style={{ marginTop: 8, background: "rgba(45,106,79,0.25)", borderRadius: 10, padding: "6px 10px", display: "inline-flex", alignItems: "center", gap: 5 }}>
            <span style={{ fontSize: 11 }}>✅</span>
            <span style={{ fontSize: 11, color: "#74c69d", fontWeight: 600 }}>Transaction saved</span>
          </div>
        </div>
      </div>
    </div>

    {/* Input bar */}
    <div style={{ padding: "8px 16px 24px", background: "#111820", flexShrink: 0 }}>
      <div style={{ background: "#1e2530", borderRadius: 26, padding: "10px 16px", display: "flex", alignItems: "center", gap: 10, border: "1px solid rgba(255,255,255,0.08)" }}>
        <span style={{ fontSize: 16, opacity: 0.5 }}>💬</span>
        <span style={{ flex: 1, fontSize: 13, color: "rgba(255,255,255,0.35)", fontFamily: FONT }}>e.g. Spent PHP 150 on Burger</span>
        <div style={{ width: 32, height: 32, borderRadius: "50%", background: "#2d6a4f", display: "flex", alignItems: "center", justifyContent: "center" }}>
          <span style={{ color: "#fff", fontSize: 15 }}>↑</span>
        </div>
      </div>
    </div>
  </div>
);
