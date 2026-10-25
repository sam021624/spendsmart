/**
 * BudgetScene – 180 frames (6 s @ 30 fps)
 *
 * Light cream background · "Smart Budgeting" title · animated progress rings ·
 * PhoneBezel(BudgetScreen) slides in from right · SceneTransition slide-left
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
import { BudgetScreen } from "../mocks/BudgetScreen";

const FONT = "system-ui, -apple-system, 'SF Pro Display', sans-serif";

// CSS conic-gradient ring that "draws in" via interpolated percentage
interface ProgressRingProps {
  emoji: string;
  label: string;
  color: string;
  targetPct: number;
  startFrame: number;
  frame: number;
}

const ProgressRing: React.FC<ProgressRingProps> = ({
  emoji, label, color, targetPct, startFrame, frame,
}) => {
  const t = Math.max(0, frame - startFrame);
  // Linearly fill over 40 frames
  const pct = interpolate(t, [0, 40], [0, targetPct], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const displayPct = Math.round(pct);
  const gradient = `conic-gradient(${color} 0% ${pct}%, rgba(255,255,255,0.15) ${pct}% 100%)`;

  return (
    <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 8 }}>
      <div style={{ position: "relative", width: 80, height: 80 }}>
        <div style={{ width: 80, height: 80, borderRadius: "50%", background: gradient }} />
        {/* Inner cutout */}
        <div style={{
          position: "absolute", top: "50%", left: "50%",
          transform: "translate(-50%, -50%)",
          width: 52, height: 52, borderRadius: "50%",
          background: "#f0f5ee",
          display: "flex", alignItems: "center", justifyContent: "center",
          fontSize: 20,
        }}>
          {emoji}
        </div>
      </div>
      <div style={{ textAlign: "center" }}>
        <div style={{ fontSize: 20, fontWeight: 700, color: "#1a3a2d", fontFamily: FONT }}>{displayPct}%</div>
        <div style={{ fontSize: 12, color: "#666", fontFamily: FONT }}>{label}</div>
      </div>
    </div>
  );
};

export const BudgetScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, width } = useVideoConfig();

  // Title
  const titleProgress = spring({ frame, fps, config: { damping: 18, stiffness: 120 } });
  const titleY = interpolate(titleProgress, [0, 1], [-40, 0]);
  const titleOpacity = interpolate(titleProgress, [0, 0.4], [0, 1], { extrapolateRight: "clamp" });

  // Subtitle
  const subOpacity = interpolate(frame, [15, 30], [0, 1], { extrapolateRight: "clamp" });
  const subY = interpolate(frame, [15, 30], [12, 0], { extrapolateRight: "clamp" });

  // Phone slides in from right
  const phoneProgress = spring({
    frame: Math.max(0, frame - 5),
    fps,
    config: { damping: 18, stiffness: 90, mass: 1.1 },
  });
  const phoneTx = interpolate(phoneProgress, [0, 1], [width * 0.5, 0]);
  const phoneOpacity = interpolate(phoneProgress, [0, 0.3], [0, 1], { extrapolateRight: "clamp" });

  return (
    <AbsoluteFill
      style={{
        background: "linear-gradient(160deg, #f0f5ee 0%, #e8f0e5 100%)",
        overflow: "hidden",
      }}
    >
      {/* Left column: text + rings */}
      <div
        style={{
          position: "absolute",
          left: 80,
          top: 0,
          bottom: 0,
          width: 680,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          gap: 0,
        }}
      >
        {/* Title */}
        <div style={{ transform: `translateY(${titleY}px)`, opacity: titleOpacity, marginBottom: 12 }}>
          <div style={{ fontSize: 56, fontWeight: 800, color: "#1a3a2d", fontFamily: FONT, letterSpacing: -1.5, lineHeight: 1.1 }}>
            <WordStagger startDelay={0} staggerFrames={4}>
              Smart Budgeting
            </WordStagger>
          </div>
        </div>

        {/* Subtitle */}
        <div style={{ opacity: subOpacity, transform: `translateY(${subY}px)`, marginBottom: 48 }}>
          <div style={{ fontSize: 22, color: "#3d6b55", fontFamily: FONT, lineHeight: 1.5, fontWeight: 400 }}>
            Allocate every peso before you spend it.
          </div>
        </div>

        {/* Progress rings row */}
        <div style={{ display: "flex", gap: 32 }}>
          <ProgressRing emoji="🍔" label="Food"      color="#f97316" targetPct={64} startFrame={20} frame={frame} />
          <ProgressRing emoji="🚌" label="Transport" color="#3b82f6" targetPct={60} startFrame={30} frame={frame} />
          <ProgressRing emoji="🛍️" label="Shopping"  color="#ec4899" targetPct={45} startFrame={40} frame={frame} />
        </div>
      </div>

      {/* Phone */}
      <div
        style={{
          position: "absolute",
          right: 80,
          top: 0,
          bottom: 0,
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
        }}
      >
        <div style={{ transform: `translateX(${phoneTx}px)`, opacity: phoneOpacity }}>
          <IdleFloat delay={0.2}>
            <PhoneBezel scale={0.55} tiltY={-6} tiltX={2}>
              <BudgetScreen />
            </PhoneBezel>
          </IdleFloat>
        </div>
      </div>

      <SceneTransition type="slide-left" durationFrames={12} color="#e8f0e5" />
    </AbsoluteFill>
  );
};
