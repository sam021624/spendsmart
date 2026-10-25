/**
 * WalletScene – 150 frames (5 s @ 30 fps)
 *
 * Dark navy background · "Track Every Peso" · PhoneBezel(HomeScreen) from left ·
 * floating wallet card fragments stagger in from right · green accent line
 */
import React from "react";
import {
  AbsoluteFill,
  interpolate,
  spring,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { IdleFloat } from "../components/IdleFloat";
import { PhoneBezel } from "../components/PhoneBezel";
import { SceneTransition } from "../components/SceneTransition";
import { WordStagger } from "../components/WordStagger";
import { HomeScreen } from "../mocks/HomeScreen";

const FONT = "system-ui, -apple-system, 'SF Pro Display', sans-serif";

interface MiniCardProps {
  emoji: string;
  name: string;
  balance: string;
  gradient: string;
  delay: number;
  frame: number;
  fps: number;
  offsetY: number;
}

const MiniCard: React.FC<MiniCardProps> = ({
  emoji, name, balance, gradient, delay, frame, fps, offsetY,
}) => {
  const progress = spring({
    frame: Math.max(0, frame - delay),
    fps,
    config: { damping: 20, stiffness: 130, mass: 0.8 },
  });
  const tx = interpolate(progress, [0, 1], [180, 0]);
  const opacity = interpolate(progress, [0, 0.35], [0, 1], { extrapolateRight: "clamp" });

  return (
    <div
      style={{
        transform: `translateX(${tx}px) translateY(${offsetY}px)`,
        opacity,
        background: gradient,
        borderRadius: 20,
        padding: "14px 18px",
        width: 220,
        display: "flex",
        alignItems: "center",
        justifyContent: "space-between",
        boxShadow: "0 8px 32px rgba(0,0,0,0.35)",
        flexShrink: 0,
      }}
    >
      <div>
        <div style={{ fontSize: 12, color: "rgba(255,255,255,0.75)", fontFamily: FONT, fontWeight: 500 }}>{name}</div>
        <div style={{ fontSize: 20, fontWeight: 700, color: "#fff", fontFamily: FONT, letterSpacing: -0.5, marginTop: 4 }}>{balance}</div>
      </div>
      <div style={{ fontSize: 24 }}>{emoji}</div>
    </div>
  );
};

export const WalletScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, width } = useVideoConfig();

  // Phone slides in from left
  const phoneProgress = spring({
    frame: Math.max(0, frame - 5),
    fps,
    config: { damping: 18, stiffness: 95, mass: 1.0 },
  });
  const phoneTx = interpolate(phoneProgress, [0, 1], [-width * 0.45, 0]);
  const phoneOpacity = interpolate(phoneProgress, [0, 0.3], [0, 1], { extrapolateRight: "clamp" });

  // Accent line draws in
  const lineWidth = interpolate(frame, [20, 60], [0, 40], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const lineOpacity = interpolate(frame, [18, 30], [0, 1], { extrapolateRight: "clamp" });

  // Title
  const titleProgress = spring({ frame, fps, config: { damping: 18, stiffness: 120 } });
  const titleY = interpolate(titleProgress, [0, 1], [-40, 0]);
  const titleOpacity = interpolate(titleProgress, [0, 0.4], [0, 1], { extrapolateRight: "clamp" });

  // Subtitle
  const subOpacity = interpolate(frame, [12, 28], [0, 1], { extrapolateRight: "clamp" });

  return (
    <AbsoluteFill
      style={{
        background: "linear-gradient(150deg, #0f1923 0%, #1a2535 50%, #0d1520 100%)",
        overflow: "hidden",
      }}
    >
      {/* Phone (left side) */}
      <div
        style={{
          position: "absolute",
          left: 80,
          top: 0,
          bottom: 0,
          display: "flex",
          alignItems: "center",
        }}
      >
        <div style={{ transform: `translateX(${phoneTx}px)`, opacity: phoneOpacity }}>
          <IdleFloat delay={1.0}>
            <PhoneBezel scale={0.55} tiltY={8} tiltX={3}>
              <HomeScreen />
            </PhoneBezel>
          </IdleFloat>
        </div>
      </div>

      {/* Right column */}
      <div
        style={{
          position: "absolute",
          right: 80,
          top: 0,
          bottom: 0,
          width: 600,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          gap: 0,
        }}
      >
        {/* Title */}
        <div style={{ transform: `translateY(${titleY}px)`, opacity: titleOpacity, marginBottom: 6 }}>
          <div style={{ fontSize: 54, fontWeight: 800, color: "#fff", fontFamily: FONT, letterSpacing: -1.5, lineHeight: 1.1 }}>
            <WordStagger startDelay={0} staggerFrames={4}>
              Track Every Peso
            </WordStagger>
          </div>
        </div>

        {/* Accent line */}
        <div
          style={{
            height: 2,
            width: `${lineWidth}%`,
            background: "#52b788",
            borderRadius: 2,
            opacity: lineOpacity,
            marginBottom: 20,
          }}
        />

        {/* Subtitle */}
        <div style={{ opacity: subOpacity, marginBottom: 36 }}>
          <div style={{ fontSize: 20, color: "rgba(255,255,255,0.65)", fontFamily: FONT, lineHeight: 1.55 }}>
            Multiple wallets. Real-time balances.
          </div>
        </div>

        {/* Mini wallet cards */}
        <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
          <MiniCard
            emoji="💵" name="Cash"   balance="₱31,459"
            gradient="linear-gradient(135deg, #2d6a4f, #40916c)"
            delay={25} frame={frame} fps={fps} offsetY={0}
          />
          <MiniCard
            emoji="🏦" name="BPI"    balance="₱71,880"
            gradient="linear-gradient(135deg, #1a2a4a, #2d4a7a)"
            delay={35} frame={frame} fps={fps} offsetY={0}
          />
          <MiniCard
            emoji="📱" name="GCash"  balance="₱90,000"
            gradient="linear-gradient(135deg, #1565c0, #1e88e5)"
            delay={45} frame={frame} fps={fps} offsetY={0}
          />
        </div>
      </div>

      <SceneTransition type="fade" durationFrames={15} />
    </AbsoluteFill>
  );
};
