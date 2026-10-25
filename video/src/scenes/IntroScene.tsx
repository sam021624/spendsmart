/**
 * IntroScene – 150 frames (5 s @ 30 fps)
 *
 * Dark green radial background · logo badge spring-in · WordStagger wordmark ·
 * tagline fade · pill badges · PhoneBezel(HomeScreen) slides up · particles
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

// Fixed-position decorative particles (no Math.random at render time)
const PARTICLES: Array<{ x: number; y: number; r: number; phase: number }> = [
  { x: 120, y: 80,  r: 4,   phase: 0   },
  { x: 820, y: 160, r: 3,   phase: 1.1 },
  { x: 300, y: 500, r: 5,   phase: 0.5 },
  { x: 1600,y: 300, r: 4,   phase: 1.8 },
  { x: 1750,y: 700, r: 3.5, phase: 0.8 },
  { x: 600, y: 900, r: 3,   phase: 2.2 },
  { x: 1400,y: 920, r: 4.5, phase: 1.4 },
  { x: 80,  y: 700, r: 3,   phase: 0.3 },
];

const Particles: React.FC<{ frame: number }> = ({ frame }) => (
  <>
    {PARTICLES.map((p, i) => {
      const opacity = 0.3 + Math.sin((frame / 30) * Math.PI + p.phase) * 0.25;
      return (
        <div
          key={i}
          style={{
            position: "absolute",
            left: p.x,
            top: p.y,
            width: p.r * 2,
            height: p.r * 2,
            borderRadius: "50%",
            background: "#fff",
            opacity,
            pointerEvents: "none",
          }}
        />
      );
    })}
  </>
);

const Pill: React.FC<{ label: string; delay: number; frame: number; fps: number }> = ({
  label, delay, frame, fps,
}) => {
  const progress = spring({
    frame: Math.max(0, frame - delay),
    fps,
    config: { damping: 22, stiffness: 180, mass: 0.7 },
  });
  const opacity = interpolate(progress, [0, 0.5], [0, 1], { extrapolateRight: "clamp" });
  const tx = interpolate(progress, [0, 1], [-20, 0]);
  return (
    <div
      style={{
        opacity,
        transform: `translateX(${tx}px)`,
        background: "rgba(82,183,136,0.18)",
        border: "1px solid rgba(82,183,136,0.45)",
        borderRadius: 100,
        padding: "7px 18px",
        fontSize: 15,
        fontWeight: 600,
        color: "#b7e4c7",
        fontFamily: FONT,
        backdropFilter: "blur(6px)",
      }}
    >
      {label}
    </div>
  );
};

export const IntroScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, height } = useVideoConfig();

  // Logo badge
  const logoBadgeProgress = spring({
    frame,
    fps,
    config: { damping: 14, stiffness: 120, mass: 0.8 },
  });
  const logoScale = interpolate(logoBadgeProgress, [0, 1], [0.3, 1]);
  const logoRotate = interpolate(logoBadgeProgress, [0, 1], [-20, 0]);
  const logoOpacity = interpolate(logoBadgeProgress, [0, 0.4], [0, 1], { extrapolateRight: "clamp" });

  // Tagline fade
  const tagOpacity = interpolate(frame, [30, 50], [0, 1], { extrapolateRight: "clamp" });
  const tagY = interpolate(frame, [30, 50], [16, 0], { extrapolateRight: "clamp" });

  // Phone entrance (spring from below, delay 8 frames)
  const phoneProgress = spring({
    frame: Math.max(0, frame - 8),
    fps,
    config: { damping: 18, stiffness: 100, mass: 1.0 },
  });
  const phoneY = interpolate(phoneProgress, [0, 1], [height * 0.5, 0]);
  const phoneOpacity = interpolate(phoneProgress, [0, 0.35], [0, 1], { extrapolateRight: "clamp" });

  return (
    <AbsoluteFill
      style={{
        background: "radial-gradient(ellipse at 35% 45%, #1a4731 0%, #0d2b1f 100%)",
        overflow: "hidden",
      }}
    >
      <Particles frame={frame} />

      {/* Left text column */}
      <div
        style={{
          position: "absolute",
          left: 80,
          top: 0,
          bottom: 0,
          width: 700,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          gap: 0,
        }}
      >
        {/* Logo badge + wordmark */}
        <div style={{ display: "flex", alignItems: "center", gap: 18, marginBottom: 24 }}>
          <div
            style={{
              width: 60,
              height: 60,
              borderRadius: 18,
              background: "#52b788",
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              fontSize: 32,
              fontWeight: 800,
              color: "#fff",
              fontFamily: FONT,
              flexShrink: 0,
              transform: `scale(${logoScale}) rotate(${logoRotate}deg)`,
              opacity: logoOpacity,
              boxShadow: "0 8px 32px rgba(82,183,136,0.45)",
            }}
          >
            S
          </div>
          <div style={{ fontSize: 68, fontWeight: 800, color: "#fff", fontFamily: FONT, letterSpacing: -2, lineHeight: 1 }}>
            <WordStagger startDelay={2} staggerFrames={2} letterMode>
              SpendSmart
            </WordStagger>
          </div>
        </div>

        {/* Tagline */}
        <div
          style={{
            opacity: tagOpacity,
            transform: `translateY(${tagY}px)`,
            fontSize: 28,
            fontWeight: 500,
            color: "#b7e4c7",
            fontFamily: FONT,
            marginBottom: 32,
            lineHeight: 1.4,
          }}
        >
          Your money, under control.
        </div>

        {/* Pill badges */}
        <div style={{ display: "flex", flexDirection: "column", gap: 10, alignItems: "flex-start" }}>
          <Pill label="Envelope Budgeting" delay={40} frame={frame} fps={fps} />
          <Pill label="AI Powered"         delay={50} frame={frame} fps={fps} />
          <Pill label="Bank Sync"           delay={60} frame={frame} fps={fps} />
        </div>
      </div>

      {/* Phone (right side) */}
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
        <div style={{ transform: `translateY(${phoneY}px)`, opacity: phoneOpacity }}>
          <IdleFloat delay={0.5}>
            <PhoneBezel scale={0.55} tiltY={-8} tiltX={3}>
              <HomeScreen />
            </PhoneBezel>
          </IdleFloat>
        </div>
      </div>

      <SceneTransition type="fade" durationFrames={15} />
    </AbsoluteFill>
  );
};
