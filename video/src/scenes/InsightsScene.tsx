/**
 * InsightsScene – 150 frames (5 s @ 30 fps)
 *
 * Deep green background · "Smart Insights" · PhoneBezel(InsightsScreen) from right ·
 * animated stat counters · decorative CSS donut ring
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
import { InsightsScreen } from "../mocks/InsightsScreen";

const FONT = "system-ui, -apple-system, 'SF Pro Display', sans-serif";

// Animated number counter
const CountUp: React.FC<{ target: number; prefix?: string; suffix?: string; startFrame: number; frame: number }> = ({
  target, prefix = "", suffix = "", startFrame, frame,
}) => {
  const elapsed = Math.max(0, frame - startFrame);
  const pct = interpolate(elapsed, [0, 50], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const value = Math.round(pct * target);
  return <span>{prefix}{value.toLocaleString()}{suffix}</span>;
};

// Decorative donut ring segments
const DecoDonut: React.FC<{ frame: number }> = ({ frame }) => {
  const pct = interpolate(frame, [15, 70], [0, 100], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const gradient = `conic-gradient(
    #f97316 0% ${pct * 0.42}%,
    #3b82f6 ${pct * 0.42}% ${pct * 0.70}%,
    #ec4899 ${pct * 0.70}% ${pct * 0.88}%,
    #a855f7 ${pct * 0.88}% ${pct}%,
    rgba(255,255,255,0.08) ${pct}% 100%
  )`;
  return (
    <div style={{ position: "relative", width: 120, height: 120 }}>
      <div style={{ width: 120, height: 120, borderRadius: "50%", background: gradient }} />
      <div style={{
        position: "absolute", top: "50%", left: "50%",
        transform: "translate(-50%,-50%)",
        width: 72, height: 72, borderRadius: "50%",
        background: "#1a4731",
        display: "flex", alignItems: "center", justifyContent: "center",
      }}>
        <span style={{ fontSize: 28 }}>📊</span>
      </div>
    </div>
  );
};

export const InsightsScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, width } = useVideoConfig();

  // Phone from right
  const phoneProgress = spring({
    frame: Math.max(0, frame - 5),
    fps,
    config: { damping: 18, stiffness: 95, mass: 1.0 },
  });
  const phoneTx = interpolate(phoneProgress, [0, 1], [width * 0.5, 0]);
  const phoneOpacity = interpolate(phoneProgress, [0, 0.3], [0, 1], { extrapolateRight: "clamp" });

  // Title
  const titleProgress = spring({ frame, fps, config: { damping: 18, stiffness: 120 } });
  const titleY = interpolate(titleProgress, [0, 1], [-40, 0]);
  const titleOpacity = interpolate(titleProgress, [0, 0.4], [0, 1], { extrapolateRight: "clamp" });

  // Stat block entries
  const statOpacity = interpolate(frame, [25, 45], [0, 1], { extrapolateRight: "clamp" });
  const statY = interpolate(frame, [25, 45], [20, 0], { extrapolateRight: "clamp" });

  return (
    <AbsoluteFill
      style={{
        background: "radial-gradient(ellipse at 60% 50%, #1a4731 0%, #0d2b1f 100%)",
        overflow: "hidden",
      }}
    >
      {/* Left column */}
      <div
        style={{
          position: "absolute",
          left: 80,
          top: 0,
          bottom: 0,
          width: 640,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          gap: 0,
        }}
      >
        {/* Title */}
        <div style={{ transform: `translateY(${titleY}px)`, opacity: titleOpacity, marginBottom: 14 }}>
          <div style={{ fontSize: 56, fontWeight: 800, color: "#fff", fontFamily: FONT, letterSpacing: -1.5, lineHeight: 1.1 }}>
            <WordStagger startDelay={0} staggerFrames={5}>
              Smart Insights
            </WordStagger>
          </div>
        </div>

        {/* Stat counters */}
        <div style={{ opacity: statOpacity, transform: `translateY(${statY}px)`, display: "flex", flexDirection: "column", gap: 16, marginBottom: 36 }}>
          <div style={{ background: "rgba(255,255,255,0.08)", borderRadius: 16, padding: "16px 20px", display: "inline-flex", flexDirection: "column", alignSelf: "flex-start" }}>
            <div style={{ fontSize: 32, fontWeight: 800, color: "#52b788", fontFamily: FONT, letterSpacing: -1 }}>
              <CountUp prefix="₱" target={45200} startFrame={30} frame={frame} />
            </div>
            <div style={{ fontSize: 13, color: "rgba(255,255,255,0.6)", fontFamily: FONT, marginTop: 4 }}>saved this month</div>
          </div>

          <div style={{ background: "rgba(255,255,255,0.08)", borderRadius: 16, padding: "16px 20px", display: "inline-flex", flexDirection: "column", alignSelf: "flex-start" }}>
            <div style={{ fontSize: 32, fontWeight: 800, color: "#f97316", fontFamily: FONT, letterSpacing: -1 }}>
              <CountUp target={68} suffix="%" startFrame={38} frame={frame} />
            </div>
            <div style={{ fontSize: 13, color: "rgba(255,255,255,0.6)", fontFamily: FONT, marginTop: 4 }}>budget used</div>
          </div>
        </div>

        {/* Donut ring */}
        <DecoDonut frame={frame} />
      </div>

      {/* Phone (right) */}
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
          <IdleFloat delay={0.4}>
            <PhoneBezel scale={0.55} tiltY={-7} tiltX={2}>
              <InsightsScreen />
            </PhoneBezel>
          </IdleFloat>
        </div>
      </div>

      <SceneTransition type="fade" durationFrames={15} />
    </AbsoluteFill>
  );
};
