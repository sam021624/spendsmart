/**
 * WalletScreen mock – 390×844
 * Wallet detail: Cash ₱31,459, recent transactions
 */
import React from "react";

const FONT = "system-ui, -apple-system, 'SF Pro Display', sans-serif";

const StatusBar: React.FC = () => (
  <div style={{ height: 44, display: "flex", alignItems: "center", justifyContent: "space-between", padding: "0 20px", flexShrink: 0 }}>
    <span style={{ fontSize: 15, fontWeight: 600, fontFamily: FONT, color: "#fff" }}>9:41</span>
    <div style={{ fontSize: 13, color: "#fff", fontWeight: 500, fontFamily: FONT }}>WiFi 🔋</div>
  </div>
);

interface TxRowProps {
  emoji: string;
  name: string;
  category: string;
  amount: string;
  isIncome?: boolean;
  date: string;
}

const TxRow: React.FC<TxRowProps> = ({ emoji, name, category, amount, isIncome = false, date }) => (
  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", paddingBottom: 14, borderBottom: "1px solid #f0f5ee", marginBottom: 14 }}>
    <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
      <div style={{ width: 40, height: 40, borderRadius: 12, background: isIncome ? "#e8f5e9" : "#f5f5f5", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 18 }}>
        {emoji}
      </div>
      <div>
        <div style={{ fontSize: 14, fontWeight: 600, color: "#1a3a2d", fontFamily: FONT }}>{name}</div>
        <div style={{ fontSize: 11, color: "#aaa", fontFamily: FONT, marginTop: 2 }}>{category} · {date}</div>
      </div>
    </div>
    <div style={{ fontSize: 15, fontWeight: 700, color: isIncome ? "#2d6a4f" : "#1a3a2d", fontFamily: FONT }}>
      {isIncome ? "+" : "-"}{amount}
    </div>
  </div>
);

export const WalletScreen: React.FC = () => (
  <div style={{ width: 390, height: 844, background: "#f5f7f2", fontFamily: FONT, display: "flex", flexDirection: "column", overflow: "hidden" }}>
    {/* Hero section */}
    <div style={{ background: "linear-gradient(160deg, #2d6a4f 0%, #40916c 60%, #52b788 100%)", padding: "0 20px 24px", flexShrink: 0, position: "relative", overflow: "hidden" }}>
      <div style={{ position: "absolute", right: -40, top: -40, width: 150, height: 150, borderRadius: "50%", background: "rgba(255,255,255,0.08)" }} />
      <div style={{ position: "absolute", right: 20, bottom: -30, width: 100, height: 100, borderRadius: "50%", background: "rgba(255,255,255,0.06)" }} />
      <StatusBar />
      {/* Back button */}
      <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 16 }}>
        <span style={{ fontSize: 20, color: "rgba(255,255,255,0.8)" }}>←</span>
        <span style={{ fontSize: 13, color: "rgba(255,255,255,0.8)", fontWeight: 500 }}>All Wallets</span>
      </div>
      <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 16 }}>
        <div style={{ width: 48, height: 48, borderRadius: 14, background: "rgba(255,255,255,0.2)", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 24 }}>
          💵
        </div>
        <div>
          <div style={{ fontSize: 14, color: "rgba(255,255,255,0.75)", fontWeight: 500 }}>Cash Wallet</div>
          <div style={{ fontSize: 28, fontWeight: 800, color: "#fff", letterSpacing: -0.5, marginTop: 2 }}>₱31,459</div>
        </div>
      </div>
      {/* Quick actions */}
      <div style={{ display: "flex", gap: 8 }}>
        {["Send", "Receive", "Transfer"].map((action) => (
          <div key={action} style={{ flex: 1, background: "rgba(255,255,255,0.18)", borderRadius: 12, padding: "10px 0", textAlign: "center", fontSize: 12, fontWeight: 600, color: "#fff" }}>
            {action}
          </div>
        ))}
      </div>
    </div>

    {/* Transactions */}
    <div style={{ flex: 1, overflowY: "hidden", padding: "0 20px", display: "flex", flexDirection: "column" }}>
      <div style={{ paddingTop: 16, paddingBottom: 10, fontSize: 15, fontWeight: 700, color: "#1a3a2d" }}>Recent Transactions</div>
      <TxRow emoji="🍔" name="Jollibee" category="Food" amount="₱150" date="Today" />
      <TxRow emoji="🚗" name="Grab" category="Transport" amount="₱280" date="Today" />
      <TxRow emoji="💼" name="Salary" category="Income" amount="₱35,000" isIncome date="Aug 30" />
      <TxRow emoji="🛒" name="SM Supermarket" category="Shopping" amount="₱620" date="Aug 29" />
      <TxRow emoji="☕" name="Starbucks" category="Food" amount="₱195" date="Aug 28" />
    </div>

    {/* Bottom nav area */}
    <div style={{ height: 83, borderTop: "1px solid rgba(0,0,0,0.08)", background: "#ffffff", flexShrink: 0 }} />
  </div>
);
