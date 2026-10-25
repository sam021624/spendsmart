/**
 * GoalsScreen mock – 390×844
 * Savings goals: two goal cards with progress bars
 */
import React from "react";

const FONT = "system-ui, -apple-system, 'SF Pro Display', sans-serif";

const StatusBar: React.FC = () => (
  <div style={{ height: 44, display: "flex", alignItems: "center", justifyContent: "space-between", padding: "0 20px", flexShrink: 0 }}>
    <span style={{ fontSize: 15, fontWeight: 600, fontFamily: FONT, color: "#1a3a2d" }}>9:41</span>
    <div style={{ fontSize: 13, color: "#1a3a2d", fontWeight: 500, fontFamily: FONT }}>WiFi 🔋</div>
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

interface GoalCardProps {
  emoji: string;
  name: string;
  saved: number;
  target: number;
  pct: number;
  daysLeft: number;
}

const GoalCard: React.FC<GoalCardProps> = ({ emoji, name, saved, target, pct, daysLeft }) => (
  <div style={{ background: "#ffffff", borderRadius: 20, padding: "18px 20px", boxShadow: "0 2px 12px rgba(0,0,0,0.06)" }}>
    <div style={{ display: "flex", justifyContent: "space-between", alignItems: "flex-start", marginBottom: 14 }}>
      <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
        <div style={{ width: 44, height: 44, borderRadius: 14, background: "linear-gradient(135deg, #e8f5e9, #c8e6c9)", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 22 }}>
          {emoji}
        </div>
        <div>
          <div style={{ fontSize: 15, fontWeight: 700, color: "#1a3a2d", fontFamily: FONT }}>{name}</div>
          <div style={{ fontSize: 11, color: "#888", fontFamily: FONT, marginTop: 2 }}>{daysLeft} days left</div>
        </div>
      </div>
      <div style={{ textAlign: "right" }}>
        <div style={{ fontSize: 15, fontWeight: 700, color: "#1a3a2d", fontFamily: FONT }}>₱{saved.toLocaleString()}</div>
        <div style={{ fontSize: 11, color: "#aaa", fontFamily: FONT }}>of ₱{target.toLocaleString()}</div>
      </div>
    </div>
    {/* Progress bar */}
    <div style={{ height: 8, borderRadius: 4, background: "#e8f5e9", overflow: "hidden", marginBottom: 8 }}>
      <div style={{ height: "100%", width: `${pct}%`, borderRadius: 4, background: "linear-gradient(90deg, #2d6a4f, #52b788)" }} />
    </div>
    <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
      <span style={{ fontSize: 12, fontWeight: 600, color: "#2d6a4f", fontFamily: FONT }}>{pct}% saved</span>
      <span style={{ fontSize: 12, color: "#aaa", fontFamily: FONT }}>₱{(target - saved).toLocaleString()} to go</span>
    </div>
  </div>
);

export const GoalsScreen: React.FC = () => (
  <div style={{ width: 390, height: 844, background: "#f5f7f2", fontFamily: FONT, display: "flex", flexDirection: "column", overflow: "hidden" }}>
    <StatusBar />

    <div style={{ flex: 1, overflowY: "hidden", padding: "0 20px", display: "flex", flexDirection: "column", gap: 16 }}>
      {/* Header */}
      <div style={{ paddingTop: 8, display: "flex", justifyContent: "space-between", alignItems: "center" }}>
        <div style={{ fontSize: 22, fontWeight: 700, color: "#1a3a2d" }}>Savings Goals</div>
        <div style={{ width: 32, height: 32, borderRadius: 10, background: "#2d6a4f", display: "flex", alignItems: "center", justifyContent: "center" }}>
          <span style={{ color: "#fff", fontSize: 18 }}>+</span>
        </div>
      </div>

      {/* Summary strip */}
      <div style={{ background: "linear-gradient(135deg, #2d6a4f, #52b788)", borderRadius: 16, padding: "14px 18px", display: "flex", justifyContent: "space-between", alignItems: "center", color: "#fff" }}>
        <div>
          <div style={{ fontSize: 11, opacity: 0.8 }}>Total Saved</div>
          <div style={{ fontSize: 22, fontWeight: 800, letterSpacing: -0.5, marginTop: 2 }}>₱20,500</div>
        </div>
        <div style={{ textAlign: "right" }}>
          <div style={{ fontSize: 11, opacity: 0.8 }}>Total Target</div>
          <div style={{ fontSize: 22, fontWeight: 800, letterSpacing: -0.5, marginTop: 2 }}>₱75,000</div>
        </div>
      </div>

      {/* Goal cards */}
      <GoalCard emoji="🛡️" name="Emergency Fund" saved={12000} target={50000} pct={24} daysLeft={180} />
      <GoalCard emoji="✈️" name="Vacation" saved={8500} target={25000} pct={34} daysLeft={90} />

      {/* Add new goal prompt */}
      <div style={{ borderRadius: 20, border: "2px dashed #b7e4c7", padding: "20px", display: "flex", flexDirection: "column", alignItems: "center", gap: 8 }}>
        <div style={{ width: 40, height: 40, borderRadius: 12, background: "#e8f5e9", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 20 }}>
          ＋
        </div>
        <div style={{ fontSize: 14, fontWeight: 600, color: "#2d6a4f", fontFamily: FONT }}>Add a new goal</div>
        <div style={{ fontSize: 12, color: "#888", fontFamily: FONT, textAlign: "center" }}>Start saving towards your next milestone</div>
      </div>
    </div>

    <BottomNav />
  </div>
);
