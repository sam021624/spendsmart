/**
 * HomeScreen mock – 390×844 logical iPhone size
 * Dashboard: greeting, total balance card, wallet cards, bottom nav
 */
import React from "react";

const FONT = "system-ui, -apple-system, 'SF Pro Display', sans-serif";

// ── Shared primitives ─────────────────────────────────────────────────────

const StatusBar: React.FC = () => (
  <div
    style={{
      height: 44,
      display: "flex",
      alignItems: "center",
      justifyContent: "space-between",
      padding: "0 20px",
      flexShrink: 0,
    }}
  >
    <span style={{ fontSize: 15, fontWeight: 600, fontFamily: FONT, color: "#1a3a2d" }}>
      9:41
    </span>
    <div style={{ display: "flex", gap: 6, alignItems: "center" }}>
      <svg width="17" height="12" viewBox="0 0 17 12" fill="none">
        <rect x="0" y="3" width="3" height="9" rx="1" fill="#1a3a2d" />
        <rect x="4.5" y="2" width="3" height="10" rx="1" fill="#1a3a2d" />
        <rect x="9" y="0.5" width="3" height="11.5" rx="1" fill="#1a3a2d" />
        <rect x="13.5" y="0" width="3" height="12" rx="1" fill="#1a3a2d" opacity="0.3" />
      </svg>
      <svg width="16" height="12" viewBox="0 0 16 12" fill="none">
        <path d="M8 2.5C9.9 2.5 11.6 3.3 12.8 4.6L14.2 3.1C12.6 1.4 10.4 0.4 8 0.4C5.6 0.4 3.4 1.4 1.8 3.1L3.2 4.6C4.4 3.3 6.1 2.5 8 2.5Z" fill="#1a3a2d" />
        <path d="M8 5.5C9.2 5.5 10.3 6 11.1 6.8L12.5 5.3C11.3 4.2 9.7 3.5 8 3.5C6.3 3.5 4.7 4.2 3.5 5.3L4.9 6.8C5.7 6 6.8 5.5 8 5.5Z" fill="#1a3a2d" />
        <circle cx="8" cy="10" r="1.5" fill="#1a3a2d" />
      </svg>
      <div style={{ display: "flex", gap: 1, alignItems: "center" }}>
        <div style={{ width: 22, height: 11, borderRadius: 3, border: "1.5px solid #1a3a2d", position: "relative", display: "flex", alignItems: "center", padding: "0 2px" }}>
          <div style={{ width: "75%", height: 7, borderRadius: 1.5, background: "#2d6a4f" }} />
          <div style={{ width: 2, height: 5, borderRadius: 1, background: "#1a3a2d", position: "absolute", right: -3, top: "50%", transform: "translateY(-50%)" }} />
        </div>
      </div>
    </div>
  </div>
);

const BottomNav: React.FC<{ active?: string }> = ({ active = "home" }) => {
  const items = [
    { id: "home", label: "Home", icon: "⊞" },
    { id: "budget", label: "Budget", icon: "◫" },
    { id: "plan", label: "Plan", icon: "◷" },
    { id: "history", label: "History", icon: "☰" },
  ];
  return (
    <div
      style={{
        height: 83,
        borderTop: "1px solid rgba(0,0,0,0.08)",
        background: "#ffffff",
        display: "flex",
        alignItems: "flex-start",
        paddingTop: 10,
        flexShrink: 0,
        position: "relative",
      }}
    >
      {/* FAB */}
      <div
        style={{
          position: "absolute",
          top: -22,
          left: "50%",
          transform: "translateX(-50%)",
          width: 56,
          height: 56,
          borderRadius: "50%",
          background: "linear-gradient(135deg, #2d6a4f, #52b788)",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          boxShadow: "0 4px 16px rgba(45,106,79,0.4)",
          zIndex: 10,
        }}
      >
        <span style={{ color: "#fff", fontSize: 26, lineHeight: 1 }}>+</span>
      </div>
      {items.map((item) => (
        <div
          key={item.id}
          style={{
            flex: 1,
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 3,
            opacity: item.id === active ? 1 : 0.45,
          }}
        >
          <span style={{ fontSize: 20 }}>{item.icon}</span>
          <span
            style={{
              fontSize: 10,
              fontFamily: FONT,
              fontWeight: item.id === active ? 600 : 400,
              color: item.id === active ? "#2d6a4f" : "#666",
            }}
          >
            {item.label}
          </span>
        </div>
      ))}
    </div>
  );
};

// ── HomeScreen ────────────────────────────────────────────────────────────

export const HomeScreen: React.FC = () => (
  <div
    style={{
      width: 390,
      height: 844,
      background: "#f5f7f2",
      fontFamily: FONT,
      display: "flex",
      flexDirection: "column",
      overflow: "hidden",
    }}
  >
    <StatusBar />

    {/* Scrollable content */}
    <div style={{ flex: 1, overflowY: "hidden", padding: "0 20px", display: "flex", flexDirection: "column", gap: 16 }}>
      {/* Greeting */}
      <div style={{ paddingTop: 8 }}>
        <div style={{ fontSize: 13, color: "#666", fontWeight: 400 }}>Good morning,</div>
        <div style={{ fontSize: 22, fontWeight: 700, color: "#1a3a2d", marginTop: 2 }}>Sam 👋</div>
      </div>

      {/* Total Balance card */}
      <div
        style={{
          background: "linear-gradient(135deg, #2d6a4f 0%, #52b788 100%)",
          borderRadius: 20,
          padding: "22px 24px",
          color: "#fff",
          position: "relative",
          overflow: "hidden",
        }}
      >
        {/* decorative circle */}
        <div style={{ position: "absolute", right: -30, top: -30, width: 120, height: 120, borderRadius: "50%", background: "rgba(255,255,255,0.1)" }} />
        <div style={{ position: "absolute", right: 20, bottom: -40, width: 100, height: 100, borderRadius: "50%", background: "rgba(255,255,255,0.07)" }} />
        <div style={{ fontSize: 13, opacity: 0.85, fontWeight: 500 }}>Total Balance</div>
        <div style={{ fontSize: 34, fontWeight: 800, letterSpacing: -1, marginTop: 4, position: "relative", zIndex: 1 }}>
          ₱193,339<span style={{ fontSize: 20, fontWeight: 600 }}>.00</span>
        </div>
        <div style={{ marginTop: 12, display: "flex", gap: 16, fontSize: 12, opacity: 0.82 }}>
          <span>↑ ₱35,000 income</span>
          <span>↓ ₱8,241 expenses</span>
        </div>
      </div>

      {/* Wallet cards */}
      <div>
        <div style={{ fontSize: 14, fontWeight: 600, color: "#1a3a2d", marginBottom: 10 }}>My Wallets</div>
        <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
          {/* Cash */}
          <div style={{ background: "linear-gradient(135deg, #2d6a4f, #40916c)", borderRadius: 16, padding: "16px 18px", display: "flex", justifyContent: "space-between", alignItems: "center", color: "#fff" }}>
            <div>
              <div style={{ fontSize: 12, opacity: 0.8, fontWeight: 500 }}>Cash</div>
              <div style={{ fontSize: 22, fontWeight: 700, letterSpacing: -0.5, marginTop: 2 }}>₱31,459</div>
            </div>
            <div style={{ width: 36, height: 36, borderRadius: 12, background: "rgba(255,255,255,0.2)", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 18 }}>
              💵
            </div>
          </div>
          {/* BPI */}
          <div style={{ background: "linear-gradient(135deg, #1a2a4a, #2d4a7a)", borderRadius: 16, padding: "16px 18px", display: "flex", justifyContent: "space-between", alignItems: "center", color: "#fff" }}>
            <div>
              <div style={{ fontSize: 12, opacity: 0.8, fontWeight: 500 }}>BPI</div>
              <div style={{ fontSize: 22, fontWeight: 700, letterSpacing: -0.5, marginTop: 2 }}>₱71,880</div>
            </div>
            <div style={{ width: 36, height: 36, borderRadius: 12, background: "rgba(255,255,255,0.2)", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 18 }}>
              🏦
            </div>
          </div>
          {/* GCash */}
          <div style={{ background: "linear-gradient(135deg, #1565c0, #1e88e5)", borderRadius: 16, padding: "16px 18px", display: "flex", justifyContent: "space-between", alignItems: "center", color: "#fff" }}>
            <div>
              <div style={{ fontSize: 12, opacity: 0.8, fontWeight: 500 }}>GCash</div>
              <div style={{ fontSize: 22, fontWeight: 700, letterSpacing: -0.5, marginTop: 2 }}>₱90,000</div>
            </div>
            <div style={{ width: 36, height: 36, borderRadius: 12, background: "rgba(255,255,255,0.2)", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 18 }}>
              📱
            </div>
          </div>
        </div>
      </div>
    </div>

    <BottomNav active="home" />
  </div>
);
