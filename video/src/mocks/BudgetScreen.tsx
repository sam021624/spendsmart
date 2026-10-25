/**
 * BudgetScreen mock – 390×844
 * Envelope budgeting: Ready to Assign card + envelope list with progress bars
 */
import React from "react";

const FONT = "system-ui, -apple-system, 'SF Pro Display', sans-serif";

const StatusBar: React.FC = () => (
  <div style={{ height: 44, display: "flex", alignItems: "center", justifyContent: "space-between", padding: "0 20px", flexShrink: 0 }}>
    <span style={{ fontSize: 15, fontWeight: 600, fontFamily: FONT, color: "#1a3a2d" }}>9:41</span>
    <div style={{ display: "flex", gap: 5, alignItems: "center", fontSize: 13, color: "#1a3a2d", fontWeight: 500, fontFamily: FONT }}>
      <span>●●●</span>
      <span>WiFi</span>
      <span>🔋</span>
    </div>
  </div>
);

const BottomNav: React.FC = () => {
  const items = [
    { id: "home", label: "Home", icon: "⊞" },
    { id: "budget", label: "Budget", icon: "◫" },
    { id: "plan", label: "Plan", icon: "◷" },
    { id: "history", label: "History", icon: "☰" },
  ];
  return (
    <div style={{ height: 83, borderTop: "1px solid rgba(0,0,0,0.08)", background: "#ffffff", display: "flex", alignItems: "flex-start", paddingTop: 10, flexShrink: 0, position: "relative" }}>
      <div style={{ position: "absolute", top: -22, left: "50%", transform: "translateX(-50%)", width: 56, height: 56, borderRadius: "50%", background: "linear-gradient(135deg, #2d6a4f, #52b788)", display: "flex", alignItems: "center", justifyContent: "center", boxShadow: "0 4px 16px rgba(45,106,79,0.4)", zIndex: 10 }}>
        <span style={{ color: "#fff", fontSize: 26, lineHeight: 1 }}>+</span>
      </div>
      {items.map((item) => (
        <div key={item.id} style={{ flex: 1, display: "flex", flexDirection: "column", alignItems: "center", gap: 3, opacity: item.id === "budget" ? 1 : 0.45 }}>
          <span style={{ fontSize: 20 }}>{item.icon}</span>
          <span style={{ fontSize: 10, fontFamily: FONT, fontWeight: item.id === "budget" ? 600 : 400, color: item.id === "budget" ? "#2d6a4f" : "#666" }}>{item.label}</span>
        </div>
      ))}
    </div>
  );
};

interface EnvelopeRowProps {
  emoji: string;
  name: string;
  spent: number;
  total: number;
  color: string;
  pct: number;
}

const EnvelopeRow: React.FC<EnvelopeRowProps> = ({ emoji, name, spent, total, color, pct }) => (
  <div style={{ background: "#ffffff", borderRadius: 16, padding: "14px 16px", display: "flex", flexDirection: "column", gap: 8 }}>
    <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
      <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
        <div style={{ width: 36, height: 36, borderRadius: 10, background: color + "22", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 17 }}>{emoji}</div>
        <div>
          <div style={{ fontSize: 14, fontWeight: 600, color: "#1a3a2d", fontFamily: FONT }}>{name}</div>
          <div style={{ fontSize: 11, color: "#888", fontFamily: FONT }}>₱{spent.toLocaleString()} spent</div>
        </div>
      </div>
      <div style={{ textAlign: "right" }}>
        <div style={{ fontSize: 14, fontWeight: 700, color: "#1a3a2d", fontFamily: FONT }}>₱{(total - spent).toLocaleString()}</div>
        <div style={{ fontSize: 11, color: "#aaa", fontFamily: FONT }}>of ₱{total.toLocaleString()}</div>
      </div>
    </div>
    {/* Progress bar */}
    <div style={{ height: 6, borderRadius: 3, background: "#f0f0f0", overflow: "hidden" }}>
      <div style={{ height: "100%", width: `${pct}%`, borderRadius: 3, background: color }} />
    </div>
    <div style={{ display: "flex", justifyContent: "space-between" }}>
      <span style={{ fontSize: 10, color: "#aaa", fontFamily: FONT }}>{pct}% used</span>
      <span style={{ fontSize: 10, color: "#aaa", fontFamily: FONT }}>₱{(total - spent).toLocaleString()} left</span>
    </div>
  </div>
);

export const BudgetScreen: React.FC = () => (
  <div style={{ width: 390, height: 844, background: "#f5f7f2", fontFamily: FONT, display: "flex", flexDirection: "column", overflow: "hidden" }}>
    <StatusBar />

    <div style={{ flex: 1, overflowY: "hidden", padding: "0 20px", display: "flex", flexDirection: "column", gap: 14 }}>
      {/* Header */}
      <div style={{ paddingTop: 8, display: "flex", justifyContent: "space-between", alignItems: "center" }}>
        <div style={{ fontSize: 22, fontWeight: 700, color: "#1a3a2d" }}>Budget</div>
        <div style={{ fontSize: 13, color: "#2d6a4f", fontWeight: 600 }}>August 2026</div>
      </div>

      {/* Ready to Assign card */}
      <div style={{ background: "linear-gradient(135deg, #2d6a4f 0%, #52b788 100%)", borderRadius: 20, padding: "20px 22px", color: "#fff", position: "relative", overflow: "hidden" }}>
        <div style={{ position: "absolute", right: -20, top: -20, width: 100, height: 100, borderRadius: "50%", background: "rgba(255,255,255,0.1)" }} />
        <div style={{ fontSize: 12, opacity: 0.85, fontWeight: 500 }}>Ready to Assign</div>
        <div style={{ fontSize: 30, fontWeight: 800, letterSpacing: -1, marginTop: 4 }}>₱45,200</div>
        <div style={{ fontSize: 11, opacity: 0.75, marginTop: 6 }}>Unallocated balance · Tap to assign</div>
        <div style={{ marginTop: 14, display: "flex", gap: 8 }}>
          <div style={{ background: "rgba(255,255,255,0.2)", borderRadius: 8, padding: "6px 14px", fontSize: 12, fontWeight: 600 }}>Assign All</div>
          <div style={{ background: "rgba(255,255,255,0.15)", borderRadius: 8, padding: "6px 14px", fontSize: 12, fontWeight: 500 }}>View Details</div>
        </div>
      </div>

      {/* Section title */}
      <div style={{ fontSize: 14, fontWeight: 600, color: "#1a3a2d" }}>Envelopes</div>

      {/* Envelope list */}
      <EnvelopeRow emoji="🍔" name="Food" spent={3200} total={5000} color="#f97316" pct={64} />
      <EnvelopeRow emoji="🚌" name="Transport" spent={1800} total={3000} color="#3b82f6" pct={60} />
      <EnvelopeRow emoji="🛍️" name="Shopping" spent={900} total={2000} color="#ec4899" pct={45} />
      <EnvelopeRow emoji="🎮" name="Fun" spent={400} total={1500} color="#a855f7" pct={27} />
    </div>

    <BottomNav />
  </div>
);
