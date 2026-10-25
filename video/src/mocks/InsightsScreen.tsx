/**
 * InsightsScreen mock – 390×844
 * AI coach card, period tabs, spending breakdown with donut approximation
 */
import React from "react";

const FONT = "system-ui, -apple-system, 'SF Pro Display', sans-serif";

const StatusBar: React.FC = () => (
  <div style={{ height: 44, display: "flex", alignItems: "center", justifyContent: "space-between", padding: "0 20px", flexShrink: 0 }}>
    <span style={{ fontSize: 15, fontWeight: 600, fontFamily: FONT, color: "#1a3a2d" }}>9:41</span>
    <div style={{ display: "flex", gap: 5, alignItems: "center", fontSize: 13, color: "#1a3a2d", fontWeight: 500, fontFamily: FONT }}>
      <span>WiFi 🔋</span>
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
        <div key={item.id} style={{ flex: 1, display: "flex", flexDirection: "column", alignItems: "center", gap: 3, opacity: item.id === "plan" ? 1 : 0.45 }}>
          <span style={{ fontSize: 20 }}>{item.icon}</span>
          <span style={{ fontSize: 10, fontFamily: FONT, fontWeight: item.id === "plan" ? 600 : 400, color: item.id === "plan" ? "#2d6a4f" : "#666" }}>{item.label}</span>
        </div>
      ))}
    </div>
  );
};

// CSS-only donut chart approximation using conic-gradient
const DonutChart: React.FC = () => {
  // Food 42% orange, Transport 28% blue, Shopping 18% pink, Fun 12% purple
  const gradient = `conic-gradient(
    #f97316 0% 42%,
    #3b82f6 42% 70%,
    #ec4899 70% 88%,
    #a855f7 88% 100%
  )`;
  return (
    <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 12 }}>
      <div style={{ position: "relative", width: 140, height: 140 }}>
        {/* Outer donut */}
        <div style={{ width: 140, height: 140, borderRadius: "50%", background: gradient }} />
        {/* Inner cutout */}
        <div style={{
          position: "absolute", top: "50%", left: "50%",
          transform: "translate(-50%, -50%)",
          width: 80, height: 80, borderRadius: "50%",
          background: "#f5f7f2",
          display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center",
        }}>
          <div style={{ fontSize: 10, color: "#888", fontFamily: FONT }}>Total</div>
          <div style={{ fontSize: 14, fontWeight: 700, color: "#1a3a2d", fontFamily: FONT }}>₱8,241</div>
        </div>
      </div>
      {/* Legend */}
      <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: "6px 16px" }}>
        {[
          { color: "#f97316", label: "Food", pct: "42%" },
          { color: "#3b82f6", label: "Transport", pct: "28%" },
          { color: "#ec4899", label: "Shopping", pct: "18%" },
          { color: "#a855f7", label: "Fun", pct: "12%" },
        ].map((item) => (
          <div key={item.label} style={{ display: "flex", alignItems: "center", gap: 6 }}>
            <div style={{ width: 8, height: 8, borderRadius: 2, background: item.color, flexShrink: 0 }} />
            <span style={{ fontSize: 11, color: "#555", fontFamily: FONT }}>{item.label}</span>
            <span style={{ fontSize: 11, fontWeight: 600, color: "#1a3a2d", fontFamily: FONT, marginLeft: "auto" }}>{item.pct}</span>
          </div>
        ))}
      </div>
    </div>
  );
};

export const InsightsScreen: React.FC = () => (
  <div style={{ width: 390, height: 844, background: "#f5f7f2", fontFamily: FONT, display: "flex", flexDirection: "column", overflow: "hidden" }}>
    <StatusBar />

    <div style={{ flex: 1, overflowY: "hidden", padding: "0 20px", display: "flex", flexDirection: "column", gap: 14 }}>
      {/* Header */}
      <div style={{ paddingTop: 8, display: "flex", justifyContent: "space-between", alignItems: "center" }}>
        <div style={{ fontSize: 22, fontWeight: 700, color: "#1a3a2d" }}>Insights</div>
      </div>

      {/* Period tabs */}
      <div style={{ display: "flex", background: "#e8efea", borderRadius: 12, padding: 3, gap: 2 }}>
        {["Today", "This Week", "This Month"].map((tab, i) => (
          <div key={tab} style={{ flex: 1, textAlign: "center", padding: "8px 0", borderRadius: 10, background: i === 2 ? "#ffffff" : "transparent", fontSize: 12, fontWeight: i === 2 ? 600 : 400, color: i === 2 ? "#2d6a4f" : "#888", boxShadow: i === 2 ? "0 1px 4px rgba(0,0,0,0.1)" : "none" }}>
            {tab}
          </div>
        ))}
      </div>

      {/* AI Coach card */}
      <div style={{ background: "linear-gradient(135deg, #5b21b6, #7c3aed)", borderRadius: 18, padding: "16px 18px", color: "#fff" }}>
        <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 8 }}>
          <div style={{ width: 28, height: 28, borderRadius: 8, background: "rgba(255,255,255,0.2)", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 14 }}>✦</div>
          <span style={{ fontSize: 13, fontWeight: 600, opacity: 0.9 }}>AI Coach</span>
        </div>
        <div style={{ fontSize: 14, lineHeight: 1.5, opacity: 0.95 }}>
          You've spent <strong>68%</strong> of your Food budget. Consider meal prepping to save on eating out this week.
        </div>
      </div>

      {/* Donut chart */}
      <div style={{ background: "#ffffff", borderRadius: 18, padding: "18px", display: "flex", flexDirection: "column", alignItems: "center", gap: 12 }}>
        <div style={{ fontSize: 14, fontWeight: 600, color: "#1a3a2d", alignSelf: "flex-start" }}>Spending Breakdown</div>
        <DonutChart />
      </div>

      {/* Top expenses */}
      <div style={{ background: "#ffffff", borderRadius: 18, padding: "14px 16px" }}>
        <div style={{ fontSize: 14, fontWeight: 600, color: "#1a3a2d", marginBottom: 10 }}>Top Expenses</div>
        {[
          { emoji: "🍔", name: "Food", amount: "₱3,200", trend: "+12%" },
          { emoji: "🚌", name: "Transport", amount: "₱1,800", trend: "-5%" },
          { emoji: "🛍️", name: "Shopping", amount: "₱900", trend: "+3%" },
        ].map((item) => (
          <div key={item.name} style={{ display: "flex", justifyContent: "space-between", alignItems: "center", paddingBottom: 10, borderBottom: "1px solid #f0f0f0", marginBottom: 10 }}>
            <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
              <span style={{ fontSize: 18 }}>{item.emoji}</span>
              <span style={{ fontSize: 13, fontWeight: 500, color: "#1a3a2d" }}>{item.name}</span>
            </div>
            <div style={{ textAlign: "right" }}>
              <div style={{ fontSize: 13, fontWeight: 700, color: "#1a3a2d" }}>{item.amount}</div>
              <div style={{ fontSize: 10, color: item.trend.startsWith("+") ? "#ef4444" : "#22c55e" }}>{item.trend} vs last month</div>
            </div>
          </div>
        ))}
      </div>
    </div>

    <BottomNav />
  </div>
);
